import 'package:flutter_bloc/flutter_bloc.dart';

import '../../library/domain/chapter_repository.dart';
import '../../library/domain/library_repository.dart';
import '../../source/domain/book.dart';
import '../../source/domain/novel_source.dart';
import '../../source/domain/plugin_repository.dart';
import '../../translate/data/saved_translation.dart';

class ReaderState {
  const ReaderState({
    required this.url,
    this.chapter,
    this.saved,
    this.loading = false,
    this.error,
    this.bookUrl,
    this.bookTitle = '',
    this.startFraction = 0,
    this.toc,
    this.tocLoading = false,
  });

  /// Chương đang mở (hoặc đang tải).
  final String url;
  final ChapterContent? chapter;
  final SavedTranslation? saved;
  final bool loading;
  final Object? error;
  final String? bookUrl;
  final String bookTitle;

  /// Vị trí bắt đầu khi hiện [chapter] (0..1; 1 = trang cuối).
  final double startFraction;
  final BookDetail? toc;
  final bool tocLoading;

  ReaderState copyWith({
    String? url,
    ChapterContent? chapter,
    SavedTranslation? saved,
    bool? loading,
    Object? error,
    String? bookUrl,
    String? bookTitle,
    double? startFraction,
    BookDetail? toc,
    bool? tocLoading,
  }) => ReaderState(
    url: url ?? this.url,
    chapter: chapter ?? this.chapter,
    saved: chapter == null ? this.saved : saved,
    loading: loading ?? this.loading,
    error: error,
    bookUrl: bookUrl ?? this.bookUrl,
    bookTitle: bookTitle ?? this.bookTitle,
    startFraction: startFraction ?? this.startFraction,
    toc: toc ?? this.toc,
    tocLoading: tocLoading ?? this.tocLoading,
  );
}

/// Tải chương (ưu tiên bản offline), ghi lịch sử và chỗ đang đọc, tải trước
/// chương sau, lấy mục lục cho ngăn kéo.
class ReaderCubit extends Cubit<ReaderState> {
  ReaderCubit({
    required String chapterUrl,
    String? bookUrl,
    String? bookTitle,
    required this._chapters,
    required this._library,
    required this._plugins,
    this.translationId,
  }) : super(ReaderState(url: chapterUrl, bookUrl: bookUrl, bookTitle: bookTitle ?? ''));

  final ChapterRepository _chapters;
  final LibraryRepository _library;
  final PluginRepository _plugins;
  final String Function()? translationId;

  NovelSource get source => _plugins.sourceForUrl(state.url);

  String? get coverUrl => state.toc?.coverUrl ?? _library.books[state.bookUrl]?.coverUrl;

  /// Ngôn ngữ của chương đang mở (chọn yêu cầu dịch).
  String get language => source.languageOf(state.url);

  int _generation = 0;
  String? _displayedUrl;

  void cancelLoad() {
    if (isClosed || !state.loading) return;
    _generation++;
    emit(state.copyWith(url: _displayedUrl, loading: false));
  }

  Future<void> load({double progress = 0, bool refresh = false}) => _load(state.url, progress, refresh);

  Future<void> _load(String url, double progress, bool refresh) async {
    if (isClosed || state.loading) return;
    final generation = ++_generation;
    emit(state.copyWith(url: url, loading: true));
    try {
      final chapter = await _chapters.get(url, refresh: refresh);
      if (isClosed || generation != _generation) return;
      final saved = translationId == null
          ? null
          : await SavedTranslation.lookup(
              chapter,
              language: language,
              legacyId: translationId!(),
            );
      if (isClosed || generation != _generation) return;
      _displayedUrl = url;
      final bookUrl = state.bookUrl ?? chapter.bookUrl ?? _bookOfChapter(url);
      final bookTitle = state.bookTitle.isEmpty ? chapter.bookTitle : state.bookTitle;
      emit(
        state.copyWith(
          chapter: chapter,
          saved: saved,
          loading: false,
          bookUrl: bookUrl,
          bookTitle: bookTitle,
          startFraction: progress,
        ),
      );
      if (bookUrl != null) {
        _library.recordChapter(
          bookUrl: bookUrl,
          bookTitle: bookTitle,
          chapterUrl: url,
          chapterTitle: chapter.title,
          progress: progress,
        );
      }
      _chapters.prefetch(chapter.nextUrl);
    } catch (e) {
      if (!isClosed && generation == _generation) emit(state.copyWith(loading: false, error: e));
    }
  }

  /// Mở chương [url]. [fromEnd]: bắt đầu ở trang cuối (khi lật lùi qua chương trước).
  void goTo(String? url, {bool fromEnd = false}) {
    if (url != null) _load(url, fromEnd ? 1 : 0, false);
  }

  void reportProgress(double fraction) {
    final bookUrl = state.bookUrl;
    if (bookUrl != null && _displayedUrl != null) _library.updateProgress(bookUrl, _displayedUrl!, fraction);
  }

  Future<void> loadToc() async {
    final bookUrl = state.bookUrl;
    if (bookUrl == null || state.tocLoading || state.toc != null) return;
    emit(state.copyWith(tocLoading: true));
    var toc = await _library.loadDetail(bookUrl);
    if (toc == null) {
      try {
        toc = await source.fetchBook(bookUrl);
        await _library.saveDetail(toc);
      } catch (_) {}
    }
    if (!isClosed) emit(state.copyWith(toc: toc, tocLoading: false));
  }

  String? _bookOfChapter(String chapterUrl) {
    for (final b in _library.books.values) {
      if (b.lastChapterUrl == chapterUrl || b.read.contains(chapterUrl) || b.downloaded.contains(chapterUrl)) {
        return b.url;
      }
    }
    return null;
  }

  @override
  Future<void> close() async {
    _generation++;
    await _library.flush();
    return super.close();
  }
}
