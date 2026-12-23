import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/ads/feed_ad.dart';
import '../../../core/network/network_status.dart';
import '../../../core/widgets/error_view.dart';
import '../../../l10n/l10n.dart';
import '../../source/domain/book.dart';
import '../../source/domain/novel_source.dart';
import 'book_list_cubit.dart';
import 'book_tile.dart';

/// Danh sách truyện của trang [url], chia theo nhóm.
class BookListView extends StatelessWidget {
  const BookListView({super.key, required this.source, required this.url});

  final NovelSource source;
  final String url;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => BookListCubit(source, url, context.read<NetworkCubit>())..refresh(),
    child: _BookList(source: source),
  );
}

class _BookList extends StatefulWidget {
  const _BookList({required this.source});

  final NovelSource source;

  @override
  State<_BookList> createState() => _BookListState();
}

// Giữ danh sách khi chuyển qua lại giữa các tab.
class _BookListState extends State<_BookList> with AutomaticKeepAliveClientMixin {
  /// Còn cách cuối danh sách bấy nhiêu dòng thì tải trang sau.
  static const _prefetchRows = 6;

  @override
  bool get wantKeepAlive => true;

  // Danh sách phẳng (tiêu đề nhóm + truyện) dựng lại chỉ khi sections đổi.
  List<BookSection>? _flatFor;
  List<Object> _rows = const [];

  List<Object> _flatten(List<BookSection> sections) {
    if (!identical(sections, _flatFor)) {
      _flatFor = sections;
      final rows = <Object>[];
      var count = 0;
      for (final section in sections) {
        if (section.title.isNotEmpty || section.viewAllUrl != null) rows.add(section);
        for (final book in section.books) {
          rows.add(book);
          if (++count % 10 == 0) rows.add(FeedFormat.small);
        }
      }
      _rows = rows;
    }
    return _rows;
  }

  void _maybeLoadMore(BookListState state) {
    if (!state.hasMore || state.loading || state.error != null) return;
    // Không gọi emit trong lúc build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BookListCubit>().loadMore();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cubit = context.read<BookListCubit>();
    return BlocBuilder<BookListCubit, BookListState>(
      builder: (context, state) {
        if (state.sections.isEmpty) {
          if (state.loading) return const Center(child: CircularProgressIndicator());
          if (state.error != null) return ErrorView(error: state.error!, onRetry: cubit.refresh);
          return Center(child: Text(context.l10n.noBooks));
        }
        final rows = _flatten(state.sections);
        final showFooter = state.loading || state.error != null || state.hasMore;
        return RefreshIndicator(
          onRefresh: () => cubit.refresh(force: true),
          child: ListView.builder(
            itemCount: rows.length + (showFooter ? 1 : 0),
            itemBuilder: (context, i) {
              if (i >= rows.length - _prefetchRows) _maybeLoadMore(state);
              if (i < rows.length) {
                final row = rows[i];
                if (row is FeedFormat) return FeedAd(key: ValueKey(i), format: row);
                return row is BookSection
                    ? _SectionHeader(source: widget.source, section: row)
                    : BookTile(key: ValueKey((row as BookSummary).url), book: row);
              }
              return _Footer(state: state, onRetry: state.hasMore ? cubit.loadMore : cubit.refresh);
            },
          ),
        );
      },
    );
  }
}

/// Dòng cuối: đang tải trang sau, hoặc báo lỗi kèm nút thử lại.
class _Footer extends StatelessWidget {
  const _Footer({required this.state, required this.onRetry});

  final BookListState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final error = state.error;
    if (error == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
      );
    }
    return ErrorView(error: error, onRetry: onRetry);
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.source, required this.section});

  final NovelSource source;
  final BookSection section;

  @override
  Widget build(BuildContext context) {
    final viewAll = section.viewAllUrl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
      child: Row(
        children: [
          Expanded(child: Text(section.title, style: Theme.of(context).textTheme.titleMedium)),
          if (viewAll != null)
            TextButton(
              onPressed: () => context.push(Routes.bookList(source.id, viewAll, section.title)),
              child: Text(context.l10n.seeAll),
            ),
        ],
      ),
    );
  }
}
