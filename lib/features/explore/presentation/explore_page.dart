import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paper/paper.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../source/domain/novel_source.dart';
import '../../source/presentation/plugins_cubit.dart';
import 'book_list_view.dart';
import 'explore_cubit.dart';
import '../../../l10n/l10n.dart';

/// Khám phá: chọn nguồn (plugin), các tab danh sách, tìm kiếm, đăng nhập.
class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final sources = context.select((PluginsCubit c) => c.state.sources);
    final selected = context.watch<ExploreCubit>().state;
    // Nguồn đang chọn có thể vừa bị gỡ: quay về nguồn đầu tiên.
    final source = sources.where((s) => s.id == selected).firstOrNull ?? sources.firstOrNull;
    if (source == null) {
      return Scaffold(
        appBar: PaperAppBar(seal: '寻', title: Text(context.l10n.navExplore)),
        body: EmptyView(
          icon: Icons.extension_outlined,
          text: context.l10n.noSources,
          action: PaperButton(
            icon: const Icon(Icons.extension),
            label: Text(context.l10n.managePlugins),
            onPressed: () => context.push(Routes.plugins),
          ),
        ),
      );
    }
    return _SourceView(key: ValueKey(source), source: source, sources: sources);
  }
}

class _SourceView extends StatefulWidget {
  const _SourceView({super.key, required this.source, required this.sources});

  final NovelSource source;
  final List<NovelSource> sources;

  @override
  State<_SourceView> createState() => _SourceViewState();
}

class _SourceViewState extends State<_SourceView> {
  /// Tăng sau khi đăng nhập: dựng lại các tab để tải lại danh sách.
  int _session = 0;

  Future<void> _signIn(String url) async {
    final source = widget.source;
    if (!await openBrowser(context, url: url, title: source.name)) return;
    // Bấm "Xong": bỏ bản đệm (lúc chưa đăng nhập) rồi tải lại.
    for (final u in source.categories.values) {
      source.invalidate(u);
    }
    if (mounted) setState(() => _session++);
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final sources = widget.sources;
    final categories = source.categories;
    final loginUrl = source.loginUrl;
    return DefaultTabController(
      length: categories.length,
      child: Scaffold(
        appBar: PaperAppBar(
          seal: '寻',
          title: PopupMenuButton<String>(
            tooltip: context.l10n.chooseSource,
            initialValue: source.id,
            onSelected: (id) => id.isEmpty ? context.push(Routes.plugins) : context.read<ExploreCubit>().select(id),
            itemBuilder: (_) => [
              for (final s in sources) PopupMenuItem(value: s.id, child: Text(s.name)),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: '',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.extension),
                  title: Text(context.l10n.managePlugins),
                ),
              ),
            ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(source.name, overflow: TextOverflow.ellipsis)),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
          actions: [
            IconButton(
              tooltip: context.l10n.searchBooks,
              icon: const Icon(Icons.search),
              onPressed: () => context.push(Routes.search(source.id)),
            ),
            if (source.searchFilters != null)
              IconButton(
                tooltip: context.l10n.filterSearch,
                icon: const Icon(Icons.tune),
                onPressed: () => context.push(Routes.filterSearch(source.id)),
              ),
            IconButton(
              tooltip: loginUrl != null ? context.l10n.signIn : context.l10n.openWebsite,
              icon: Icon(loginUrl != null ? Icons.account_circle : Icons.open_in_browser),
              onPressed: () => _signIn(loginUrl ?? '${source.baseUrl}/'),
            ),
          ],
          bottom: categories.length > 1
              ? TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [for (final name in categories.keys) Tab(text: name)],
                )
              : null,
        ),
        body: TabBarView(
          children: [
            for (final url in categories.values)
              BookListView(key: ValueKey('$_session|$url'), source: source, url: url),
          ],
        ),
      ),
    );
  }
}
