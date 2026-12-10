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
        appBar: const PaperAppBar(seal: '寻', title: Text('Khám phá')),
        body: EmptyView(
          icon: Icons.extension_outlined,
          text: 'Chưa có nguồn truyện nào. Cài plugin để đọc truyện từ các trang web.',
          action: PaperButton(
            icon: const Icon(Icons.extension),
            label: const Text('Quản lý plugin'),
            onPressed: () => context.push(Routes.plugins),
          ),
        ),
      );
    }
    return _SourceView(key: ValueKey(source), source: source, sources: sources);
  }
}

class _SourceView extends StatelessWidget {
  const _SourceView({super.key, required this.source, required this.sources});

  final NovelSource source;
  final List<NovelSource> sources;

  @override
  Widget build(BuildContext context) {
    final categories = source.categories;
    final loginUrl = source.loginUrl;
    return DefaultTabController(
      length: categories.length,
      child: Scaffold(
        appBar: PaperAppBar(
          seal: '寻',
          title: PopupMenuButton<String>(
            tooltip: 'Chọn nguồn truyện',
            initialValue: source.id,
            onSelected: (id) => id.isEmpty ? context.push(Routes.plugins) : context.read<ExploreCubit>().select(id),
            itemBuilder: (_) => [
              for (final s in sources) PopupMenuItem(value: s.id, child: Text(s.name)),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: '',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.extension),
                  title: Text('Quản lý plugin'),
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
              tooltip: 'Tìm truyện',
              icon: const Icon(Icons.search),
              onPressed: () => context.push(Routes.search(source.id)),
            ),
            IconButton(
              tooltip: loginUrl != null ? 'Đăng nhập' : 'Mở trang web',
              icon: Icon(loginUrl != null ? Icons.account_circle : Icons.open_in_browser),
              onPressed: () => openBrowser(context, url: loginUrl ?? '${source.baseUrl}/', title: source.name),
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
          children: [for (final url in categories.values) BookListView(source: source, url: url)],
        ),
      ),
    );
  }
}
