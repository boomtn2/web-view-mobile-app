import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paper/paper.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/error_view.dart';
import '../../library/domain/library_book.dart';
import '../../library/presentation/download_cubit.dart';
import '../../library/presentation/library_cubit.dart';
import '../../source/domain/book.dart';
import 'book_detail_cubit.dart';
import '../../tts/data/listen_store.dart';
import '../../tts/presentation/tts_player.dart';

/// Thông tin truyện và mục lục. Thêm vào tủ sách, đọc tiếp, tải về máy.
class BookDetailPage extends StatelessWidget {
  const BookDetailPage({super.key, this.title = ''});

  final String title;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<BookDetailCubit>().state;
    final cubit = context.read<BookDetailCubit>();
    final book = state.book;
    final saved = context.select((LibraryCubit c) => c.state.book(cubit.bookUrl));
    final inShelf = saved?.inShelf ?? false;

    return Scaffold(
      appBar: PaperAppBar(
        title: Text(book?.title ?? title),
        actions: [
          if (book != null) ...[
            IconButton(
              tooltip: inShelf ? 'Bỏ khỏi tủ sách' : 'Thêm vào tủ sách',
              isSelected: inShelf,
              icon: const Icon(Icons.bookmark_add_outlined),
              selectedIcon: const Icon(Icons.bookmark_added),
              onPressed: () {
                context.read<LibraryCubit>().setInShelf(book, !inShelf);
                showToast(context, inShelf ? 'Đã bỏ khỏi tủ sách.' : 'Đã thêm vào tủ sách.');
              },
            ),
            IconButton(
              tooltip: 'Tải về đọc offline',
              icon: const Icon(Icons.download_for_offline_outlined),
              onPressed: () => _showDownloadSheet(context, book, saved),
            ),
          ],
        ],
      ),
      body: book == null
          ? (state.error != null
                ? ErrorView(error: state.error!, onRetry: cubit.load)
                : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: () => cubit.load(force: true),
              child: _Body(state: state, book: book, saved: saved),
            ),
    );
  }

  Future<void> _showDownloadSheet(BuildContext context, BookDetail book, LibraryBook? saved) async {
    final downloads = context.read<DownloadCubit>();
    final cubit = context.read<BookDetailCubit>();
    final downloaded = saved?.downloaded.length ?? 0;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Tải tất cả chương'),
              onTap: () => Navigator.pop(context, 'all'),
            ),
            if (saved?.lastChapterUrl != null) ...[
              ListTile(
                leading: const Icon(Icons.fast_forward),
                title: const Text('Tải từ chương đang đọc đến hết'),
                onTap: () => Navigator.pop(context, 'rest'),
              ),
              ListTile(
                leading: const Icon(Icons.filter_5),
                title: const Text('Tải 50 chương tiếp theo'),
                onTap: () => Navigator.pop(context, 'next50'),
              ),
            ],
            if (downloaded > 0)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text('Xoá $downloaded chương đã tải'),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'delete') {
      await downloads.deleteBook(book.url);
      if (context.mounted) showToast(context, 'Đã xoá các chương đã tải.');
      return;
    }

    showToast(context, 'Đang lấy mục lục…');
    try {
      var chapters = await cubit.allChapters();
      final last = saved?.lastChapterUrl;
      final from = last == null ? 0 : chapters.indexWhere((c) => c.url == last).clamp(0, chapters.length);
      if (choice == 'rest') chapters = chapters.sublist(from);
      if (choice == 'next50') chapters = chapters.skip(from).take(50).toList();
      final n = downloads.enqueue(bookUrl: book.url, bookTitle: book.title, chapters: chapters);
      if (context.mounted) {
        showToast(context, n == 0 ? 'Các chương này đã có trên máy.' : 'Đã thêm $n chương vào hàng tải.');
      }
    } catch (e) {
      if (context.mounted) showToast(context, 'Không lấy được mục lục: $e');
    }
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state, required this.book, required this.saved});

  final BookDetailState state;
  final BookDetail book;
  final LibraryBook? saved;

  void _read(BuildContext context, String url, {double progress = 0}) =>
      context.push(Routes.read(url, bookUrl: book.url, bookTitle: book.title, progress: progress));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<BookDetailCubit>();
    final saved = this.saved;
    final index = state.index ?? book.index;
    final List<IndexPage> pages;
    final List<ChapterRef> chapters;
    if (cubit.isLocalPaging) {
      final all = book.index.chapters;
      const size = BookDetailCubit.localPageSize;
      pages = [for (var s = 0; s < all.length; s += size) IndexPage(start: s, size: size)];
      final start = state.currentStart.clamp(0, all.length);
      chapters = all.sublist(start, (start + size).clamp(0, all.length));
    } else {
      pages = index.pages.isNotEmpty ? index.pages : book.index.pages;
      chapters = index.chapters;
    }
    final first = book.firstChapterUrl ?? book.index.chapters.firstOrNull?.url;
    final task = context.select((DownloadCubit c) => c.state.taskFor(book.url));
    final lastUrl = saved?.lastChapterUrl;
    // Chỗ nghe dở (cập nhật khi đang nghe truyện này).
    context.select((TtsPlayer p) => p.state.bookUrl == book.url ? p.state.chapterUrl : null);
    final listen = context.read<ListenStore>().entryFor(book.url);

    // Mục lục có thể hàng nghìn chương: chỉ giữ dữ liệu (tên quyển / chương),
    // widget được dựng khi dòng đó cuộn vào màn hình.
    String? lastVolume;
    final rows = <Object>[];
    for (final c in chapters) {
      if (c.volume.isNotEmpty && c.volume != lastVolume) {
        lastVolume = c.volume;
        rows.add(c.volume);
      }
      rows.add(c);
    }

    Widget buildRow(BuildContext context, int i) {
      final row = rows[i];
      if (row is String) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(row, style: theme.textTheme.titleSmall),
        );
      }
      final c = row as ChapterRef;
      final isCurrent = lastUrl == c.url;
      final read = saved?.read.contains(c.url) ?? false;
      return ListTile(
        dense: true,
        selected: isCurrent,
        title: Text(c.title, style: read && !isCurrent ? TextStyle(color: theme.colorScheme.outline) : null),
        trailing: (saved?.downloaded.contains(c.url) ?? false) ? const Icon(Icons.download_done, size: 18) : null,
        onTap: () => _read(context, c.url, progress: isCurrent ? saved!.lastProgress : 0),
      );
    }

    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            if (state.offline)
              MaterialBanner(
                content: const Text('Không kết nối được trang. Đang xem bản lưu sẵn.'),
                actions: [TextButton(onPressed: cubit.load, child: const Text('Thử lại'))],
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BookCover(url: book.coverUrl, width: 100, height: 140),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(book.title, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 8),
                        for (final (label, value) in [
                          ('Hán Việt', book.hanViet),
                          ('Tác giả', book.author),
                          ('Tình trạng', book.status),
                          ('Mới nhất', book.latest),
                          ('Cập nhật', book.updatedAt),
                        ])
                          if (value.isNotEmpty)
                            Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('$label: $value')),
                        if ((saved?.downloaded.length ?? 0) > 0)
                          Text(
                            'Đã tải: ${saved!.downloaded.length} chương',
                            style: TextStyle(color: theme.colorScheme.primary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  if (lastUrl != null) ...[
                    Expanded(
                      child: PaperButton(
                        icon: const Icon(Icons.play_arrow),
                        label: Text(
                          'Đọc tiếp: ${saved!.lastChapterTitle ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () => _read(context, lastUrl, progress: saved.lastProgress),
                      ),
                    ),
                    if (first != null) ...[
                      const SizedBox(width: 8),
                      PaperButton.plain(onPressed: () => _read(context, first), label: const Text('Từ đầu')),
                    ],
                  ] else if (first != null)
                    Expanded(
                      child: PaperButton(
                        icon: const Icon(Icons.chrome_reader_mode),
                        label: const Text('Đọc từ đầu'),
                        onPressed: () => _read(context, first),
                      ),
                    ),
                ],
              ),
            ),
            if (listen != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: PaperButton.plain(
                  icon: const Icon(Icons.headphones),
                  label: Text('Nghe tiếp: ${listen.chapterTitle}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  onPressed: () => context.read<TtsPlayer>().resume(listen),
                ),
              ),
            if (task != null && task.isActive)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Đang tải ${task.position}/${task.total} chương'),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(value: task.fraction),
                  ],
                ),
              ),
            if (book.description.isNotEmpty) _Description(book.description),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Mục lục', style: theme.textTheme.titleMedium),
            ),
            if (pages.length > 1)
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  children: [
                    for (final p in pages)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(p.label),
                          selected: p.start == state.currentStart,
                          onSelected: state.loadingIndex
                              ? null
                              : (_) => cubit.loadIndexPage(p).catchError((Object e) {
                                  if (context.mounted) showToast(context, 'Không tải được mục lục: $e');
                                }),
                        ),
                      ),
                  ],
                ),
              ),
            if (state.loadingIndex)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (chapters.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Chưa lấy được danh sách chương.')),
              ),
          ],
        ),
        if (!state.loadingIndex) SliverList.builder(itemCount: rows.length, itemBuilder: buildRow),
      ],
    );
  }
}

/// Giới thiệu truyện, chạm để mở rộng / thu gọn.
class _Description extends StatefulWidget {
  const _Description(this.text);

  final String text;

  @override
  State<_Description> createState() => _DescriptionState();
}

class _DescriptionState extends State<_Description> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => setState(() => _expanded = !_expanded),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(widget.text, maxLines: _expanded ? null : 6, overflow: _expanded ? null : TextOverflow.ellipsis),
    ),
  );
}
