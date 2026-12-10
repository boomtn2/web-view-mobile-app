import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paper/paper.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/error_view.dart';
import '../../audiobook/presentation/audio_book_player.dart';
import '../../audiobook/presentation/audio_book_widgets.dart';
import '../../library/domain/library_book.dart';
import '../../library/presentation/download_cubit.dart';
import '../../library/presentation/library_cubit.dart';
import '../../source/domain/book.dart';
import '../../source/domain/plugin_repository.dart';
import 'book_detail_cubit.dart';
import '../../tts/data/listen_store.dart';
import '../../tts/presentation/tts_player.dart';
import '../../../l10n/l10n.dart';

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
              tooltip: inShelf ? context.l10n.removeFromShelf : context.l10n.addToShelf,
              isSelected: inShelf,
              icon: const Icon(Icons.bookmark_add_outlined),
              selectedIcon: const Icon(Icons.bookmark_added),
              onPressed: () {
                context.read<LibraryCubit>().setInShelf(book, !inShelf);
                showToast(context, inShelf ? context.l10n.removedFromShelf : context.l10n.addedToShelf);
              },
            ),
            IconButton(
              tooltip: context.l10n.downloadOffline,
              icon: const Icon(Icons.download_for_offline_outlined),
              onPressed: () => _showDownloadSheet(context, book, saved),
            ),
          ],
        ],
      ),
      bottomNavigationBar: const SafeArea(
        child: Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 4), child: AudioBookBar()),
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
              title: Text(context.l10n.downloadAllChapters),
              onTap: () => Navigator.pop(context, 'all'),
            ),
            if (saved?.lastChapterUrl != null) ...[
              ListTile(
                leading: const Icon(Icons.fast_forward),
                title: Text(context.l10n.downloadFromCurrent),
                onTap: () => Navigator.pop(context, 'rest'),
              ),
              ListTile(
                leading: const Icon(Icons.filter_5),
                title: Text(context.l10n.downloadNext50),
                onTap: () => Navigator.pop(context, 'next50'),
              ),
            ],
            if (downloaded > 0)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(context.l10n.deleteDownloadedChapters(downloaded)),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'delete') {
      await downloads.deleteBook(book.url);
      if (context.mounted) showToast(context, context.l10n.deletedDownloads);
      return;
    }

    showToast(context, context.l10n.fetchingToc);
    try {
      var chapters = await cubit.allChapters();
      final last = saved?.lastChapterUrl;
      final from = last == null ? 0 : chapters.indexWhere((c) => c.url == last).clamp(0, chapters.length);
      if (choice == 'rest') chapters = chapters.sublist(from);
      if (choice == 'next50') chapters = chapters.skip(from).take(50).toList();
      final n = downloads.enqueue(bookUrl: book.url, bookTitle: book.title, chapters: chapters);
      if (context.mounted) {
        showToast(context, n == 0 ? context.l10n.chaptersAlreadyDownloaded : context.l10n.chaptersQueued(n));
      }
    } catch (e) {
      if (context.mounted) showToast(context, context.l10n.tocFetchFailed(e));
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

  /// Truyện audio: nguồn khai báo `audio`, hoặc mục lục có link âm thanh.
  bool _isAudio(BuildContext context) =>
      context.read<PluginRepository>().sourceForUrl(book.url).audio ||
      book.index.chapters.any((c) => c.audioUrl != null);

  /// Phát cả mục lục (mọi trang) như một danh sách, bắt đầu từ chương [fromUrl].
  Future<void> _listenList(BuildContext context, String? fromUrl, {Duration position = Duration.zero}) async {
    final cubit = context.read<BookDetailCubit>();
    final player = context.read<AudioBookPlayer>();
    final l = context.l10n;
    if (book.index.pages.isNotEmpty) showToast(context, l.fetchingToc);
    try {
      final chapters = await cubit.allChapters();
      if (chapters.isEmpty) return;
      final start = fromUrl == null ? 0 : chapters.indexWhere((c) => c.url == fromUrl);
      await player.playList(
        tracks: [for (final c in chapters) AudioTrack.fromRef(c)],
        start: start < 0 ? 0 : start,
        position: position,
        bookUrl: book.url,
        bookTitle: book.title,
        coverUrl: book.coverUrl,
      );
    } catch (e) {
      if (context.mounted) showToast(context, l.tocFetchFailed(e));
    }
  }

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
    final playingUrl = context.select(
      (AudioBookPlayer p) => p.state.active && p.state.bookUrl == book.url ? p.state.chapterUrl : null,
    );
    final listen = context.read<ListenStore>().entryFor(book.url);
    final audio = _isAudio(context);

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
      if (audio) {
        final isPlaying = playingUrl == c.url;
        final isLast = listen != null && listen.audio && listen.chapterUrl == c.url;
        return ListTile(
          dense: true,
          selected: isPlaying || (playingUrl == null && isLast),
          leading: Icon(isPlaying ? Icons.graphic_eq : Icons.play_circle_outline, size: 20),
          title: Text(c.title),
          onTap: isPlaying ? () => showAudioPlayerSheet(context) : () => _listenList(context, c.url),
        );
      }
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
                content: Text(context.l10n.offlineCopyBanner),
                actions: [TextButton(onPressed: cubit.load, child: Text(context.l10n.retry))],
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
                          (context.l10n.fieldHanViet, book.hanViet),
                          (context.l10n.fieldAuthor, book.author),
                          (context.l10n.fieldStatus, book.status),
                          (context.l10n.fieldLatest, book.latest),
                          (context.l10n.fieldUpdated, book.updatedAt),
                        ])
                          if (value.isNotEmpty)
                            Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('$label: $value')),
                        if ((saved?.downloaded.length ?? 0) > 0)
                          Text(
                            context.l10n.downloadedCount(saved!.downloaded.length),
                            style: TextStyle(color: theme.colorScheme.primary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (audio)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: PaperButton(
                  icon: const Icon(Icons.playlist_play),
                  label: Text(context.l10n.listenAll),
                  onPressed: () => _listenList(context, null),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    if (lastUrl != null) ...[
                      Expanded(
                        child: PaperButton(
                          icon: const Icon(Icons.play_arrow),
                          label: Text(
                            context.l10n.continueReading(saved!.lastChapterTitle ?? ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: () => _read(context, lastUrl, progress: saved.lastProgress),
                        ),
                      ),
                      if (first != null) ...[
                        const SizedBox(width: 8),
                        PaperButton.plain(onPressed: () => _read(context, first), label: Text(context.l10n.fromStart)),
                      ],
                    ] else if (first != null)
                      Expanded(
                        child: PaperButton(
                          icon: const Icon(Icons.chrome_reader_mode),
                          label: Text(context.l10n.readFromStart),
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
                  label: Text(
                    context.l10n.continueListening(listen.chapterTitle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () => listen.audio
                      ? context.read<AudioBookPlayer>().resume(listen)
                      : context.read<TtsPlayer>().resume(listen),
                ),
              ),
            if (task != null && task.isActive)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.downloadingProgress(task.position, task.total)),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(value: task.fraction),
                  ],
                ),
              ),
            if (book.description.isNotEmpty) _Description(book.description),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(context.l10n.tableOfContents, style: theme.textTheme.titleMedium),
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
                                  if (context.mounted) showToast(context, context.l10n.tocLoadFailed(e));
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
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: Text(context.l10n.noChapterList)),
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
