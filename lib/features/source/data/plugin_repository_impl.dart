import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/storage/app_storage.dart';
import '../../../core/utils/background.dart';
import '../../../core/webview/webview_engine.dart';
import '../../../l10n/l10n.dart';
import '../domain/ai_plugin.dart';
import '../domain/novel_source.dart';
import '../domain/plugin.dart';
import '../domain/plugin_repository.dart';
import 'cached_source.dart';
import 'plugin_source.dart';

/// Lưu plugin ở `<thư mục app>/plugins/<id>/` (plugin.json + các file .js),
/// danh sách kho ở `plugins/repos.json`. Lần chạy đầu tự cài các plugin của
/// kho đi kèm app.
class PluginRepositoryImpl implements PluginRepository {
  PluginRepositoryImpl(this._engine, {this._extraSources = const []});

  final WebViewEngine _engine;

  /// Nguồn viết sẵn bằng Dart (không phải plugin), luôn nằm sau các plugin.
  final List<NovelSource> _extraSources;

  static const Duration _timeout = Duration(seconds: 30);
  static const int _maxFileBytes = 2 * 1024 * 1024;

  final _changes = StreamController<void>.broadcast();
  Directory? _root;
  final List<String> _repos = [];
  List<LoadedPlugin> _plugins = const [];
  List<NovelSource> _sources = const [];

  @override
  Stream<void> get changes => _changes.stream;
  @override
  List<LoadedPlugin> get plugins => _plugins;
  @override
  List<NovelSource> get sources => _sources;
  @override
  List<String> get repos => List.unmodifiable(_repos);

  @override
  NovelSource sourceForUrl(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    for (final s in _sources) {
      if (s.ownsHost(host)) return s;
    }
    return MissingSource(host);
  }

  @override
  Future<void> init() async {
    _root = await AppStorage.dir('plugins');
    await Future.wait([_loadRepos(), _reload()]);

    // .seeded: id các plugin đi kèm app đã từng được cài sẵn. Plugin đi kèm mới
    // (app bản sau mới có) thì cài; plugin người dùng đã gỡ thì không cài lại.
    final seeded = File(_path('.seeded'));
    final offered = await _readSeeded(seeded);
    final previousCount = offered.length;
    var changed = false;
    try {
      final index = await fetchRepo(PluginRepository.builtinRepo);
      for (final e in index.entries) {
        final installed = _plugins.where((p) => p.manifest.id == e.id).firstOrNull;
        // Plugin cài từ bản đi kèm app thì tự nâng cấp khi app mang bản mới hơn.
        final upgrade = installed != null && installed.installedFrom == e.url && e.version > installed.manifest.version;
        if ((installed == null && !offered.contains(e.id)) || upgrade) {
          try {
            await _install(e.url);
            changed = true;
          } catch (err) {
            debugPrint('Không cài được plugin có sẵn "${e.id}": $err');
          }
        }
        offered.add(e.id);
      }
      if (offered.length != previousCount) await seeded.writeAsString(jsonEncode(offered.toList()));
    } catch (e) {
      debugPrint('Không cài được plugin có sẵn: $e');
    }
    if (changed) await _reload();
  }

  /// Id đã cài sẵn. Bản cũ ghi "1": khi đó app mới đi kèm wikicv, novel543.
  static Future<Set<String>> _readSeeded(File f) async {
    if (!await f.exists()) return {};
    try {
      final j = jsonDecode(await f.readAsString());
      if (j is List) return {for (final x in j) '$x'};
    } catch (_) {}
    return {'wikicv', 'novel543'};
  }

  /// Dùng trong test: đặt sẵn danh sách plugin, không đụng tới ổ đĩa.
  @visibleForTesting
  void debugSetPlugins(List<LoadedPlugin> plugins) {
    _plugins = plugins;
    _sources = [for (final p in plugins) CachedSource(PluginSource(p, _engine)), ..._extraSources];
  }

  // --- Kho -------------------------------------------------------------------

  @override
  Future<RepoIndex> fetchRepo(String url) async {
    final uri = _parseUrl(url);
    final json = await decodeJsonInBackground(await _fetchText(uri));
    if (json is! Map) throw FormatException(tr.errBadIndexJson);
    return RepoIndex.fromJson(Map<String, dynamic>.from(json), uri);
  }

  @override
  Future<void> addRepo(String url) async {
    final u = url.trim();
    if (_parseUrl(u).isScheme('asset')) throw FormatException(tr.errCannotAddRepo);
    await fetchRepo(u); // kiểm tra trước khi lưu
    if (_repos.contains(u)) return;
    _repos.add(u);
    await _saveRepos();
    _changes.add(null);
  }

  @override
  Future<void> removeRepo(String url) async {
    if (!_repos.remove(url)) return;
    await _saveRepos();
    _changes.add(null);
  }

  // --- Cài / gỡ --------------------------------------------------------------

  @override
  Future<PluginManifest> install(String pluginJsonUrl) async {
    final manifest = await _install(pluginJsonUrl);
    await _reload();
    _changes.add(null);
    return manifest;
  }

