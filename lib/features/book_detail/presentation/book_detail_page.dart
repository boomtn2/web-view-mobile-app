import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/ads/ad_banner.dart';
import '../../../core/ads/feed_ad.dart';
import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/expandable_text.dart';
import '../../../core/widgets/lazy_list.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../audiobook/presentation/audio_book_player.dart';
import '../../audiobook/presentation/audio_book_widgets.dart';
import '../../library/presentation/download_cubit.dart';
import '../../library/presentation/library_cubit.dart';
import '../../reader/presentation/reader_settings_cubit.dart';
import '../../source/domain/book.dart';
import '../../source/domain/plugin_repository.dart';
import '../../tts/data/listen_store.dart';
import '../../tts/presentation/tts_player.dart';
import 'book_detail_cubit.dart';

/// Thông tin truyện và mục lục. Thêm vào tủ sách, đọc tiếp, tải về máy.
///
/// Hiệu năng: mỗi phần (nút tủ sách, nút đọc tiếp, tiến độ tải, từng dòng
/// chương…) tự lắng nghe đúng dữ liệu của nó. Tiến độ tải hay chỗ đang đọc /
/// đang nghe đổi chỉ dựng lại phần liên quan, không dựng lại cả mục lục.
class BookDetailPage extends StatefulWidget {
  const BookDetailPage({super.key, this.title = '', this.preview});

  final String title;
  final BookSummary? preview;

  @override
  State<BookDetailPage> createState() => _BookDetailPageState();
}

class _BookDetailPageState extends State<BookDetailPage> {
  Animation<double>? _transition;
  bool _started = false;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _transition?.removeStatusListener(_onStatus);
    _transition = ModalRoute.of(context)?.animation;
    if (_transition == null || _transition!.isCompleted) {
      _onStatus(AnimationStatus.completed);
    } else {
      _transition!.addStatusListener(_onStatus);
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (_transition != null && !_transition!.isCompleted) {
        _started = false;
        return;
      }
      _transition?.removeStatusListener(_onStatus);
      unawaited(context.read<BookDetailCubit>().load());
      await context.read<ListenStore>().init();
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _transition?.removeStatusListener(_onStatus);
    super.dispose();
  }

  Widget _preview() {
    final summary = widget.preview;
    if (summary == null) return const Center(child: CircularProgressIndicator());
    return lazyList(
      padding: const EdgeInsets.all(16),
      rows: [
        (context) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Dùng lại đúng kích thước ảnh đã giải mã ở Khám phá.
            SizedBox(
              width: 100,
              height: 140,
              child: FittedBox(child: BookCover(url: summary.coverUrl, width: 40, height: 56)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                summary.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        (context) => const SizedBox(height: 16),
        (context) => const LinearProgressIndicator(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = _ready ? context.select((BookDetailCubit c) => c.state.book) : null;
    final error = _ready ? context.select((BookDetailCubit c) => c.state.error) : null;

    return Scaffold(
      appBar: PaperAppBar(
        title: Text(book?.title ?? widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (book != null) ...[
            _ShelfButton(book: book),
            IconButton(
              tooltip: context.l10n.downloadOffline,
              icon: const Icon(Icons.download_for_offline_outlined),
              onPressed: () => _showDownloadSheet(context, book),
            ),
          ],
        ],
      ),
      bottomNavigationBar: !_ready
          ? null
          : const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AdBanner(collapsible: true),
                SafeArea(
                  child: Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 4), child: AudioBookBar()),
                ),
              ],
            ),
      body: book == null
          ? (error != null ? ErrorView(error: error, onRetry: context.read<BookDetailCubit>().load) : _preview())
          : RefreshIndicator(
              onRefresh: () => context.read<BookDetailCubit>().load(force: true),
              child: _Body(book: book),
            ),
    );
  }

  Future<void> _showDownloadSheet(BuildContext context, BookDetail book) async {
    final downloads = context.read<DownloadCubit>();
    final cubit = context.read<BookDetailCubit>();
    final saved = context.read<LibraryCubit>().state.book(book.url);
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

// -----------------------------------------------------------------------------
// Hành động dùng chung

void _openChapter(BuildContext context, BookDetail book, String url, {double progress = 0}) =>
    context.push(Routes.read(url, bookUrl: book.url, bookTitle: book.title, progress: progress));

/// Phát cả mục lục (mọi trang) như một danh sách, bắt đầu từ chương [fromUrl].
Future<void> _listenList(BuildContext context, BookDetail book, String? fromUrl) async {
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
      bookUrl: book.url,
      bookTitle: book.title,
      coverUrl: book.coverUrl,
    );
  } catch (e) {
    if (context.mounted) showToast(context, l.tocFetchFailed(e));
  }
}

// -----------------------------------------------------------------------------
// Thanh tiêu đề

class _ShelfButton extends StatelessWidget {
  const _ShelfButton({required this.book});

