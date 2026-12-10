import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paper/paper.dart';

import '../../../core/widgets/dialogs.dart';
import '../domain/plugin.dart';
import '../domain/plugin_repository.dart';
import 'plugins_cubit.dart';

/// Quản lý plugin: plugin đã cài, các kho, cài/cập nhật/gỡ, thêm kho,
/// cài thẳng từ URL plugin.json.
class PluginsPage extends StatefulWidget {
  const PluginsPage({super.key});

  @override
  State<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends State<PluginsPage> {
  PluginsCubit get _cubit => context.read<PluginsCubit>();

  @override
  void initState() {
    super.initState();
    _cubit.refreshRepos();
  }

  Future<void> _run(Future<void> Function() task, {String? done}) async {
    try {
      await task();
      if (mounted && done != null) showToast(context, done);
    } catch (e) {
      if (mounted) showToast(context, 'Lỗi: $e');
    }
  }

  Future<void> _addRepo() async {
    final url = await askText(context, title: 'Thêm kho plugin', hint: 'https://…/index.json');
    if (url != null) await _run(() => _cubit.addRepo(url), done: 'Đã thêm kho.');
  }

  Future<void> _installFromUrl() async {
    final url = await askText(context, title: 'Cài plugin từ URL', hint: 'https://…/plugin.json');
    if (url == null) return;
    await _run(() async {
      final m = await _cubit.install(url);
      if (mounted) showToast(context, 'Đã cài ${m.name} (v${m.version}).');
    });
  }

  Future<void> _uninstall(PluginManifest m) async {
    final ok = await confirm(
      context,
      title: 'Gỡ ${m.name}?',
      message: 'Có thể cài lại từ kho bất cứ lúc nào.',
      action: 'Gỡ',
    );
    if (ok) await _run(() => _cubit.uninstall(m.id), done: 'Đã gỡ ${m.name}.');
  }

  void _install(RepoEntry e, {required bool update}) =>
      _run(() => _cubit.install(e.url, id: e.id), done: update ? 'Đã cập nhật ${e.name}.' : 'Đã cài ${e.name}.');

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PluginsCubit, PluginsState>(
      builder: (context, state) => Scaffold(
        appBar: PaperAppBar(
          seal: '源',
          title: const Text('Quản lý plugin'),
          actions: [
            IconButton(
              tooltip: 'Tải lại các kho',
              icon: const Icon(Icons.refresh),
              onPressed: state.refreshing ? null : _cubit.refreshRepos,
            ),
            PopupMenuButton<String>(
              onSelected: (v) => v == 'repo' ? _addRepo() : _installFromUrl(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'repo', child: Text('Thêm kho plugin')),
                PopupMenuItem(value: 'url', child: Text('Cài từ URL plugin.json')),
              ],
            ),
          ],
          bottom: state.refreshing
              ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator())
              : null,
        ),
        body: ListView(
          children: [
            const _Header('Đã cài'),
            if (state.plugins.isEmpty)
              const ListTile(title: Text('Chưa cài plugin nào. Chọn một plugin trong kho bên dưới.')),
            for (final p in state.plugins) _installedTile(state, p.manifest),
            const Divider(),
            for (final url in state.repos) ..._repoSection(state, url),
          ],
        ),
      ),
    );
  }

  Widget _busyOr(PluginsState state, String key, Widget child) => state.busy.contains(key)
      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
      : child;

  Widget _installedTile(PluginsState state, PluginManifest m) {
    final latest = state.latest(m.id);
    final canUpdate = latest != null && latest.version > m.version;
    return ListTile(
      leading: CircleAvatar(child: Text(m.language.toUpperCase())),
      title: Text(m.name),
      subtitle: Text(['v${m.version} · ${m.hosts.join(', ')}', if (m.description.isNotEmpty) m.description].join('\n')),
      isThreeLine: m.description.isNotEmpty,
      trailing: _busyOr(
        state,
        'p:${m.id}',
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canUpdate)
              IconButton(
                tooltip: 'Cập nhật lên v${latest.version}',
                icon: const Icon(Icons.system_update),
                onPressed: () => _install(latest, update: true),
              ),
            IconButton(tooltip: 'Gỡ', icon: const Icon(Icons.delete_outline), onPressed: () => _uninstall(m)),
          ],
        ),
      ),
    );
  }

  List<Widget> _repoSection(PluginsState state, String url) {
    final data = state.repoData[url];
    final isBuiltin = url == PluginRepository.builtinRepo;
    return [
      _Header(
        data is RepoIndex ? data.name : (isBuiltin ? 'Kho có sẵn' : url),
        subtitle: isBuiltin ? 'Đi kèm app' : url,
        trailing: isBuiltin
            ? null
            : IconButton(tooltip: 'Xoá kho', icon: const Icon(Icons.close), onPressed: () => _cubit.removeRepo(url)),
      ),
      if (data == null)
        const ListTile(title: Text('Đang tải…'))
      else if (data is! RepoIndex)
        ListTile(leading: const Icon(Icons.error_outline), title: Text('Không tải được kho: $data'))
      else if (data.entries.isEmpty)
        const ListTile(title: Text('Kho trống.'))
      else
        for (final e in data.entries) _repoTile(state, e),
      const Divider(),
    ];
  }

  Widget _repoTile(PluginsState state, RepoEntry e) {
    final installed = state.pluginById(e.id);
    final Widget action;
    if (installed == null) {
      action = FilledButton.tonal(onPressed: () => _install(e, update: false), child: const Text('Cài'));
    } else if (e.version > installed.manifest.version) {
      action = FilledButton.tonal(onPressed: () => _install(e, update: true), child: const Text('Cập nhật'));
    } else {
      action = const Icon(Icons.check);
    }
    return ListTile(
      title: Text(e.name),
      subtitle: Text(
        [
          'v${e.version}${e.language.isEmpty ? '' : ' · ${e.language}'}',
          if (e.description.isNotEmpty) e.description,
        ].join('\n'),
      ),
      trailing: _busyOr(state, 'p:${e.id}', action),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title, {this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      dense: true,
      title: Text(title, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
      subtitle: subtitle == null ? null : Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: trailing,
    );
  }
}