  @override
  Future<void> uninstall(String id) async {
    final dir = Directory(_path(id));
    if (await dir.exists()) await dir.delete(recursive: true);
    await _reload();
    _changes.add(null);
  }

  Future<PluginManifest> _install(String pluginJsonUrl) async {
    final uri = _parseUrl(pluginJsonUrl);
    final raw = await _fetchText(uri);
    final json = await decodeJsonInBackground(raw);
    if (json is! Map) throw FormatException(tr.errBadPluginJson);
    final manifest = PluginManifest.fromJson(Map<String, dynamic>.from(json));

    // Tải hết vào bộ nhớ trước, lỗi thì không đụng tới bản đang cài.
    final files = <String, String>{'plugin.json': raw};
    for (final file in manifest.scripts.values.toSet()) {
      files[file] = await _fetchText(uri.resolve(file));
    }
    files['install.json'] = jsonEncode({'from': pluginJsonUrl, 'at': DateTime.now().toIso8601String()});

    return _writeFiles(manifest, files);
  }

  @override
  Future<PluginManifest> installGenerated(AiPlugin plugin, String chapterUrl) async {
    final files = plugin.bundle(chapterUrl);
    final manifest = PluginManifest.fromJson(jsonDecode(files['plugin.json']!) as Map<String, dynamic>);
    if (_sources.any((s) => s.ownsHost(plugin.home.host) || s.ownsHost(plugin.host)) ||
        await Directory(_path(manifest.id)).exists()) {
      throw FormatException(tr.aiPluginDuplicate);
    }
    await _writeFiles(manifest, files, replace: false);
    await _reload();
    _changes.add(null);
    return manifest;
  }

  Future<PluginManifest> _writeFiles(PluginManifest manifest, Map<String, String> files, {bool replace = true}) async {
    final target = Directory(_path(manifest.id));
    final temp = Directory(_path('.tmp-${manifest.id}'));
    if (await temp.exists()) await temp.delete(recursive: true);
    await temp.create(recursive: true);
    for (final e in files.entries) {
      await File(AppStorage.join(temp.path, e.key)).writeAsString(e.value);
    }
    if (await target.exists()) {
      if (!replace) throw FormatException(tr.aiPluginDuplicate);
      await target.delete(recursive: true);
    }
    await temp.rename(target.path);
    return manifest;
  }

  // --- Nội bộ ----------------------------------------------------------------

  String _path(String name) => AppStorage.join(_root!.path, name);

  Future<void> _reload() async {
    final loaded = <LoadedPlugin>[];
    await for (final entity in _root!.list()) {
      if (entity is! Directory) continue;
      final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (name.startsWith('.')) continue;
      try {
        loaded.add(await _loadDir(entity));
      } catch (e) {
        debugPrint('Bỏ qua plugin hỏng "$name": $e');
      }
    }
    loaded.sort((a, b) => a.manifest.name.toLowerCase().compareTo(b.manifest.name.toLowerCase()));
    debugSetPlugins(loaded);
  }

  Future<LoadedPlugin> _loadDir(Directory dir) async {
    String file(String name) => AppStorage.join(dir.path, name);
    final manifest = PluginManifest.fromJson(
      Map<String, dynamic>.from(jsonDecode(await File(file('plugin.json')).readAsString()) as Map),
    );
    final (scripts, info) = await (
      Future.wait(manifest.scripts.entries.map((e) async => MapEntry(e.key, await File(file(e.value)).readAsString()))),
      AppStorage.readJson(File(file('install.json'))),
    ).wait;
    return LoadedPlugin(
      manifest: manifest,
      scripts: Map.fromEntries(scripts),
      installedFrom: info is Map ? info['from'] as String? : null,
    );
  }

  Future<void> _loadRepos() async {
    final list = await AppStorage.readJson(File(_path('repos.json')));
    if (list is List) _repos.addAll(list.whereType<String>());
  }

  Future<void> _saveRepos() => AppStorage.writeJson(File(_path('repos.json')), _repos);

  Uri _parseUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) throw FormatException(tr.errInvalidUrl(url));
    if (uri.isScheme('asset')) return uri;
    if (!(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty) {
      throw FormatException(tr.errHttpOnly(uri));
    }
    return uri;
  }

  Future<String> _fetchText(Uri uri) async {
    if (uri.isScheme('asset')) {
      return rootBundle.loadString(uri.path.replaceFirst(RegExp(r'^/+'), ''), cache: false);
    }
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final req = await client.getUrl(uri).timeout(_timeout);
      final res = await req.close().timeout(_timeout);
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}', uri: uri);
      final bytes = <int>[];
      await for (final chunk in res.timeout(_timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > _maxFileBytes) throw HttpException(tr.errFileTooLarge, uri: uri);
      }
      return utf8.decode(bytes, allowMalformed: true);
    } finally {
      client.close(force: true);
    }
  }
}
