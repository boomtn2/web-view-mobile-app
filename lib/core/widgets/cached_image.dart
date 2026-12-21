import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../l10n/l10n.dart';
import '../storage/comic_files.dart';
import '../storage/disk_cache.dart';

/// Ảnh mạng lưu về máy ([DiskCache.images], 30 ngày): mỗi ảnh chỉ tải từ
/// server một lần; lần sau (kể cả khi mở lại app) đọc từ file.
///
/// Dùng như `NetworkImage`: `Image(image: CachedNetworkImage(url))`.
@immutable
class CachedNetworkImage extends ImageProvider<CachedNetworkImage> {
  const CachedNetworkImage(this.url, {this.headers});

  final String url;

  /// Header gửi khi tải (vd. Referer: nhiều trang chặn ảnh nếu thiếu).
  final Map<String, String>? headers;

  @override
  Future<CachedNetworkImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(CachedNetworkImage key, ImageDecoderCallback decode) => MultiFrameImageStreamCompleter(
    codec: _decode(key, decode),
    scale: 1,
    debugLabel: key.url,
    informationCollector: () => [DiagnosticsProperty('URL', key.url)],
  );

  static Future<ui.Codec> _decode(CachedNetworkImage key, ImageDecoderCallback decode) async {
    final bytes = await ImageFileCache.instance.bytes(key.url, key.headers);
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) => other is CachedNetworkImage && other.url == url;

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'CachedNetworkImage("$url")';
}

/// Tải và lưu file ảnh. Gộp yêu cầu trùng, giới hạn số lượt tải cùng lúc để
/// không dồn server, và nhớ ảnh lỗi một lúc để không thử lại liên tục.
class ImageFileCache {
  ImageFileCache._();

  static final ImageFileCache instance = ImageFileCache._();

  static const int _maxConcurrent = 4;
  static const Duration _timeout = Duration(seconds: 15);
  static const Duration _failureTtl = Duration(minutes: 10);

  final DiskCache _cache = DiskCache.images;
  final Map<String, Future<Uint8List>> _inflight = {};
  final Map<String, DateTime> _failedAt = {};
  final Queue<Completer<void>> _waiting = Queue();
  int _running = 0;

  late final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..userAgent =
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  void clearFailure(String url) => _failedAt.remove(url);

  Future<Uint8List> bytes(String url, Map<String, String>? headers) =>
      _inflight[url] ??= _load(url, headers).whenComplete(() {
        _inflight.remove(url);
      });

  Future<Uint8List> _load(String url, Map<String, String>? headers) async {
    final chapter = headers?['Referer'];
    if (chapter != null) {
      final local = await ComicFiles.findLocal(chapter, url);
      if (local != null) return local.readAsBytes();
    }
    final fresh = await _cache.freshFile(url);
    if (fresh != null) return fresh.readAsBytes();

    final file = await _cache.fileFor(url);
    final failed = _failedAt[url];
    if (failed != null && DateTime.now().difference(failed) < _failureTtl) {
      // Vừa lỗi: dùng bản cũ nếu có, không gọi lại server.
      if (await file.exists()) return file.readAsBytes();
      throw StateError('${tr.imageRecentFailure}: $url');
    }

    try {
      final data = await _limited(() => _download(url, headers));
      _failedAt.remove(url);
      await _write(file, data);
      return data;
    } catch (e) {
      _failedAt[url] = DateTime.now();
      // Hết hạn nhưng vẫn còn file: dùng tạm còn hơn không có ảnh.
      if (await file.exists()) return file.readAsBytes();
      rethrow;
    }
  }

  Future<Uint8List> _download(String url, Map<String, String>? headers) async {
    final req = await _client.getUrl(Uri.parse(url)).timeout(_timeout);
    headers?.forEach(req.headers.set);
    final res = await req.close().timeout(_timeout);
    if (res.statusCode != HttpStatus.ok) {
      await res.drain<void>();
      throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
    }
    final type = res.headers.contentType?.primaryType;
    if (type != null && type != 'image' && type != 'application') {
      await res.drain<void>();
      throw HttpException('${tr.imageInvalidType} ($type)', uri: Uri.parse(url));
    }
    final data = await consolidateHttpClientResponseBytes(res).timeout(_timeout);
    if (data.isEmpty) throw HttpException(tr.comicEmptyImage, uri: Uri.parse(url));
    return data;
  }

  Future<void> _write(File file, Uint8List data) async {
    try {
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(data, flush: true);
      await tmp.rename(file.path);
      unawaited(_cache.pruneIfDue());
    } on FileSystemException {
      // Không lưu được thì lần sau tải lại, không sao.
    }
  }

  Future<T> _limited<T>(Future<T> Function() task) async {
    if (_running >= _maxConcurrent) {
      final slot = Completer<void>();
      _waiting.add(slot);
      await slot.future;
    }
    _running++;
    try {
      return await task();
    } finally {
      _running--;
      if (_waiting.isNotEmpty) _waiting.removeFirst().complete();
    }
  }
}
