import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/ads/feed_ad.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import 'book_tile.dart';
import 'search_cubit.dart';

/// Tìm truyện trên một nguồn.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() {
    FocusScope.of(context).unfocus();
    context.read<SearchCubit>().search(_query.text);
  }

  @override
  Widget build(BuildContext context) {
    final source = context.read<SearchCubit>().source;
    return Scaffold(
      appBar: PaperAppBar(
        title: TextField(
          controller: _query,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(hintText: source.searchHint, border: InputBorder.none),
          onSubmitted: (_) => _search(),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: _search),
          if (source.searchFilters != null)
            IconButton(
              icon: const Icon(Icons.tune),
              tooltip: context.l10n.filterSearch,
              onPressed: () => context.push(Routes.filterSearch(source.id)),
            ),
        ],
      ),
      body: BlocBuilder<SearchCubit, SearchState>(
        builder: (context, state) {
          final results = state.results;
          if (state.loading) return const Center(child: CircularProgressIndicator());
          if (state.error != null) {
            return ErrorView(error: state.error!, onRetry: context.read<SearchCubit>().search);
          }
          if (results == null) return Center(child: Text(context.l10n.searchOn(source.name)));
          if (results.isEmpty) return Center(child: Text(context.l10n.noSearchResults));
          final rows = FeedRows(results.length, 8);
          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, row) {
              final i = rows.sourceIndex(row);
              if (i == null) return FeedAd(key: ValueKey(row), format: FeedFormat.inline);
              return BookTile(key: ValueKey(results[i].url), book: results[i]);
            },
          );
        },
      ),
    );
  }
}