  final BookDetail book;

  @override
  Widget build(BuildContext context) {
    final inShelf = context.select((LibraryCubit c) => c.state.book(book.url)?.inShelf ?? false);
    return IconButton(
      tooltip: inShelf ? context.l10n.removeFromShelf : context.l10n.addToShelf,
      isSelected: inShelf,
      icon: const Icon(Icons.bookmark_add_outlined),
      selectedIcon: const Icon(Icons.bookmark_added),
      onPressed: () {
        context.read<LibraryCubit>().setInShelf(book, !inShelf);
        showToast(context, inShelf ? context.l10n.removedFromShelf : context.l10n.addedToShelf);
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Nội dung

class _Body extends StatelessWidget {
  const _Body({required this.book});

  final BookDetail book;

  /// Truyện audio: nguồn khai báo `audio`, hoặc mục lục có link âm thanh.
  bool _isAudio(BuildContext context) =>
      context.read<PluginRepository>().sourceForUrl(book.url).audio ||
      book.index.chapters.any((c) => c.audioUrl != null);

  @override
  Widget build(BuildContext context) {
    // Chỉ trang mục lục đang xem / trạng thái tải mục lục làm dựng lại phần này.
    final state = context.watch<BookDetailCubit>().state;
    final theme = Theme.of(context);
    final cubit = context.read<BookDetailCubit>();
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
      return audio ? _AudioChapterTile(book: book, chapter: c) : _ChapterTile(book: book, chapter: c);
    }

    return CustomScrollView(
      slivers: [
        lazySliver([
          if (state.offline)
            (context) => MaterialBanner(
              content: Text(context.l10n.offlineCopyBanner),
              actions: [TextButton(onPressed: cubit.load, child: Text(context.l10n.retry))],
            ),
          (context) => _BookHeader(book: book),
          (_) => audio ? _ListenAllButton(book: book) : _ReadButtons(book: book),
          (context) => _ContinueListening(book: book),
          (context) => _DownloadProgress(bookUrl: book.url),
          if (book.description.isNotEmpty) (_) => _Description(book.description),
          (context) => const Divider(),
          (context) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(context.l10n.tableOfContents, style: theme.textTheme.titleMedium),
          ),
          if (pages.length > 1)
            (context) => _IndexPager(pages: pages, currentStart: state.currentStart, loading: state.loadingIndex),
          if (state.loadingIndex)
            (context) => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (chapters.isEmpty)
            (context) => Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: Text(context.l10n.noChapterList)),
            ),
        ]),
        if (!state.loadingIndex)
          SliverList.builder(
            itemCount: rows.length + (chapters.length >= 10 ? 1 : 0),
            itemBuilder: (context, i) =>
                i == rows.length ? const FeedAd(format: FeedFormat.medium) : buildRow(context, i),
          ),
      ],
    );
  }
}

/// Bìa và thông tin truyện.
class _BookHeader extends StatelessWidget {
  const _BookHeader({required this.book});

