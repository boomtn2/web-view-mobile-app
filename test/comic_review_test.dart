import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/comic/domain/comic_review.dart';
import 'package:webview/features/comic/domain/comic_text.dart';
import 'package:webview/features/source/domain/book.dart';

void main() {
  const chapter = ChapterContent(url: 'c', bookTitle: 'test', title: 'C', paragraphs: [], images: ['a', 'b']);
  ComicPageText page(String url) => ComicPageText(
    url: url,
    width: 800,
    height: 7000,
    bubbles: const [
      ComicBubble(id: '1', box: Rect.fromLTWH(.1, .05, .22, .02), source: 'A', translation: 'Chào bạn.'),
      ComicBubble(id: '2', box: Rect.zero, source: '', translation: ''),
      ComicBubble(id: '3', box: Rect.fromLTWH(.7, .91, .2, .02), source: 'B', translation: 'Tạm biệt.'),
    ],
  );
  final pages = {'a': page('a'), 'b': page('b')};
  test('Dialogue follows page and bubble order and stays in frame on tall strips', () {
    final model = ComicReview(chapter, pages, 'zh');
    expect(model.dialogue.map((c) => c.pageIndex), [0, 0, 1, 1]);
    expect(model.dialogue.map((c) => c.bubble.id), ['1', '3', '1', '3']);
    for (final cue in model.dialogue) {
      const screen = Size(390, 500);
      final rect = cue.frame(screen);
      final center = cue.bubble.box.center;
      expect(
        (Offset.zero & screen).contains(rect.topLeft + Offset(center.dx * rect.width, center.dy * rect.height)),
        isTrue,
      );
    }
    expect(ComicReview(chapter, {'a': page('a')}, 'zh').complete, isFalse);
  });
  test('Review anchors narration to the selected dialogue and rejects invalid references', () async {
    final dir = await Directory.systemTemp.createTemp('sync-test');
    AppStorage.overrideRoot(dir);
    addTearDown(() => dir.delete(recursive: true));
    final model = ComicReview(chapter, pages, 'zh');
    final story = await model.generate(
      (_) async => '[{"id":2,"text":"Họ chia tay."},{"id":3,"text":"Họ gặp lại."}]',
      () => false,
    );
    expect(story.map((c) => c.pageIndex), [0, 1]);
    expect(story.first.bubble.id, '3');
    await expectLater(model.generate((_) async => '[{"id":12,"text":"Sai."}]', () => false), throwsFormatException);
    final restored = await ComicReview(chapter, pages, 'zh').cached();
    expect(restored!.last.text, 'Họ gặp lại.');
    await ComicReview.remove(chapter.url);
    expect(await model.cached(), isNull);
  });
}
