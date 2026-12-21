import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/comic_layout.dart';
import '../domain/comic_text.dart';

/// Kết quả OCR một trang: các khung chữ, và ảnh cắt (data URL PNG) của những
/// khung OCR đọc kém, để Codex đọc lại khi dịch.
class ComicOcrResult {
  const ComicOcrResult(this.page, this.crops);
  final ComicPageText page;
  final Map<String, String> crops;
}

/// Đọc chữ trên trang truyện tranh bằng ML Kit (chạy trên máy, không gửi ảnh đi đâu).
class ComicOcr {
  ComicOcr._();

  static final ComicOcr instance = ComicOcr._();

  static const _iosKoreanChannel = MethodChannel('comic_ocr/korean');
  final _recognizers = <TextRecognitionScript, TextRecognizer>{};
  Future<void> _queue = Future.value();
  Future<String>? _dir;

  /// Returns the OCR model that is available on the current platform.
  ///
  /// The iOS ML Kit plugin currently bundles only its Latin recognizer. Korean
  /// therefore uses the native Vision bridge on iOS 16+, while the ML Kit
  /// script-specific models remain in use on Android.
  static TextRecognitionScript scriptFor(String language, {bool? isIOS}) {
    if (isIOS ?? Platform.isIOS) return TextRecognitionScript.latin;
    return switch (language) {
      'zh' => TextRecognitionScript.chinese,
      'ja' => TextRecognitionScript.japanese,
      'ko' => TextRecognitionScript.korean,
      _ => TextRecognitionScript.latin,
    };
  }

  static bool usesVisionKorean(String language, {bool? isIOS}) => (isIOS ?? Platform.isIOS) && language == 'ko';

  Future<String> _tempDir() => _dir ??= getTemporaryDirectory()
      .then((d) => Directory('${d.path}/comic_ocr').create(recursive: true))
      .then((d) => d.path);

  /// Đọc trang thứ [page] (đánh số từ 1, dùng làm tiền tố id khung).
  /// Chạy lần lượt từng trang: ML Kit và giải mã ảnh lớn đều tốn bộ nhớ.
  Future<ComicOcrResult> recognize(
    String url,
    Uint8List bytes, {
    required String language,
    required int page,
    String? localPath,
    bool Function()? isCancelled,
  }) {
    final done = Completer<ComicOcrResult>();
    _queue = _queue.then((_) async {
      try {
        done.complete(await _recognize(url, bytes, language, page, localPath, isCancelled));
      } catch (e, st) {
        done.completeError(e, st);
      }
    });
    return done.future;
  }

  Future<ComicOcrResult> _recognize(
    String url,
    Uint8List bytes,
    String language,
    int page,
    String? localPath,
    bool Function()? isCancelled,
  ) async {
    void check() {
      if (isCancelled?.call() ?? false) throw StateError('OCR cancelled');
    }

    check();
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    try {
      final w = image.width, h = image.height;
      // ML Kit yêu cầu cả hai chiều từ 32 px. Giữ vị trí trang khi bỏ qua ảnh nhỏ.
      if (w < 32 || h < 32) {
        return ComicOcrResult(ComicPageText(url: url, width: w, height: h, bubbles: const []), const {});
      }
      final script = scriptFor(language);
      final useVisionKorean = usesVisionKorean(language);
      final recognizer = _recognizers[script] ??= TextRecognizer(script: script);

      final tiles = ocrTiles(w, h);
      final lines = <OcrLine>[];
      Future<Uint8List>? prepared;
      for (var i = 0; i < tiles.length; i++) {
        check();
        final t = tiles[i];
        // Ảnh vừa phải: đọc thẳng file gốc. Ảnh dài: cắt đoạn ra PNG.
        final tileBytes = tiles.length == 1 ? bytes : await (prepared ?? encodeRegion(image, t));
        check();
        if (useVisionKorean) {
          try {
            lines.addAll(await _visionKorean(tileBytes, t));
            continue;
          } on PlatformException {
            // iOS 15 has no Korean Vision model; use the safe Latin fallback
            // rather than bringing back the ML Kit native abort.
          } on MissingPluginException {
            // Keep the same fallback if an older iOS build has no bridge yet.
          }
        }
        final original = tiles.length == 1 ? localPath : null;
        final path = original ?? '${await _tempDir()}/tile_$i.png';
        if (original == null) await File(path).writeAsBytes(tileBytes);
        // Prepare only one tile ahead while native OCR processes the current one.
        check();
        final reading = recognizer.processImage(InputImage.fromFilePath(path));
        prepared = !useVisionKorean && i + 1 < tiles.length ? encodeRegion(image, tiles[i + 1]) : null;
        prepared?.ignore();
        final r = await reading;
        for (final block in r.blocks) {
          for (final line in block.lines) {
            lines.add(OcrLine(line.boundingBox, line.text, confidence: line.confidence).shift(t.top));
          }
        }
      }
      check();
      final groups = groupLines(tiles.length > 1 ? mergeTileLines(lines) : lines)
          .where((g) => !isNoiseText(g.text))
          .toList();

      if (groups.isEmpty) {
        return ComicOcrResult(ComicPageText(url: url, width: w, height: h, bubbles: const []), const {});
      }
      final rgba = (await image.toByteData())!;
      orderStrip(groups, rgba, w, h, rtl: language == 'ja');
      final bubbles = <ComicBubble>[];
      final crops = <String, String>{};
      var k = 0;
      for (final g in groups) {
        check();
        final id = '$page.${++k}';
        final tone = _sampleTone(rgba, w, h, g);
        bubbles.add(
          ComicBubble(
            id: id,
            box: Rect.fromLTRB(g.box.left / w, g.box.top / h, g.box.right / w, g.box.bottom / h),
            source: g.text,
            confidence: g.confidence,
            vertical: g.vertical,
            fill: tone.fill,
            ink: tone.ink,
            busy: tone.busy,
          ),
        );
        if (needsImageCheck(g, pageWidth: w.toDouble())) {
          final pad = math.max(g.box.width, g.box.height) * 0.08 + 6;
          final r = g.box.inflate(pad).intersect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
          crops[id] = 'data:image/png;base64,${base64Encode(await encodeRegion(image, r, maxSide: 640))}';
        }
      }
      return ComicOcrResult(ComicPageText(url: url, width: w, height: h, bubbles: bubbles), crops);
    } finally {
      image.dispose();
    }
  }

