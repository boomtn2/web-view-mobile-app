import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/network/network_status.dart';
import '../../source/domain/book.dart';
import '../../source/domain/novel_source.dart';

class BookListState {
  const BookListState({this.sections = const [], this.nextPageUrl, this.loading = false, this.error});

  final List<BookSection> sections;
  final String? nextPageUrl;
  final bool loading;
  final Object? error;

  bool get hasMore => nextPageUrl != null;
}

/// Danh sách truyện của một trang; [loadMore] nối trang sau vào cuối (cuộn vô hạn).
class BookListCubit extends Cubit<BookListState> {
  BookListCubit(this._source, this._url, [this._network]) : super(const BookListState()) {
    _networkSub = _network?.stream.listen(_onNetwork);
  }

  final NovelSource _source;
  final String _url;
  final NetworkCubit? _network;
  StreamSubscription<NetworkState>? _networkSub;
  int _generation = 0;
  ({String url, bool reset})? _pendingNetwork;

  /// [force]: người dùng kéo để làm mới — bỏ qua bộ nhớ đệm 1 ngày.
  Future<void> refresh({bool force = false}) {
    if (force) _source.invalidate(_url);
    return _load(_url, reset: true);
  }

  /// Tải trang sau. Gọi nhiều lần cũng chỉ chạy một request; sau lỗi gọi lại để thử lại.
  Future<void> loadMore() async {
    final next = state.nextPageUrl;
    if (next != null && !state.loading) await _load(next);
  }

  Future<void> _load(String url, {bool reset = false}) async {
    final generation = ++_generation;
    final prevNext = state.nextPageUrl;
    emit(
      BookListState(
        // Làm mới vẫn giữ danh sách cũ trên màn hình tới khi có trang mới.
        sections: state.sections,
        nextPageUrl: reset ? null : state.nextPageUrl,
        loading: true,
      ),
    );
    try {
      final page = await _source.fetchBookList(url);
      if (isClosed || generation != _generation) return;
      // Trang sau đôi khi lặp lại vài truyện của trang trước: bỏ trùng theo url.
      final base = reset ? const <BookSection>[] : state.sections;
      final seen = {
        for (final s in base)
          for (final b in s.books) b.url,
      };
      final added = [
        for (final s in page.sections)
          BookSection(
            title: s.title,
            viewAllUrl: s.viewAllUrl,
            books: [
              for (final b in s.books)
                if (seen.add(b.url)) b,
            ],
          ),
      ].where((s) => s.books.isNotEmpty || s.viewAllUrl != null).toList();
      // Trang không thêm truyện mới nào (hoặc trỏ lại chính nó) thì dừng, tránh tải vòng lặp.
      final grew = added.any((s) => s.books.isNotEmpty);
      final next = page.nextPageUrl == url || (!reset && !grew) ? null : page.nextPageUrl;
      emit(BookListState(sections: [...base, ...added], nextPageUrl: next));
    } catch (e) {
      if (isClosed || generation != _generation) return;
      if (isNetworkException(e) || _network?.state.offline == true) {
        _pauseForNetwork(url, reset);
        return;
      }
      // Làm mới lỗi: giữ nguyên danh sách cũ và trang sau của nó.
      emit(BookListState(sections: state.sections, nextPageUrl: prevNext, error: e));
    }
  }

  void _pauseForNetwork(String url, bool reset) {
    if (isClosed) return;
    _generation++;
    _pendingNetwork = (url: url, reset: reset);
    emit(BookListState(sections: state.sections, nextPageUrl: state.nextPageUrl, error: NetworkUnavailableException()));
  }

  void _onNetwork(NetworkState network) {
    if (network.offline) {
      if (state.loading) _pauseForNetwork(state.nextPageUrl ?? _url, state.nextPageUrl == null);
      return;
    }
    final pending = _pendingNetwork;
    if (pending == null || network.connection != NetworkConnection.online) return;
    _pendingNetwork = null;
    unawaited(_load(pending.url, reset: pending.reset));
  }

  @override
  Future<void> close() async {
    _generation++;
    await _networkSub?.cancel();
    return super.close();
  }
}
