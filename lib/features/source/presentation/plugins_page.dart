import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ads/ad_banner.dart';
import '../../../core/webview/webview_engine.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../reader/presentation/reader_settings_cubit.dart';
import '../../translate/data/mirai_translator.dart';
import '../../translate/data/translator.dart';
import '../data/ai_source_scanner.dart';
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
      if (mounted) showToast(context, context.l10n.errorWithDetail(e));
    }
  }

  Future<void> _addAi() async {
    final result = await showDialog<PluginManifest>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AiSourceDialog(),
    );
    if (mounted && result != null) showToast(context, context.l10n.installedPluginVersion(result.name, result.version));
  }

  Future<void> _addRepo() async {
    final l = context.l10n;
    final url = await askText(context, title: l.addRepo, hint: 'https://…/index.json');
    if (url != null) await _run(() => _cubit.addRepo(url), done: l.repoAdded);
  }

  Future<void> _installFromUrl() async {
    final url = await askText(context, title: context.l10n.installFromUrl, hint: 'https://…/plugin.json');
    if (url == null) return;
    await _run(() async {
      final m = await _cubit.install(url);
      if (mounted) showToast(context, context.l10n.installedPluginVersion(m.name, m.version));
    });
  }

  Future<void> _uninstall(PluginManifest m) async {
    final l = context.l10n;
    final ok = await confirm(
      context,
      title: l.uninstallConfirm(m.name),
      message: l.uninstallMessage,
      action: l.uninstall,
    );
    if (ok) await _run(() => _cubit.uninstall(m.id), done: l.uninstalled(m.name));
  }

  void _install(RepoEntry e, {required bool update}) => _run(
    () => _cubit.install(e.url, id: e.id),
    done: update ? context.l10n.updatedPlugin(e.name) : context.l10n.installedPlugin(e.name),
  );

  @override
  Widget build(BuildContext context) {
    // Khung trang chỉ theo trạng thái làm mới kho; danh sách tự lắng nghe.
    final refreshing = context.select((PluginsCubit c) => c.state.refreshing);
    return Scaffold(
      appBar: PaperAppBar(
        seal: '源',
        title: Text(context.l10n.managePlugins),
        actions: [
          IconButton(tooltip: context.l10n.aiPlugin, icon: const Icon(Icons.auto_awesome), onPressed: _addAi),
          IconButton(
            tooltip: context.l10n.reloadRepos,
            icon: const Icon(Icons.refresh),
            onPressed: refreshing ? null : _cubit.refreshRepos,
          ),
          PopupMenuButton<String>(
            onSelected: (v) => v == 'ai'
                ? _addAi()
                : v == 'repo'
                ? _addRepo()
                : _installFromUrl(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'ai', child: Text(context.l10n.aiPlugin)),
              PopupMenuItem(value: 'repo', child: Text(context.l10n.addRepo)),
              PopupMenuItem(value: 'url', child: Text(context.l10n.installFromPluginJson)),
            ],
          ),
        ],
        bottom: refreshing
            ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator())
            : null,
      ),
      body: _PluginList(onInstall: _install, onUninstall: _uninstall),
      bottomNavigationBar: const AdBanner(),
    );
  }
}

class _AiSourceDialog extends StatefulWidget {
  const _AiSourceDialog();
  @override
  State<_AiSourceDialog> createState() => _AiSourceDialogState();
}

class _AiSourceDialogState extends State<_AiSourceDialog> {
  final url = TextEditingController();
  late TranslateEngine engine;
  int step = 0;
  String? error;
  String? loginUrl;
  bool cancelled = false;
  @override
  void initState() {
    super.initState();
    final selected = context.read<ReaderSettingsCubit>().state.translateEngine;
    engine = selected == TranslateEngine.chatgpt ? TranslateEngine.mirai : selected;
  }

  @override
  void dispose() {
    cancelled = true;
    url.dispose();
    super.dispose();
  }

  Future<void> start() async {
    if (step != 0) return;
    setState(() {
      step = 1;
      error = null;
      loginUrl = null;
    });
    AiSourceScanner? scanner;
    try {
      scanner = AiSourceScanner(context.read<WebViewEngine>(), engine.api, context.read<PluginRepository>());
      final result = await scanner.install(url.text, (n) => setState(() => step = n), () => cancelled || !mounted);
      if (mounted && !cancelled) Navigator.pop(context, result);
    } catch (e) {
      if (mounted && !cancelled) {
        setState(() {
          error = context.l10n.errorWithDetail(e);
          loginUrl = scanner?.loginUrl;
          step = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final busy = step > 0;
    return PopScope<PluginManifest>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) cancelled = true;
      },
      child: AlertDialog(
        scrollable: true,
        title: Text(l.aiPlugin),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.aiPluginHint),
            TextField(
              controller: url,
              onChanged: (_) {
                if (loginUrl != null) setState(() => loginUrl = null);
              },
              enabled: !busy,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(hintText: 'https://…'),
            ),
            DropdownButton<TranslateEngine>(
              value: engine,
              isExpanded: true,
              items: [
                for (final e in [TranslateEngine.mirai, TranslateEngine.codex])
                  DropdownMenuItem(value: e, child: Text(e.label)),
              ],
              onChanged: busy ? null : (e) => setState(() => engine = e!),
            ),
            if (busy) ...[
              const LinearProgressIndicator(),
              Text('$step/3  ${[l.aiPluginList, l.aiPluginDetail, l.aiPluginChapter][step - 1]}'),
            ],
            if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (loginUrl case final String login)
              TextButton.icon(
                icon: const Icon(Icons.login),
                label: Text(l.signIn),
                onPressed: () async {
                  final web = context.read<WebViewEngine>();
                  if (await openBrowser(context, url: login, title: Uri.parse(login).host) && mounted && !cancelled) {
                    web.invalidate();
                    await start();
                  }
                },
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              cancelled = true;
              Navigator.pop(context);
            },
            child: Text(l.cancel),
          ),
          FilledButton(onPressed: busy ? null : start, child: Text(l.aiPluginStart)),
        ],
      ),
    );
  }
}

