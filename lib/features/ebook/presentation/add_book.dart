import 'dart:async';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../library/presentation/library_cubit.dart';
import '../../source/domain/novel_source.dart';
import '../../source/domain/plugin_repository.dart';
import '../../source/presentation/plugins_cubit.dart';
import '../data/ebook_parsers.dart';
import '../data/local_book_source.dart';
import '../data/pdf_text.dart';
import '../domain/ebook_text.dart';

/// "Thêm truyện": mở link (WikiCV…) hoặc nhập ebook từ file.
Future<void> showAddBookSheet(BuildContext context) async {
  final l10n = context.l10n;
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(l10n.addBook, style: Theme.of(c).textTheme.titleMedium)),
          ListTile(
            leading: const Icon(Icons.link),
            title: Text(l10n.openLink),
            subtitle: Text(l10n.openLinkSubtitle),
            onTap: () => Navigator.pop(c, 'link'),
          ),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: Text(l10n.importEbook),
            subtitle: Text(l10n.importEbookSubtitle),
            onTap: () => Navigator.pop(c, 'file'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case 'link':
      await openLinkDialog(context);
    case 'file':
      await importEbook(context);
  }
}

// --- Mở link -----------------------------------------------------------------

/// Hỏi link (điền sẵn link trong bộ nhớ tạm nếu có) rồi mở đúng màn hình.
Future<void> openLinkDialog(BuildContext context) async {
  final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim() ?? '';
  if (!context.mounted) return;
  final raw = await askText(
    context,
    title: context.l10n.openLink,
    hint: 'https://wikicv.org/truyen/…',
    initial: RegExp(r'^https?://\S+$').hasMatch(clip) ? clip : '',
  );
  if (raw == null || !context.mounted) return;
  await openLink(context, raw);
}

/// Mở [raw]: trang truyện → thông tin truyện; chương → đọc; danh sách → kết quả.
Future<void> openLink(BuildContext context, String raw) async {
  var text = raw.trim();
  if (!RegExp(r'^[a-z]+://', caseSensitive: false).hasMatch(text)) text = 'https://$text';
  final uri = Uri.tryParse(text);
  if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.host.isEmpty) {
    showToast(context, context.l10n.linkInvalid);
    return;
  }
  final url = uri.toString();
  await context.read<PluginsCubit>().ensureLoaded();
  if (!context.mounted) return;
  final source = context.read<PluginRepository>().sourceForUrl(url);
  if (source is MissingSource) {
    showToast(context, context.l10n.errNoPluginForHost(uri.host));
    return;
  }
  switch (source.linkKind(url)) {
    case LinkKind.chapter:
      await context.push(Routes.read(url));
    case LinkKind.list:
      await context.push(Routes.filterResults(source.id, url, '${uri.host}${uri.path == '/' ? '' : uri.path}'));
    case LinkKind.book:
      await context.push(Routes.book(url));
  }
}

// --- Nhập ebook --------------------------------------------------------------

/// Chọn file, đọc chữ, cho người dùng xem lại tên / ngôn ngữ rồi lưu vào máy,
/// thêm vào tủ sách và mở trang truyện.
Future<void> importEbook(BuildContext context) async {
  final l10n = context.l10n;
  final List<PlatformFile> picked;
  try {
    picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: EbookFormat.extensions);
  } catch (e) {
    if (context.mounted) showToast(context, l10n.ebookReadFailed('$e'));
    return;
  }
  if (picked.isEmpty || !context.mounted) return;
  final file = picked.first;
  final format = EbookFormat.fromName(file.name);
  if (format == null) {
    showToast(context, l10n.ebookUnsupported(file.name));
    return;
  }

  final names = ChapterNames(part: l10n.ebookPartName, preface: l10n.ebookPreface);
  final ParsedEbook book;
  try {
    book = await _withProgress(context, l10n.ebookReading, () async {
      final bytes = await file.xFile.readAsBytes();
      return _parse(format, bytes, file.name, names);
    });
  } catch (e) {
    if (context.mounted) showToast(context, l10n.ebookReadFailed(_message(e)));
    return;
  }
  if (!context.mounted) return;
  if (book.chapters.isEmpty) {
    showToast(context, l10n.ebookEmpty);
    return;
  }

  final confirmed = await showModalBottomSheet<_ImportChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ImportSheet(book: book, format: format),
  );
  if (confirmed == null || !context.mounted) return;

  final source = LocalBookSource.instance;
  final url = await source.save(
    ParsedEbook(title: confirmed.title, author: confirmed.author, chapters: book.chapters),
    language: confirmed.language,
    format: format.name,
    fileName: file.name,
  );
  final detail = await source.fetchBook(url);
  if (!context.mounted) return;
  context.read<LibraryCubit>().setInShelf(detail, true);
  unawaited(context.push(Routes.book(url, title: detail.title)));
}

