import 'package:flutter_bloc/flutter_bloc.dart';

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
  SearchCubit(this.source) : super(const SearchState());

  final NovelSource source;

  Future<void> search([String? query]) async {
    final q = (query ?? state.query).trim();
    if (q.isEmpty) return;
    emit(SearchState(query: q, loading: true));
    try {
      final page = await source.search(q);
      if (isClosed || state.query != q) return;
      emit(SearchState(query: q, results: [for (final s in page.sections) ...s.books]));
    } catch (e) {
      if (!isClosed && state.query == q) emit(SearchState(query: q, error: e));
    }
  }
}