typedef _InstallCallback = void Function(RepoEntry entry, {required bool update});

/// Plugin đã cài và các kho.
class _PluginList extends StatelessWidget {
  const _PluginList({required this.onInstall, required this.onUninstall});

  final _InstallCallback onInstall;
  final ValueChanged<PluginManifest> onUninstall;

  @override
  Widget build(BuildContext context) {
    final plugins = context.select((PluginsCubit c) => c.state.plugins);
    final repos = context.select((PluginsCubit c) => c.state.repos);
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _Header(context.l10n.installed)),
        if (plugins.isEmpty)
          SliverToBoxAdapter(child: ListTile(title: Text(context.l10n.noPluginsInstalled)))
        else
          SliverList.builder(
            itemCount: plugins.length,
            itemBuilder: (_, i) {
              final p = plugins[i];
              return _InstalledTile(
                key: ValueKey(p.manifest.id),
                manifest: p.manifest,
                onInstall: onInstall,
                onUninstall: onUninstall,
              );
            },
          ),
        const SliverToBoxAdapter(child: Divider()),
        for (final url in repos) _RepoSection(key: ValueKey(url), url: url, onInstall: onInstall),
      ],
    );
  }
}

/// Vòng quay khi plugin [id] đang cài / gỡ, không thì [child].
class _BusyOr extends StatelessWidget {
  const _BusyOr({required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final busy = context.select((PluginsCubit c) => c.state.busy.contains('p:$id'));
    return busy ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)) : child;
  }
}

class _InstalledTile extends StatelessWidget {
  const _InstalledTile({super.key, required this.manifest, required this.onInstall, required this.onUninstall});

  final PluginManifest manifest;
  final _InstallCallback onInstall;
  final ValueChanged<PluginManifest> onUninstall;

  @override
  Widget build(BuildContext context) {
    final m = manifest;
    final latest = context.select((PluginsCubit c) => c.state.latest(m.id));
    final canUpdate = latest != null && latest.version > m.version;
    return ListTile(
      leading: CircleAvatar(child: Text(m.language.toUpperCase())),
      title: Text(m.name),
      subtitle: Text(['v${m.version} · ${m.hosts.join(', ')}', if (m.description.isNotEmpty) m.description].join('\n')),
      isThreeLine: m.description.isNotEmpty,
      trailing: _BusyOr(
        id: m.id,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (m.loginUrl case final String login)
              IconButton(
                tooltip: context.l10n.signIn,
                icon: const Icon(Icons.login),
                onPressed: () async {
                  final source = context.read<PluginRepository>().sourceForUrl(m.baseUrl);
                  final web = context.read<WebViewEngine>();
                  if (await openBrowser(context, url: login, title: m.name)) {
                    web.invalidate();
                    for (final url in source.categories.values) {
                      source.invalidate(url);
                    }
                  }
                },
              ),
            if (canUpdate)
              IconButton(
                tooltip: context.l10n.updateTo(latest.version),
                icon: const Icon(Icons.system_update),
                onPressed: () => onInstall(latest, update: true),
              ),
            IconButton(
              tooltip: context.l10n.uninstall,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => onUninstall(m),
            ),
          ],
        ),
      ),
    );
  }
}

/// Một kho: tên, nút gỡ kho, các plugin trong kho.
class _RepoSection extends StatelessWidget {
  const _RepoSection({super.key, required this.url, required this.onInstall});

  final String url;
  final _InstallCallback onInstall;

  @override
  Widget build(BuildContext context) {
    final data = context.select((PluginsCubit c) => c.state.repoData[url]);
    final isBuiltin = url == PluginRepository.builtinRepo;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: _Header(
            data is RepoIndex ? data.name : (isBuiltin ? context.l10n.builtinRepo : url),
            subtitle: isBuiltin ? context.l10n.bundledWithApp : url,
            trailing: isBuiltin
                ? null
                : IconButton(
                    tooltip: context.l10n.removeRepo,
                    icon: const Icon(Icons.close),
                    onPressed: () => context.read<PluginsCubit>().removeRepo(url),
                  ),
          ),
        ),
        if (data == null)
          SliverToBoxAdapter(child: ListTile(title: Text(context.l10n.loading)))
        else if (data is! RepoIndex)
          SliverToBoxAdapter(
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(context.l10n.repoLoadFailed('$data')),
            ),
          )
        else if (data.entries.isEmpty)
          SliverToBoxAdapter(child: ListTile(title: Text(context.l10n.repoEmpty)))
        else
          SliverList.builder(
            itemCount: data.entries.length,
            itemBuilder: (_, i) => _RepoTile(entry: data.entries[i], onInstall: onInstall),
          ),
        const SliverToBoxAdapter(child: Divider()),
      ],
    );
  }
}

class _RepoTile extends StatelessWidget {
  const _RepoTile({required this.entry, required this.onInstall});

  final RepoEntry entry;
  final _InstallCallback onInstall;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final installedVersion = context.select((PluginsCubit c) => c.state.pluginById(e.id)?.manifest.version);
    final Widget action;
    if (installedVersion == null) {
      action = FilledButton.tonal(onPressed: () => onInstall(e, update: false), child: Text(context.l10n.install));
    } else if (e.version > installedVersion) {
      action = FilledButton.tonal(onPressed: () => onInstall(e, update: true), child: Text(context.l10n.update));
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
      trailing: _BusyOr(id: e.id, child: action),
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
