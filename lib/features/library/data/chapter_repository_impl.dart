import 'dart:async';
import 'dart:collection';
import 'dart:io';

import '../../../core/storage/app_storage.dart';
import '../../../core/storage/comic_files.dart';
import '../../../core/storage/disk_cache.dart';
import '../../../core/widgets/cached_image.dart';
import '../../source/domain/book.dart';
import '../../source/domain/plugin_repository.dart';
import '../../translate/data/saved_translation.dart';
import '../domain/chapter_repository.dart';

/// Thứ tự tìm chương: bộ nhớ (vài chương gần nhất) → bản đã tải về
/// (`library/chapters/<khoá>.json`, giữ mãi) → bộ nhớ đệm trên đĩa
/// ([DiskCache.data], 1 ngày) → trang web. Gộp các yêu cầu trùng nhau.
class ChapterRepositoryImpl implements ChapterRepository {
  ChapterRepositoryImpl(this._plugins);

  final PluginRepository _plugins;

  static const int _memoryLimit = 12;

  final LinkedHashMap<String, ChapterContent> _memory = LinkedHashMap();
  final Map<String, Future<ChapterContent>> _inflight = {};
  Directory? _dir;

  Future<File> _file(String url) async {
    _dir ??= await AppStorage.dir('library${Platform.pathSeparator}chapters');
    return File(AppStorage.join(_dir!.path, '${urlKey(url)}.json'));
  }

  @override
  Future<bool> isDownloaded(String url) async => (await _file(url)).exists();

  Future<ChapterContent?> _readOffline(String url) async {
    final j = await AppStorage.readJson(await _file(url));
    if (j is! Map) return null;
    try {
      return ChapterContent.fromJson(Map<String, dynamic>.from(j));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveOffline(ChapterContent chapter) async {
    final files = ComicFiles(chapter.url, download: true);
    for (final url in chapter.images) {
      await files.save(url, () => ImageFileCache.instance.bytes(url, {'Referer': chapter.url}));
    }
    await AppStorage.writeJson(await _file(chapter.url), chapter.toJson());
  }

  @override
  Future<void> deleteOffline(Iterable<String> urls) async {
    for (final u in urls) {
      final f = await _file(u);
      if (await f.exists()) await f.delete();
      await ComicFiles(u, download: true).remove();
      _memory.remove(u);
    }
  }

  @override
  Future<ChapterContent> get(String url, {bool refresh = false}) {
    if (!refresh) {
      final m = _memory.remove(url);
      if (m != null) {
        _memory[url] = m; // đưa lên cuối: mới dùng
        return Future.value(m);
      }
    }
    // Callback không được trả về Future: `remove` trả về chính Future này,
    // whenComplete sẽ chờ nó, tức là tự chờ chính mình mãi mãi.
    return _inflight[url] ??= _load(url, refresh).whenComplete(() {
      _inflight.remove(url);
    });
  }

  @override
  void prefetch(String? url) {
    if (url == null || _memory.containsKey(url) || _inflight.containsKey(url)) return;
    unawaited(get(url).then((_) {}, onError: (_) {}));
  }

  /// Dùng cho trình tải về: chương vừa đọc / còn trong đệm 1 ngày thì không
  /// tải lại từ web.
  @override
  Future<ChapterContent> fetchRemote(String url) async => _memory[url] ?? await _fetchCached(url, false);

  Future<ChapterContent> _fetchRaw(String url) => _plugins.sourceForUrl(url).fetchChapter(url);

  static String _cacheKey(String url) => DiskCache.encodeKey(['chapter', url]);

  /// Tải từ web qua bộ nhớ đệm 1 ngày ([refresh]: bỏ qua đệm, lưu bản mới).
  Future<ChapterContent> _fetchCached(String url, bool refresh) async {
    if (!refresh) {
      final saved = await SavedTranslation.original(url);
      if (saved != null) return saved;
    }
    return DiskCache.data.getOrLoad(
      _cacheKey(url),
      refresh: refresh,
      load: () => _fetchRaw(url),
      decode: ChapterContent.fromJson,
      encode: (c) => c.toJson(),
    );
  }

  Future<ChapterContent> _load(String url, bool refresh) async {
    final off = refresh ? null : await _readOffline(url);
    final c = off ?? await _fetchCached(url, refresh);
    if (refresh && await isDownloaded(url)) await saveOffline(c);
    _memory
      ..remove(c.url)
      ..[c.url] = c;
    while (_memory.length > _memoryLimit) {
      _memory.remove(_memory.keys.first);
    }
    return c;
  }
}