  final BookDetail book;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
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
                ExpandableText(book.title, maxLines: 3, style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                for (final (label, value) in [
                  (context.l10n.fieldHanViet, book.hanViet),
                  (context.l10n.fieldAuthor, book.author),
                  (context.l10n.fieldStatus, book.status),
                  (context.l10n.fieldLatest, book.latest),
                  (context.l10n.fieldUpdated, book.updatedAt),
                ])
                  if (value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: ExpandableText('$label: $value', maxLines: 2),
                    ),
                _DownloadedCount(bookUrl: book.url),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DownloadedCount extends StatelessWidget {
  const _DownloadedCount({required this.bookUrl});

  final String bookUrl;

  @override
  Widget build(BuildContext context) {
    final count = context.select((LibraryCubit c) => c.state.book(bookUrl)?.downloaded.length ?? 0);
    if (count == 0) return const SizedBox.shrink();
    return Text(context.l10n.downloadedCount(count), style: TextStyle(color: Theme.of(context).colorScheme.primary));
  }
}

/// Truyện audio: nghe cả mục lục.
class _ListenAllButton extends StatelessWidget {
  const _ListenAllButton({required this.book});

  final BookDetail book;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: PaperButton(
      icon: const Icon(Icons.playlist_play),
      label: Text(context.l10n.listenAll),
      onPressed: () => _listenList(context, book, null),
    ),
  );
}

/// Đọc tiếp / đọc từ đầu.
class _ReadButtons extends StatelessWidget {
  const _ReadButtons({required this.book});

  final BookDetail book;

  @override
  Widget build(BuildContext context) {
    final (lastUrl, lastTitle) = context.select((LibraryCubit c) {
      final saved = c.state.book(book.url);
      return (saved?.lastChapterUrl, saved?.lastChapterTitle);
    });
    final first = book.firstChapterUrl ?? book.index.chapters.firstOrNull?.url;
    // Chỗ đọc dở đọc lúc bấm: không dựng lại nút theo từng lần cuộn trang.
    double lastProgress() => context.read<LibraryCubit>().state.book(book.url)?.lastProgress ?? 0;
    if (lastUrl != null) {
      final resume = PaperButton(
        icon: const Icon(Icons.play_arrow),
        label: Text(context.l10n.continueReading(lastTitle ?? ''), maxLines: 1, overflow: TextOverflow.ellipsis),
        onPressed: () => _openChapter(context, book, lastUrl, progress: lastProgress()),
      );
      final restart = first == null
          ? null
          : PaperButton.plain(onPressed: () => _openChapter(context, book, first), label: Text(context.l10n.fromStart));
      // Chữ hệ thống rất to: hai nút chung một hàng thì "Đọc tiếp" bị cắt cụt, xếp chồng cho đủ chỗ.
      final stacked = MediaQuery.textScalerOf(context).scale(16) / 16 > 1.4;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  resume,
                  if (restart != null) ...[const SizedBox(height: 8), restart],
                ],
              )
            : Row(
                children: [
                  Expanded(child: resume),
                  if (restart != null) ...[const SizedBox(width: 8), restart],
                ],
              ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          if (first != null)
            Expanded(
              child: PaperButton(
                icon: const Icon(Icons.chrome_reader_mode),
                label: Text(context.l10n.readFromStart),
                onPressed: () => _openChapter(context, book, first),
              ),
            ),
        ],
      ),
    );
  }
}

/// Nghe tiếp chỗ dở (giọng đọc hoặc truyện audio).
class _ContinueListening extends StatelessWidget {
  const _ContinueListening({required this.book});

  final BookDetail book;

  @override
  Widget build(BuildContext context) => _ListenSelector<String?>(
    bookUrl: book.url,
    select: (e) => e?.chapterTitle,
    builder: (context, chapterTitle) {
      if (chapterTitle == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: PaperButton.plain(
          icon: const Icon(Icons.headphones),
          label: Text(context.l10n.continueListening(chapterTitle), maxLines: 1, overflow: TextOverflow.ellipsis),
          onPressed: () async {
            // Lấy chỗ nghe mới nhất lúc bấm.
            final listen = context.read<ListenStore>().entryFor(book.url);
            if (listen == null) return;
            if (listen.translated) await context.read<ReaderSettingsCubit>().ensureLoaded();
            if (!context.mounted) return;
            await (listen.audio
                ? context.read<AudioBookPlayer>().resume(listen)
                : context.read<TtsPlayer>().resume(listen));
          },
        ),
      );
    },
  );
}

/// Tiến độ tải truyện về máy.
class _DownloadProgress extends StatelessWidget {
  const _DownloadProgress({required this.bookUrl});

  final String bookUrl;

  @override
  Widget build(BuildContext context) {
    final task = context.select((DownloadCubit c) => c.state.taskFor(bookUrl));
    if (task == null || !task.isActive) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.downloadingProgress(task.position, task.total)),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: task.fraction),
        ],
      ),
    );
  }
}

