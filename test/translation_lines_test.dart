import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/comic/domain/comic_layout.dart';
import 'package:webview/features/translate/data/translation_lines.dart';
import 'package:webview/features/translate/data/translator.dart';

void main() {
  test('Custom prose instructions and both comic prompts share the output format', () {
    final prompt = prosePrompt('Custom', ['a\nb', 'c']);
    expect(prompt, startsWith('Custom\n$translationFormat'));
    expect(prompt, endsWith('1\ta b\n2\tc\n'));
    for (final compact in [true, false]) {
      final comic = buildComicPrompt([], sourceLanguage: 'zh', compact: compact);
      expect(comic, contains(translationFormat));
      expect(comic, isNot(contains('id|')));
    }
  });

  const first = '{"id":"1","t":"Một"}';
  const second = '{"id":"2","t":"Hai"}';
  test('Only completed paragraphs stream and final results follow source order', () {
    expect(readProse('$first\n{"id":"2"', 2, partial: true), ['Một']);
    expect(readProse('$second\n$first', 2), ['Một', 'Hai']);
    expect(readProse('```jsonl\n$first\n$second\n```', 2), ['Một', 'Hai']);
  });
  test('Reject missing, duplicate, unknown and empty prose rows', () {
    for (final text in [first, '$first\n$first', second, '{"id":"1","t":""}']) {
      expect(() => readProse(text, text == first ? 2 : 1), throwsA(isA<TranslateException>()));
    }
  });
}
