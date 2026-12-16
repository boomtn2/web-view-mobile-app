import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/tts/domain/tts_text.dart';

void main() {
  group('splitForSpeech', () {
    test('đoạn ngắn giữ nguyên', () {
      expect(splitForSpeech('  Xin   chào. '), ['Xin chào.']);
    });

    test('bỏ dòng chỉ có ký hiệu', () {
      expect(splitForSpeech('* * *'), isEmpty);
      expect(splitForSpeech('------'), isEmpty);
    });

    test('đoạn dài cắt theo câu, mỗi mẩu không quá giới hạn', () {
      final text = List.generate(30, (i) => 'Câu thứ $i có vài chữ ở đây.').join(' ');
      final parts = splitForSpeech(text, maxLen: 80);
      expect(parts.length, greaterThan(5));
      expect(parts.every((p) => p.length <= 80), isTrue);
      expect(parts.join(' '), text);
    });

    test('câu không có dấu chấm vẫn bị cắt', () {
      final text = List.filled(60, 'chữ').join(' ');
      final parts = splitForSpeech(text, maxLen: 50);
      expect(parts.every((p) => p.length <= 50), isTrue);
      expect(parts.join(' '), text);
    });

    test('chữ Hán không khoảng trắng', () {
      final text = '他' * 450;
      final parts = splitForSpeech(text, maxLen: 200);
      expect(parts.every((p) => p.length <= 200), isTrue);
      expect(parts.join(), text);
    });

    test('câu tiếng Trung tách ở dấu 。', () {
      final parts = splitForSpeech('${'我' * 150}。${'你' * 150}。', maxLen: 200);
      expect(parts, ['${'我' * 150}。', '${'你' * 150}。']);
    });
  });

  test('chunkChapter đánh số đoạn, tiêu đề là -1, bỏ đoạn trống', () {
    final chunks = chunkChapter('Chương 1', ['Một.', '', 'Hai.']);
    expect(chunks.map((c) => c.paragraph), [-1, 0, 2]);
  });

  test('detectSpeechLanguage', () {
    expect(detectSpeechLanguage(['他走了过去。']), 'zh');
    expect(detectSpeechLanguage(['Hắn đi tới.']), 'vi');
    expect(
      detectSpeechLanguage(['He walked over to the window and looked out at the quiet river below the hill.']),
      'en',
    );
    expect(detectSpeechLanguage(['Ha ha ha']), 'vi');
  });
}