String _message(Object e) => e is FormatException ? e.message : '$e';

Future<ParsedEbook> _parse(EbookFormat format, Uint8List bytes, String name, ChapterNames names) {
  // PDF dùng PDFium (đã chạy nền); các định dạng khác đọc trong isolate riêng.
  if (format == EbookFormat.pdf) return parsePdf(bytes, name, names: names);
  return Isolate.run(
    () => switch (format) {
      EbookFormat.txt => parseTxt(bytes, name, names: names),
      EbookFormat.epub => parseEpub(bytes, name, names: names),
      EbookFormat.docx => parseDocx(bytes, name, names: names),
      EbookFormat.doc => parseDoc(bytes, name, names: names),
      EbookFormat.pdf => throw StateError('pdf'),
    },
  );
}

/// Hiện hộp "đang xử lý" (không đóng được) trong lúc chạy [task].
Future<T> _withProgress<T>(BuildContext context, String label, Future<T> Function() task) async {
  final nav = Navigator.of(context, rootNavigator: true);
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
              const SizedBox(width: 20),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    ),
  );
  try {
    return await task();
  } finally {
    nav.pop();
  }
}

class _ImportChoice {
  const _ImportChoice(this.title, this.author, this.language);

  final String title;
  final String author;
  final String language;
}

/// Xem lại trước khi nhập: tên, tác giả, ngôn ngữ (đã đoán sẵn), các chương đầu.
class _ImportSheet extends StatefulWidget {
  const _ImportSheet({required this.book, required this.format});

  final ParsedEbook book;
  final EbookFormat format;

  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  late final _title = TextEditingController(text: widget.book.title);
  late final _author = TextEditingController(text: widget.book.author);
  late String _language = detectLanguage(widget.book.chapters.take(3).expand((c) => c.paragraphs.take(40)));

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final book = widget.book;
    final theme = Theme.of(context);
    final preview = book.chapters.first.paragraphs.take(3).join('\n');
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.importEbook, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                '${widget.format.name.toUpperCase()} · ${l10n.ebookSummary(book.chapters.length, book.characters)}',
                style: theme.textTheme.bodySmall?.copyWith(color: context.paper.inkSoft),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _title,
                decoration: InputDecoration(labelText: l10n.ebookTitleLabel, isDense: true),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _author,
                decoration: InputDecoration(labelText: l10n.ebookAuthorLabel, isDense: true),
              ),
              const SizedBox(height: 16),
              Text(l10n.ebookLanguage, style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (code, label) in [('zh', l10n.langZh), ('vi', l10n.langViConvert), ('en', l10n.langOther)])
                    ChoiceChip(
                      label: Text(label),
                      selected: _language == code,
                      labelStyle: TextStyle(
                        fontFamily: Paper.serif,
                        color: _language == code ? context.paper.core : context.paper.ink,
                      ),
                      onSelected: (_) => setState(() => _language = code),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              PaperCard(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final c in book.chapters.take(4))
                        Text('• ${c.title}', maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (book.chapters.length > 4) Text('  … +${book.chapters.length - 4}'),
                      const Divider(height: 20),
                      Text(
                        preview,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: context.paper.inkSoft),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  PaperButton.plain(label: Text(l10n.cancel), onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PaperButton(
                      icon: const Icon(Icons.library_add_outlined),
                      label: Text(l10n.ebookImportAction),
                      onPressed: () => Navigator.pop(
                        context,
                        _ImportChoice(
                          _title.text.trim().isEmpty ? book.title : _title.text.trim(),
                          _author.text.trim(),
                          _language,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
