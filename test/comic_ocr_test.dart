import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:webview/features/comic/data/comic_ocr.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Tiny images retain page dimensions without invoking native OCR', () async {
    for (final (w, h) in [(1, 1), (31, 128), (128, 31)]) {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder);
      final picture = recorder.endRecording();
      final image = await picture.toImage(w, h);
      picture.dispose();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final result = await ComicOcr.instance.recognize('tiny', png!.buffer.asUint8List(), language: 'ja', page: 1);
      expect((result.page.width, result.page.height), (w, h));
      expect(result.page.bubbles, isEmpty);
      expect(result.crops, isEmpty);
    }
  });

  test('iOS OCR uses the bundled Latin recognizer', () {
    expect(ComicOcr.scriptFor('ko', isIOS: true), TextRecognitionScript.latin);
    expect(ComicOcr.scriptFor('zh', isIOS: true), TextRecognitionScript.latin);
    expect(ComicOcr.usesVisionKorean('ko', isIOS: true), isTrue);
    expect(ComicOcr.usesVisionKorean('zh', isIOS: true), isFalse);
  });

  test('Android keeps language-specific OCR models', () {
    expect(ComicOcr.scriptFor('ko', isIOS: false), TextRecognitionScript.korean);
    expect(ComicOcr.scriptFor('zh', isIOS: false), TextRecognitionScript.chinese);
  });
}
