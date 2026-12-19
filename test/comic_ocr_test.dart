import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:webview/features/comic/data/comic_ocr.dart';

void main() {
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
