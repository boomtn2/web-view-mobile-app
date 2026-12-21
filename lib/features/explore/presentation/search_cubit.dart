import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/network/network_status.dart';
import '../../source/domain/book.dart';
import '../../source/domain/novel_source.dart';

class SearchState {
  const SearchState({this.query = '', this.results, this.loading = false, this.error});

  final String query;

  /// null: chưa tìm.
  final List<BookSummary>? results;
  final bool loading;
  final Object? error;
}

class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this.source, [this._network]) : super(const SearchState()) {
    _networkSub = _network?.stream.listen(_onNetwork);
  }

  final NovelSource source;
  final NetworkCubit? _network;
  StreamSubscription<NetworkState>? _networkSub;
  ({String query})? _pendingNetwork;
  int _generation = 0;

  Future<void> search([String? query]) async {
    final q = (query ?? state.query).trim();
    if (q.isEmpty) return;
    final generation = ++_generation;
    emit(SearchState(query: q, loading: true));
    try {
      final page = await source.search(q);
      if (isClosed || generation != _generation || state.query != q) return;
      emit(SearchState(query: q, results: [for (final s in page.sections) ...s.books]));
    } catch (e) {
      if (isClosed || generation != _generation || state.query != q) return;
      if (isNetworkException(e) || _network?.state.offline == true) {
        _pauseForNetwork(q);
      } else {
        emit(SearchState(query: q, error: e));
      }
    }
  }

  void _pauseForNetwork(String query) {
    _generation++;
    _pendingNetwork = (query: query);
    emit(SearchState(query: query, error: NetworkUnavailableException()));
  }

  void _onNetwork(NetworkState network) {
    if (network.offline) {
      if (state.loading) _pauseForNetwork(state.query);
      return;
    }
    final pending = _pendingNetwork;
    if (pending == null || network.connection != NetworkConnection.online) return;
    _pendingNetwork = null;
    unawaited(search(pending.query));
  }

  @override
  Future<void> close() async {
    _generation++;
    await _networkSub?.cancel();
    return super.close();
  }
}
