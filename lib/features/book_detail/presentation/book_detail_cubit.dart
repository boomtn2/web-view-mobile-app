import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/network/network_status.dart';
import '../../library/domain/library_repository.dart';
import '../../source/domain/book.dart';
import '../../source/domain/novel_source.dart';

class BookDetailState {
  const BookDetailState({
    this.book,
    this.index,
    this.currentStart = 0,
    this.error,
    this.offline = false,
    this.loadingIndex = false,
  });

  final BookDetail? book;

  /// Trang mục lục đang xem (nguồn chia trang mục lục).
  final ChapterIndex? index;
  final int currentStart;
  final Object? error;

  /// Không tải được bản mới, đang hiện bản lưu sẵn.
  final bool offline;
  final bool loadingIndex;

  BookDetailState copyWith({
    BookDetail? book,
    ChapterIndex? index,
    int? currentStart,
    Object? error,
    bool? offline,
    bool? loadingIndex,
  }) => BookDetailState(
    book: book ?? this.book,
    index: index ?? this.index,
    currentStart: currentStart ?? this.currentStart,
    error: error,
    offline: offline ?? this.offline,
    loadingIndex: loadingIndex ?? this.loadingIndex,
  );
}

/// Thông tin truyện và mục lục. Hiện ngay bản lưu sẵn (nếu có) trong lúc
/// tải bản mới; mất mạng thì giữ bản lưu sẵn.
class BookDetailCubit extends Cubit<BookDetailState> {
  BookDetailCubit(this.bookUrl, this._source, this._library, [this._network]) : super(const BookDetailState()) {
    _networkSub = _network?.stream.listen(_onNetwork);
  }

  final String bookUrl;
  final NovelSource _source;
  final LibraryRepository _library;
  final NetworkCubit? _network;
  StreamSubscription<NetworkState>? _networkSub;
  bool _loading = false;
  bool _pendingNetwork = false;

  /// Nguồn trả cả mục lục một lần mà dài quá thì tự chia trang cỡ này.
  static const int localPageSize = 100;

  bool get isLocalPaging {
    final b = state.book;
    return b != null && b.index.pages.isEmpty && b.index.chapters.length > localPageSize;
  }

  void _show(BookDetail book) =>
      emit(BookDetailState(book: book, index: book.index, currentStart: book.index.activeStart ?? 0));

  /// [force]: người dùng kéo để làm mới — bỏ qua bộ nhớ đệm 1 ngày.
  Future<void> load({bool force = false}) async {
    _loading = true;
    if (force) _source.invalidate(bookUrl);
    emit(state.copyWith(offline: false));
    if (state.book == null) {
      final cached = await _library.loadDetail(bookUrl);
      if (isClosed) return;
      if (cached != null && state.book == null) _show(cached);
    }
    try {
      final book = await _source.fetchBook(bookUrl);
      if (isClosed) return;
      _show(book);
      await _library.saveDetail(book);
    } catch (e) {
      if (isClosed) return;
      if (isNetworkException(e) || _network?.state.offline == true) {
        _pauseForNetwork();
      } else {
        emit(state.book != null ? state.copyWith(offline: true) : BookDetailState(error: e));
      }
    } finally {
      _loading = false;
    }
  }

  void _pauseForNetwork() {
    _pendingNetwork = true;
    emit(
      state.book != null
          ? state.copyWith(offline: true, error: NetworkUnavailableException())
          : BookDetailState(error: NetworkUnavailableException()),
    );
  }

  void _onNetwork(NetworkState network) {
    if (network.offline) {
      if (_loading) _pauseForNetwork();
      return;
    }
    if (!_pendingNetwork || network.connection != NetworkConnection.online) return;
    _pendingNetwork = false;
    unawaited(load());
  }

  /// Chuyển trang mục lục. Lỗi thì ném ra để màn hình báo.
  Future<void> loadIndexPage(IndexPage page) async {
    if (isLocalPaging) return emit(state.copyWith(currentStart: page.start));
    emit(state.copyWith(loadingIndex: true));
    try {
      final index = await _source.fetchChapterIndex(bookUrl, page);
      if (!isClosed) emit(state.copyWith(index: index, currentStart: page.start, loadingIndex: false));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(loadingIndex: false));
      if (isNetworkException(e) || _network?.state.offline == true) _pendingNetwork = true;
      rethrow;
    }
  }

  /// Toàn bộ mục lục; nguồn chia trang thì tải lần lượt từng trang. Lưu lại
  /// để đọc offline và cho trình tải về.
  Future<List<ChapterRef>> allChapters() async {
    final book = state.book;
    if (book == null) return const [];
    if (book.index.pages.isEmpty) return book.index.chapters;
    final all = <ChapterRef>[];
    for (final p in book.index.pages) {
      final idx = p.start == (book.index.activeStart ?? 0) ? book.index : await _source.fetchChapterIndex(bookUrl, p);
      all.addAll(idx.chapters);
    }
    final seen = <String>{};
    final result = [
      for (final c in all)
        if (seen.add(c.url)) c,
    ];
    await _library.saveDetail(
      book.copyWith(
        index: ChapterIndex(chapters: result, pages: const []),
      ),
    );
    return result;
  }

  @override
  Future<void> close() async {
    await _networkSub?.cancel();
    return super.close();
  }
}