/// Chọn trang mục lục (nguồn chia trang, hoặc mục lục dài tự chia).
class _IndexPager extends StatelessWidget {
  const _IndexPager({required this.pages, required this.currentStart, required this.loading});

  final List<IndexPage> pages;
  final int currentStart;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<BookDetailCubit>();
    return SizedBox(
      height: 56,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: pages.length,
        itemBuilder: (context, index) {
          final p = pages[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(p.label),
              selected: p.start == currentStart,
              onSelected: loading
                  ? null
                  : (_) => cubit.loadIndexPage(p).catchError((Object e) {
                      if (context.mounted) showToast(context, context.l10n.tocLoadFailed(e));
                    }),
            ),
          );
        },
      ),
    );
  }
}

/// Một chương (truyện chữ): chương đang đọc tô đậm, đã đọc mờ, đã tải có dấu.
/// Mỗi dòng tự lắng nghe trạng thái của nó trong tủ sách.
class _ChapterTile extends StatelessWidget {
  const _ChapterTile({required this.book, required this.chapter});

  final BookDetail book;
  final ChapterRef chapter;

  @override
  Widget build(BuildContext context) {
    final url = chapter.url;
    final (isCurrent, read, downloaded) = context.select((LibraryCubit c) {
      final saved = c.state.book(book.url);
      return (
        saved?.lastChapterUrl == url,
        saved?.read.contains(url) ?? false,
        saved?.downloaded.contains(url) ?? false,
      );
    });
    return ListTile(
      dense: true,
      selected: isCurrent,
      title: Text(
        chapter.title,
        style: read && !isCurrent ? TextStyle(color: Theme.of(context).colorScheme.outline) : null,
      ),
      trailing: downloaded ? const Icon(Icons.download_done, size: 18) : null,
      onTap: () {
        final saved = context.read<LibraryCubit>().state.book(book.url);
        _openChapter(context, book, url, progress: isCurrent ? (saved?.lastProgress ?? 0) : 0);
      },
    );
  }
}

/// Một chương (truyện audio): đang phát hoặc nghe dở thì tô đậm.
class _AudioChapterTile extends StatelessWidget {
  const _AudioChapterTile({required this.book, required this.chapter});

  final BookDetail book;
  final ChapterRef chapter;

  @override
  Widget build(BuildContext context) {
    final url = chapter.url;
    final (isPlaying, nothingPlaying) = context.select((AudioBookPlayer p) {
      final s = p.state;
      final playingUrl = s.active && s.bookUrl == book.url ? s.chapterUrl : null;
      return (playingUrl == url, playingUrl == null);
    });
    return _ListenSelector<bool>(
      bookUrl: book.url,
      select: (e) => e != null && e.audio && e.chapterUrl == url,
      builder: (context, isLast) => ListTile(
        dense: true,
        selected: isPlaying || (nothingPlaying && isLast),
        leading: Icon(isPlaying ? Icons.graphic_eq : Icons.play_circle_outline, size: 20),
        title: Text(chapter.title),
        onTap: isPlaying ? () => showAudioPlayerSheet(context) : () => _listenList(context, book, url),
      ),
    );
  }
}

/// Dựng lại khi phần [select] của chỗ nghe dở của truyện [bookUrl] đổi
/// (không theo từng lần lưu vị trí nghe).
class _ListenSelector<T> extends StatefulWidget {
  const _ListenSelector({required this.bookUrl, required this.select, required this.builder});

  final String bookUrl;
  final T Function(ListenEntry? entry) select;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<_ListenSelector<T>> createState() => _ListenSelectorState<T>();
}

class _ListenSelectorState<T> extends State<_ListenSelector<T>> {
  late final ListenStore _store = context.read<ListenStore>();
  late T _value = _current();
  StreamSubscription<void>? _sub;

  T _current() => widget.select(_store.entryFor(widget.bookUrl));

  @override
  void initState() {
    super.initState();
    _sub = _store.watch().listen((_) {
      final v = _current();
      if (v != _value) setState(() => _value = v);
    });
  }

  @override
  void didUpdateWidget(_ListenSelector<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _value = _current();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}

/// Giới thiệu truyện: dài thì thu gọn, chạm để xem đủ.
class _Description extends StatelessWidget {
  const _Description(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.all(16), child: ExpandableText(text, maxLines: 6));
}
