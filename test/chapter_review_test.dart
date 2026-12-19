import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/reader/domain/chapter_review.dart';

void main() {
  test('Highlights cover consecutive sections without repeating text', () {
    final source = List.generate(24, (i) => 'Chuyến đi qua ngôi làng thứ $i.');
    final result = reviewHighlights([...source, ...source]);
    expect(result.length, 6);
    for (final (i, s) in result.indexed) {
      expect(source.indexOf(s) ~/ 4, i);
    }
    expect(reviewHighlights([]), isEmpty);
  });
  test('Long chapters are combined, cached and invalidated on edits', () async {
    final dir = await Directory.systemTemp.createTemp('chapter_review');
    AppStorage.overrideRoot(dir);
    addTearDown(() => dir.delete(recursive: true));
    final source = ['Một ' * 2000, 'Hai ' * 2000];
    final model = ChapterReview('chapter', source);
    final prompts = <String>[];
    final result = await model.generate((prompt) async {
      prompts.add(prompt);
      return 'Tóm tắt lượt ${prompts.length}.';
    }, () => false);
    expect(prompts.length, 3);
    expect(prompts.last, contains('Tóm tắt lượt 1.'));
    expect(prompts.last, contains('Tóm tắt lượt 2.'));
    expect(await ChapterReview('chapter', source).cached(), result);
    expect(await ChapterReview('chapter', ['Khác']).cached(), isNull);
    await expectLater(model.generate((_) async => 'Không lưu', () => true), throwsA(anything));
    expect(await model.cached(), result);
  });
}
