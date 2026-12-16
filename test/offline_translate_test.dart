import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/translate/offline/marian_translator.dart';
import 'package:webview/features/translate/offline/offline_translator.dart';
import 'package:webview/features/translate/offline/ort_api.dart';

/// So khớp máy dịch offline với bản Python (transformers + optimum, test/fixtures/hachimi_mt.json).
///
/// Model không nằm trong repo: đặt `HACHIMI_MODEL_DIR` (thư mục ONNX int8) và `ORT_DYLIB`
/// (onnxruntime.dll / libonnxruntime.so) để chạy, thiếu thì bỏ qua.
void main() {
  final dir = Platform.environment['HACHIMI_MODEL_DIR'];
  final dylib = Platform.environment['ORT_DYLIB'];
  final skip = dir == null || dylib == null ? 'cần HACHIMI_MODEL_DIR và ORT_DYLIB' : null;
  final fixture = jsonDecode(File('test/fixtures/hachimi_mt.json').readAsStringSync()) as Map<String, dynamic>;

  late MarianTranslator mt;
  setUpAll(() {
    if (skip != null) return;
    mt = MarianTranslator.load(OrtApi.open(dylib!), dir!, threads: 2);
  });

  test('tách đoạn dài theo câu, giữ ngoặc đóng đi kèm', () {
    expect(splitSentences('  短句。  ', 160), ['短句。']);
    final long = '他说：“走吧！”${'甲' * 10}。${'乙' * 10}？${'丙' * 10}';
    expect(splitSentences(long, 12), ['他说：“走吧！”', '${'甲' * 10}。', '${'乙' * 10}？', '丙' * 10]);
    expect(splitSentences(long, 30).join(), long);
    // Không tách ở ；… (câu sau vẫn nối tiếp).
    final semi = '${'甲' * 8}；${'乙' * 8}……${'丙' * 8}。';
    expect(splitSentences('$semi$semi', 30), [semi, semi]);
    final comma = List.filled(8, '一二三四五，').join();
    expect(splitSentences(comma, 10).every((s) => s.length <= 20), isTrue);
    expect(splitSentences(comma, 10).join(), comma);
  });

  test('tách từ khớp MarianTokenizer', () {
    for (final c in (fixture['tokenize'] as List).cast<Map<String, dynamic>>()) {
      expect(mt.encode(c['text'] as String), (c['ids'] as List).cast<int>(), reason: c['text'] as String);
    }
  }, skip: skip);

  test('beam search khớp generate() từng token', () {
    for (final c in (fixture['translate'] as List).cast<Map<String, dynamic>>()) {
      final sw = Stopwatch()..start();
      final ids = mt.generate(mt.encode(c['text'] as String));
      // ignore: avoid_print
      print('${sw.elapsedMilliseconds} ms: ${mt.decode(ids)}');
      expect(ids, (c['output_ids'] as List).cast<int>(), reason: c['text'] as String);
      expect(mt.decode(ids), c['output']);
    }
  }, skip: skip);
}
