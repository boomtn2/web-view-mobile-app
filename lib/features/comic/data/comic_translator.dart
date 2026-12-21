import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/storage/comic_files.dart';
import '../../../core/storage/disk_cache.dart';
import '../../../core/widgets/cached_image.dart';
import '../../translate/data/api_translator.dart';
import '../../translate/data/codex_host_translator.dart';
import '../../translate/data/mirai_translator.dart';
import '../domain/comic_layout.dart';
import '../domain/comic_text.dart';
import 'comic_ocr.dart';

/// Dịch truyện tranh: OCR trên máy ([ComicOcr]) + dịch qua Codex Host.
///
/// Lưu đệm ([DiskCache.comic], 30 ngày) theo từng ảnh: chữ đọc được và bản
/// dịch, nên mở lại chương là có ngay. Mỗi truyện có một bảng tên riêng (tên
/// người, chiêu thức…) gửi kèm mọi lượt dịch để tên dịch thống nhất qua các chương.
class ComicTranslator {
  ComicTranslator({
    ApiTranslator? host,
    ComicOcr? ocr,
    Future<Uint8List> Function(String url, Map<String, String>? headers)? download,
    DiskCache? cache,
  }) : _host = host ?? CodexHostTranslator.instance,
       _ocr = ocr ?? ComicOcr.instance,
       _download = download ?? _loadForOcr,
       _cache = cache ?? DiskCache.comic;

  static final ComicTranslator instance = ComicTranslator();

  static Future<Uint8List> _loadForOcr(String url, Map<String, String>? headers) async {
    // OCR ưu tiên ảnh đang đọc, kể cả khi cache đã quá hạn làm mới.
    try {
      final file = await DiskCache.images.fileFor(url);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) return bytes;
      }
    } on FileSystemException {
      // Hệ thống có thể dọn cache trong lúc đọc.
    }
    final cache = ImageFileCache.instance;
    cache.clearFailure(url);
    return cache.bytes(url, headers);
  }

  /// Đổi khi cách OCR / gộp khung đổi: bỏ kết quả cũ.
  static const _version = 1;

  final ApiTranslator _host;
  final ComicOcr _ocr;
  final Future<Uint8List> Function(String url, Map<String, String>? headers) _download;
  final DiskCache _cache;

  String _pageKey(String url, String language) => 'page:v$_version:$language:$url';

  /// Trang đã đọc / đã dịch trước đó, hoặc null.
  Future<ComicPageText?> cachedPage(String url, String language) async {
    final j = await _cache.readJson(_pageKey(url, language));
    if (j is! Map) return null;
    try {
      final page = ComicPageText.fromJson(Map<String, dynamic>.from(j));
      // Chỉ cần quét lại các dải ngang cũ có nhiều khung thoại.
      if (page.aspectRatio >= stripAspectRatio && page.bubbles.length > 1 && j['stripOrder'] != true) return null;
      return page;
    } catch (_) {
      return null;
    }
  }

  Future<void> savePage(ComicPageText page, String language) =>
      _cache.writeJson(_pageKey(page.url, language), {...page.toJson(), 'stripOrder': true});

  Future<void> keepImage(String chapter, String url) => ComicFiles(chapter).save(url, () async {
    final offline = await ComicFiles(chapter, download: true).image(url);
    if (await offline.exists()) return offline.readAsBytes();
    return _download(url, {'Referer': chapter});
  });

  /// Tải ảnh (dùng chung bộ đệm với trình đọc) rồi OCR.
  Future<ComicOcrResult> recognize(
    String url, {
    required String language,
    required int page,
    Map<String, String>? headers,
    bool Function()? isCancelled,
  }) async {
    final chapter = headers?['Referer'];
    if (chapter != null) {
      final local = await ComicFiles.findLocal(chapter, url);
      if (local != null) {
        return _ocr.recognize(
          url,
          await local.readAsBytes(),
          language: language,
          page: page,
          localPath: local.path,
          isCancelled: isCancelled,
        );
      }
    }
    final bytes = await _download(url, headers);
    return _ocr.recognize(url, bytes, language: language, page: page, isCancelled: isCancelled);
  }

  // --- Bảng tên riêng ----------------------------------------------------------

  String _glossaryKey(String book) => 'glossary:$book';

  Future<Map<String, String>> glossary(String book) async {
    final j = await _cache.readJson(_glossaryKey(book));
    return j is Map ? j.map((k, v) => MapEntry('$k', '$v')) : <String, String>{};
  }

  Future<void> saveGlossary(String book, Map<String, String> terms) => _cache.writeJson(_glossaryKey(book), terms);

  // --- Dịch một lượt -----------------------------------------------------------

  /// Dịch [bubbles] (một lượt). [crops]: ảnh cắt các khung OCR đọc kém.
  /// [onPartial] nhận các bản dịch đã xong trong lúc Codex còn đang viết.
  Future<ComicReply> translateBatch(
    List<ComicBubble> bubbles, {
    required String sourceLanguage,
    ApiTranslator? api,
    Map<String, String> crops = const {},
    Map<String, String> glossary = const {},
    void Function(Map<String, String> translations)? onPartial,
    bool Function()? isCancelled,
  }) async {
    final imageOf = <String, int>{};
    final images = <String>[];
    for (final b in bubbles) {
      final c = crops[b.id];
      if (c == null) continue;
      images.add(c);
      imageOf[b.id] = images.length;
    }
    final provider = api ?? _host;
    final prompt = buildComicPrompt(
      bubbles,
      compact: provider is MiraiTranslator,
      sourceLanguage: sourceLanguage,
      imageOf: imageOf,
      glossary: glossary,
    );
    var seen = 0;
    final text = await provider.request({'text': prompt, 'mode': 'comic', if (images.isNotEmpty) 'images': images}, (
      partial,
    ) {
      // Dòng cuối có thể đang viết dở: chỉ lấy các dòng đã xuống dòng.
      final end = partial.lastIndexOf('\n');
      if (end <= seen) return;
      final reply = parseComicReply(partial.substring(seen, end));
      seen = end + 1;
      if (reply.translations.isNotEmpty) onPartial?.call(reply.translations);
    }, isCancelled);
    final reply = parseComicReply(text);
    return reply;
  }
}
