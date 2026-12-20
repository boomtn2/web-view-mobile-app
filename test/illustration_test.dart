import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/reader/data/illustration.dart';
import 'package:webview/features/translate/data/translator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Excerpt begins at the selected paragraph and stays within five paragraphs and 1800 code points', () {
    expect(illustrationExcerpt([], 0), '');
    expect(illustrationExcerpt(['one', 'two'], -1), 'one\ntwo');
    expect(illustrationExcerpt(['A', 'B', 'C', 'D', 'E', 'F', 'G'], 1), 'B\nC\nD\nE\nF');
    expect(illustrationExcerpt(['🌄' * 1900], 0), '🌄' * 1800);
  });
  test('Only configured HTTPS endpoints can receive a key', () {
    expect(() => const IllustrationConfig().uri, throwsA(isA<TranslateException>()));
    for (final endpoint in ['http://example.com', 'https://user@host/path', 'https://host/?key=abc']) {
      expect(() => IllustrationConfig(endpoint: endpoint, key: 'test').uri, throwsA(isA<TranslateException>()));
    }
    expect(const IllustrationConfig(key: 'test').uri.path, '/v1/images/generations');
  });
  test('Image API result survives reopening offline and invalid replacement', () async {
    final dir = await Directory.systemTemp.createTemp('chapter-art');
    AppStorage.overrideRoot(dir);
    addTearDown(() => dir.delete(recursive: true));
    const png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
    final data = decodeIllustration(
      utf8.encode(
        jsonEncode({
          'data': [
            {'b64_json': png},
          ],
        }),
      ),
    );
    final first = ChapterArt('book/chapter/1');
    await first.store(data);
    expect(await ChapterArt('book/chapter/2').read(), isNull);
    await expectLater(first.store(Uint8List.fromList([1, 2, 3])), throwsA(anything));
    expect(await ChapterArt('book/chapter/1').read(), orderedEquals(base64Decode(png)));
  });
}