  static Future<List<OcrLine>> _visionKorean(Uint8List bytes, Rect tile) async {
    final raw = await _iosKoreanChannel.invokeMethod<List<dynamic>>('recognize', bytes);
    return [
      for (final item in raw ?? const <dynamic>[])
        if (item is Map)
          OcrLine(
            Rect.fromLTRB(
              (item['left'] as num).toDouble() * tile.width,
              (item['top'] as num).toDouble() * tile.height,
              (item['right'] as num).toDouble() * tile.width,
              (item['bottom'] as num).toDouble() * tile.height,
            ),
            item['text'] as String,
            confidence: (item['confidence'] as num?)?.toDouble(),
          ).shift(tile.top),
    ];
  }

  /// Cắt vùng [r] của ảnh ra PNG, thu nhỏ nếu cạnh dài hơn [maxSide].
  static Future<Uint8List> encodeRegion(ui.Image src, Rect r, {double maxSide = 4096}) async {
    final scale = math.min(1.0, maxSide / math.max(r.width, r.height));
    final w = math.max(1, (r.width * scale).round()), h = math.max(1, (r.height * scale).round());
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(
      src,
      r,
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final out = await picture.toImage(w, h);
    picture.dispose();
    try {
      return (await out.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    } finally {
      out.dispose();
    }
  }

  /// Màu nền quanh khung chữ: lấy mẫu một vòng ngay ngoài khung (trong bóng
  /// thoại đó là nền trắng / nền màu của bóng). Nền loang lổ (chữ nằm trên
  /// tranh) thì báo [busy] để phủ mờ thay vì tô đặc.
  static ({int fill, int ink, bool busy}) _sampleTone(ByteData rgba, int w, int h, TextGroup g) {
    final pad = math.max(2.0, (g.vertical ? g.box.width : g.box.height) * 0.25);
    final r = g.box.inflate(pad);
    final rs = <int>[], gs = <int>[], bs = <int>[];
    void sample(double x, double y) {
      final xi = x.round(), yi = y.round();
      if (xi < 0 || yi < 0 || xi >= w || yi >= h) return;
      final o = (yi * w + xi) * 4;
      rs.add(rgba.getUint8(o));
      gs.add(rgba.getUint8(o + 1));
      bs.add(rgba.getUint8(o + 2));
    }

    const n = 48;
    for (var i = 0; i <= n; i++) {
      final x = r.left + r.width * i / n, y = r.top + r.height * i / n;
      sample(x, r.top);
      sample(x, r.bottom);
      sample(r.left, y);
      sample(r.right, y);
    }
    if (rs.isEmpty) return (fill: 0xFFFFFFFF, ink: 0xFF000000, busy: false);
    int median(List<int> v) => (v..sort())[v.length ~/ 2];
    final mr = median(rs), mg = median(gs), mb = median(bs);
    double lum(int r, int g, int b) => 0.299 * r + 0.587 * g + 0.114 * b;
    final m = lum(mr, mg, mb);
    var variance = 0.0;
    for (var i = 0; i < rs.length; i++) {
      final d = lum(rs[i], gs[i], bs[i]) - m;
      variance += d * d;
    }
    final busy = math.sqrt(variance / rs.length) > 38;
    return (fill: 0xFF000000 | mr << 16 | mg << 8 | mb, ink: m > 140 ? 0xFF111111 : 0xFFFFFFFF, busy: busy);
  }
}
