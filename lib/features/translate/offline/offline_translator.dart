import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/storage/app_storage.dart';
import '../data/translator.dart';
import 'marian_translator.dart';
import 'ort_api.dart';

/// Dịch offline zh→vi bằng HachimiMT (MarianMT ~57M tham số, ONNX int8) — bản thử, chỉ Android.
///
/// Model đóng gói trong assets ([assetDir], ~82MB, chỉ bản debug), lần đầu chép ra thư mục app.
/// Dịch trong một isolate riêng, dùng ONNX Runtime có sẵn của sherpa-onnx.
/// Model: https://huggingface.co/ngocdang83/HachimiMT-60-zh-vi (CC-BY-4.0).
class OfflineTranslator implements ChapterTranslator {
  OfflineTranslator._();

  static final OfflineTranslator instance = OfflineTranslator._();

  /// Chỉ có trên bản debug Android (model chưa đưa vào bản phát hành).
  static bool get available => kDebugMode && Platform.isAndroid;

  static const assetDir = 'assets/translate/hachimi-zh-vi-int8';
  static const _files = ['encoder_model.onnx', 'decoder_model_merged.onnx', 'source.spm', 'vocab.json'];

  /// Tăng khi đổi model để chép lại.
  static const _bundleVersion = 1;

  /// Câu dài hơn chừng này ký tự thì tách theo dấu câu trước khi dịch.
  static const _maxChars = 160;

  final Map<String, List<String>> _cache = {};
  final Map<String, Future<List<String>>> _inflight = {};
  Future<_Worker>? _worker;

  @override
  List<String>? cached(String chapterUrl) => _cache[chapterUrl];

  @override
  void forget(String chapterUrl) => _cache.remove(chapterUrl);

  @override
  Future<List<String>> translateChapter(
    String chapterUrl,
    List<String> paragraphs, {
    String language = 'vi',
    void Function(TranslationProgress)? onProgress,
    bool Function()? isCancelled,
  }) {
    final done = _cache[chapterUrl];
    if (done != null) return Future.value(done);
    return _inflight[chapterUrl] ??= _translate(paragraphs, language, onProgress, isCancelled)
        .then((result) => _cache[chapterUrl] = result)
        .whenComplete(() {
          _inflight.remove(chapterUrl);
        });
  }

  Future<List<String>> _translate(
    List<String> paragraphs,
    String language,
    void Function(TranslationProgress)? onProgress,
    bool Function()? isCancelled,
  ) async {
    if (!available) throw const TranslateException('Dịch offline chỉ có trên bản debug Android');
    if (language != 'zh') {
      throw const TranslateException('Dịch offline chỉ dịch được truyện tiếng Trung (nguồn zh)');
    }
    final worker = await _start();
    final out = <String>[];
    void report() => onProgress?.call(
      TranslationProgress(part: out.length + 1, totalParts: paragraphs.length, paragraphs: List.unmodifiable(out)),
    );
    for (final p in paragraphs) {
      if (isCancelled?.call() ?? false) throw const TranslateException('Đã huỷ');
      report();
      final pieces = <String>[];
      for (final s in splitSentences(p, _maxChars)) {
        pieces.add(await worker.translate(s));
      }
      out.add(pieces.join(' '));
    }
    return out;
  }

  Future<_Worker> _start() => _worker ??= () async {
    try {
      final dir = await _install();
      final libDir = await const MethodChannel('webview/native').invokeMethod<String>('nativeLibraryDir');
      return await _Worker.start(dir, '$libDir/libonnxruntime.so');
    } catch (e) {
      _worker = null;
      if (e is TranslateException) rethrow;
      throw TranslateException('Không nạp được model dịch offline: $e');
    }
  }();

  /// Chép model từ assets ra thư mục app (một lần).
  static Future<String> _install() async {
    final dir = await AppStorage.dir('offline_mt');
    final marker = File(AppStorage.join(dir.path, '.bundle'));
    if (await marker.exists() && (await marker.readAsString()).trim() == '$_bundleVersion') return dir.path;
    for (final name in _files) {
      final data = await rootBundle.load('$assetDir/$name');
      await File(AppStorage.join(dir.path, name))
          .writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
    }
    await marker.writeAsString('$_bundleVersion');
    return dir.path;
  }
}

/// Tách đoạn dài thành các câu ngắn hơn [maxChars] (theo 。！？ và dấu ngoặc đóng đi kèm; không tách ở ；…
/// vì câu sau chúng vẫn nối tiếp, dịch riêng sẽ bị viết hoa đầu câu).
@visibleForTesting
List<String> splitSentences(String text, int maxChars) {
  final t = text.trim();
  if (t.isEmpty) return const [];
  if (t.length <= maxChars) return [t];
  final sentences = RegExp(r'[^。！？!?]*(?:[。！？!?]+|$)[」』”’"）)]*')
      .allMatches(t)
      .map((m) => m[0]!.trim())
      .where((s) => s.isNotEmpty);
  // Gom các câu ngắn liền nhau lại cho tới gần [maxChars].
  final out = <String>[];
  var cur = '';
  for (final s in sentences) {
    if (cur.isNotEmpty && cur.length + s.length > maxChars) {
      out.add(cur);
      cur = '';
    }
    cur += s;
    // Một câu tự nó quá dài: cắt cứng theo dấu phẩy / độ dài.
    while (cur.length > maxChars * 2) {
      var cut = cur.lastIndexOf(RegExp(r'[；;，,、]'), maxChars);
      if (cut <= 0) cut = maxChars - 1;
      out.add(cur.substring(0, cut + 1));
      cur = cur.substring(cut + 1);
    }
  }
  if (cur.isNotEmpty) out.add(cur);
  return out;
}

/// Isolate giữ model đã nạp; mỗi lần dịch một câu.
class _Worker {
  _Worker._(this._send);

  final SendPort _send;
  final _pending = <int, Completer<String>>{};
  var _nextId = 0;

  static Future<_Worker> start(String modelDir, String ortPath) async {
    final inbox = ReceivePort();
    final ready = Completer<SendPort>();
    late _Worker w;
    inbox.listen((msg) {
      if (msg is SendPort) return ready.complete(msg);
      final m = msg as Map;
      if (m['fatal'] != null) {
        if (!ready.isCompleted) ready.completeError(TranslateException('${m['fatal']}'));
        return;
      }
      final c = w._pending.remove(m['id']);
      if (c == null) return;
      final err = m['error'];
      err == null ? c.complete(m['text'] as String) : c.completeError(TranslateException('$err'));
    });
    await Isolate.spawn(_main, [inbox.sendPort, modelDir, ortPath], debugName: 'offline-mt');
    final send = await ready.future;
    return w = _Worker._(send);
  }

  Future<String> translate(String text) {
    final id = _nextId++;
    final c = _pending[id] = Completer<String>();
    _send.send({'id': id, 'text': text});
    return c.future;
  }

  static void _main(List<Object> args) {
    final reply = args[0] as SendPort;
    final MarianTranslator mt;
    try {
      mt = MarianTranslator.load(OrtApi.open(args[2] as String), args[1] as String);
    } catch (e) {
      reply.send({'fatal': '$e'});
      return;
    }
    final port = ReceivePort();
    reply.send(port.sendPort);
    port.listen((msg) {
      final m = msg as Map;
      try {
        reply.send({'id': m['id'], 'text': mt.translate(m['text'] as String)});
      } catch (e) {
        reply.send({'id': m['id'], 'error': '$e'});
      }
    });
  }
}
