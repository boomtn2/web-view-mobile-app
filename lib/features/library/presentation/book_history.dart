import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../source/domain/book.dart';
import '../../translate/data/saved_translation.dart';
import '../domain/library_book.dart';
import '../domain/library_repository.dart';
import 'library_cubit.dart';

class BookHistory extends StatelessWidget {
  const BookHistory({super.key});

  @override
  Widget build(BuildContext context) {
    final books = context.watch<LibraryCubit>().state.history;
    if (books.isEmpty) return EmptyView(icon: Icons.library_books_outlined, text: context.l10n.noHistory);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: books.length,
      itemBuilder: (context, i) {
        final book = books[i];
        final count = book.read.length + (book.read.contains(book.lastChapterUrl) ? 0 : 1);
        return PaperFrame(
          seed: i,
          child: ListTile(
            leading: BookCover(url: book.coverUrl, width: 40, height: 56),
            title: Text(book.title.isEmpty ? book.url : book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(context.l10n.chaptersReadCount(count)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, book),
          ),
        );
      },
    );
  }

  Future<void> _open(BuildContext context, LibraryBook book) async {
    final urls = {book.lastChapterUrl!, ...book.read.toList().reversed}.toList();
    final detail = context.read<LibraryRepository>().loadDetail(book.url);
    final url = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => FractionallySizedBox(
        heightFactor: 0.75,
        child: Column(
          children: [
            ListTile(
              title: Text(book.title.isEmpty ? book.url : book.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(sheet.l10n.chaptersReadCount(urls.length)),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<BookDetail?>(
                future: detail,
                builder: (context, snapshot) {
                  final titles = {
                    for (final ref in snapshot.data?.index.chapters ?? const <ChapterRef>[]) ref.url: ref.title,
                    ...book.chapterTitles,
                  };
                  return ListView.builder(
                    itemCount: urls.length,
                    itemBuilder: (context, i) => _ChapterRow(
                      key: ValueKey(urls[i]),
                      url: urls[i],
                      title: titles[urls[i]] ?? (i == 0 ? book.lastChapterTitle : null),
                      downloaded: book.downloaded.contains(urls[i]),
                      current: i == 0,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (url == null || !context.mounted) return;
    await context.push<void>(
      Routes.read(
        url,
        bookUrl: book.url,
        bookTitle: book.title,
        progress: url == book.lastChapterUrl ? book.lastProgress : 0,
      ),
    );
  }
}

class _ChapterRow extends StatefulWidget {
  const _ChapterRow({
    super.key,
    required this.url,
    required this.title,
    required this.downloaded,
    required this.current,
  });
  final String url;
  final String? title;
  final bool downloaded;
  final bool current;

  @override
  State<_ChapterRow> createState() => _ChapterRowState();
}

class _ChapterRowState extends State<_ChapterRow> {
  // Chỉ kiểm tra bản dịch trên máy khi dòng chương xuất hiện.
  late final saved = SavedTranslation.original(widget.url).then((chapter) => chapter?.title);

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: saved,
    builder: (context, snapshot) {
      final title =
          [widget.title, snapshot.data].whereType<String>().where((s) => s.isNotEmpty).firstOrNull ?? widget.url;
      final labels = [
        if (snapshot.hasData) context.l10n.translatedVersion,
        if (widget.downloaded) context.l10n.downloadedOnDevice,
      ];
      return ListTile(
        selected: widget.current,
        leading: Icon(widget.current ? Icons.bookmark : Icons.menu_book_outlined),
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: labels.isEmpty ? null : Text(labels.join(' · ')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.pop(context, widget.url),
      );
    },
  );
}
