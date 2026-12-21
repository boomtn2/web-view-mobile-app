import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/bootstrap.dart';
import '../domain/novel_source.dart';
import '../domain/plugin.dart';
import '../domain/plugin_repository.dart';

class PluginsState {
  const PluginsState({
    this.plugins = const [],
    this.sources = const [],
    this.repos = const [],
    this.repoData = const {},
    this.busy = const {},
    this.refreshing = false,
  });

  final List<LoadedPlugin> plugins;
  final List<NovelSource> sources;

  /// Mọi kho, kho đi kèm app đứng đầu.
  final List<String> repos;

  /// URL kho → [RepoIndex] hoặc lỗi khi tải.
  final Map<String, Object> repoData;

  /// Khoá các thao tác đang chạy (`p:<id>`, `repo:<url>`...).
  final Set<String> busy;
  final bool refreshing;

  LoadedPlugin? pluginById(String id) {
    for (final p in plugins) {
      if (p.manifest.id == id) return p;
    }
    return null;
  }

  NovelSource? sourceById(String id) {
    for (final s in sources) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Bản mới nhất của plugin [id] trong các kho đã tải.
  RepoEntry? latest(String id) {
    RepoEntry? best;
    for (final v in repoData.values) {
      if (v is! RepoIndex) continue;
      for (final e in v.entries) {
        if (e.id == id && (best == null || e.version > best.version)) best = e;
      }
    }
    return best;
  }

  PluginsState copyWith({
    List<LoadedPlugin>? plugins,
    List<NovelSource>? sources,
    List<String>? repos,
    Map<String, Object>? repoData,
    Set<String>? busy,
    bool? refreshing,
  }) => PluginsState(
    plugins: plugins ?? this.plugins,
    sources: sources ?? this.sources,
    repos: repos ?? this.repos,
    repoData: repoData ?? this.repoData,
    busy: busy ?? this.busy,
    refreshing: refreshing ?? this.refreshing,
  );
}

/// Danh sách plugin/nguồn cho toàn app, và các thao tác cài/gỡ/kho.
class PluginsCubit extends Cubit<PluginsState> {
  PluginsCubit(this._repo) : super(const PluginsState()) {
    _sync();
    _sub = _repo.changes.listen((_) => _sync());
  }

  final PluginRepository _repo;
  late final StreamSubscription<void> _sub;
  late final Future<void> _ready = _initialize();

  Future<void> ensureLoaded() => _ready;

  Future<void> _initialize() async {
    await guardInit('plugins', _repo.init(), null);
    if (!isClosed) _sync();
  }

  void _sync() => emit(
    state.copyWith(
      plugins: _repo.plugins,
      sources: _repo.sources,
      repos: [PluginRepository.builtinRepo, ..._repo.repos],
    ),
  );

  Future<void> refreshRepos() async {
    emit(state.copyWith(refreshing: true));
    await Future.wait([
      for (final url in state.repos)
        _repo.fetchRepo(url).then<Object>((r) => r, onError: (Object e) => e).then(_setRepoData(url)),
    ]);
    emit(state.copyWith(refreshing: false));
  }

  void Function(Object) _setRepoData(String url) =>
      (v) => emit(state.copyWith(repoData: {...state.repoData, url: v}));

  Future<void> _guard(String key, Future<void> Function() task) async {
    emit(state.copyWith(busy: {...state.busy, key}));
    try {
      await task();
    } finally {
      emit(state.copyWith(busy: {...state.busy}..remove(key)));
    }
  }

  Future<void> addRepo(String url) => _guard('repo:$url', () async {
    await _repo.addRepo(url);
    _setRepoData(url.trim())(await _repo.fetchRepo(url));
  });

  Future<void> removeRepo(String url) async {
    await _repo.removeRepo(url);
    emit(state.copyWith(repoData: {...state.repoData}..remove(url)));
  }

  Future<PluginManifest> install(String pluginJsonUrl, {String? id}) async {
    late PluginManifest m;
    await _guard('p:${id ?? pluginJsonUrl}', () async => m = await _repo.install(pluginJsonUrl));
    return m;
  }

  Future<void> uninstall(String id) => _guard('p:$id', () => _repo.uninstall(id));

  @override
  Future<void> close() {
    _sub.cancel();
    return super.close();
  }
}
