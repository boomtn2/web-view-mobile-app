import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/comic/data/comic_preview.dart';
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
  test('Visual recap uses page numbers including silent scenes and keeps valid cache on failure', () async {
    final dir = await Directory.systemTemp.createTemp('visual-review');
    AppStorage.overrideRoot(dir);
    addTearDown(() => dir.delete(recursive: true));
    final model = ComicReview(chapter, {'a': page('a'), 'b': page('b').withBubbles([])}, 'zh');
    Future<String> preview(String url) async => 'preview-$url';
    final story = await model.generate(
      (prompt, images) async {
        expect(images, ['preview-a', 'preview-b']);
        expect(prompt, contains('Chào bạn.'));
        return '[{"id":1,"kind":"person","join":false,"text":"Họ chia tay."},{"id":2,"kind":"person","join":false,"text":"Chiều xuống."}]';
      },
      () => false,
      preview: preview,
    );
    expect(story.map((c) => c.pageIndex), [0, 1]);
    await expectLater(
      model.generate((_, _) async => '[{"id":3,"text":"Sai."}]', () => false, preview: preview),
      throwsFormatException,
    );
    expect((await ComicReview(chapter, {}, 'zh').cached())!.last.text, 'Chiều xuống.');
    await ComicReview.remove(chapter.url);
    expect(await model.cached(), isNull);
  });

  test('Visual batches use absolute page indexes without OCR', () async {
    final dir = await Directory.systemTemp.createTemp('visual-batches');
    AppStorage.overrideRoot(dir);
    addTearDown(() => dir.delete(recursive: true));
    final model = ComicReview(
      ChapterContent(url: 'x', title: '', bookTitle: '', paragraphs: [], images: List.generate(7, (i) => '$i')),
      {},
      'zh',
    );
    final result = await model.generate(
      (prompt, images) async {
        if (images.length == 6) {
          return jsonEncode([
            for (int i = 1; i <= 6; i++)
              {
                'id': i,
                'kind': i == 1
                    ? 'text'
                    : i == 6
                    ? 'person'
                    : 'art',
                'join': i == 2,
                'text': i == 6 ? 'Mưa rơi.' : 'skip',
              },
          ]);
        }
        expect(prompt, contains('Mưa rơi.'));
        expect(images, ['5', '6']);
        return '[{"id":7,"kind":"art","join":true,"text":""}]';
      },
      () => false,
      preview: (url) async => url,
    );
    expect(result.single.pageIndex, 5);
    expect(result.single.lastPage, 6);
    expect(result.single.text, 'Mưa rơi.');
  });

  test('Text-only pages never appear, even if marked as a continuation', () async {
    final dir = await Directory.systemTemp.createTemp('review-scenes');
    AppStorage.overrideRoot(dir);
    addTearDown(() => dir.delete(recursive: true));
    final ch = ChapterContent(
      url: 'joined',
      title: '',
      bookTitle: '',
      paragraphs: [],
      images: List.generate(6, (i) => '$i'),
    );
    final model = ComicReview(ch, {}, 'zh');
    final kinds = ['art', 'person', 'text', 'person', 'art', 'person'];
    final result = await model.generate(
      (_, _) async => jsonEncode([
        for (final (i, k) in kinds.indexed) {'id': i + 1, 'kind': k, 'join': i != 5, 'text': i == 5 ? '' : 'Cảnh $i.'},
      ]),
      () => false,
      preview: (s) async => s,
    );
    expect(result.map((s) => (s.pageIndex, s.lastPage)), [(0, 1), (3, 4)]);
    expect(result.first.text, 'Cảnh 1.');
    final cache = await ComicReview(ch, {}, 'zh').cached();
    expect(cache!.last.lastPage, 4);
    await expectLater(
      model.generate(
        (_, _) async => jsonEncode([
          for (int i = 1; i <= 6; i++) {'id': i, 'kind': 'text', 'join': false, 'text': 'Bỏ qua'},
        ]),
        () => false,
        preview: (s) async => s,
      ),
      throwsA(isA<Exception>()),
    );
    expect((await model.cached())!.length, 2);
  });
  test('Visual preview preserves the complete tall page aspect ratio', () async {
    final recorder = PictureRecorder();
    Canvas(recorder).drawColor(const Color(0xffee2222), BlendMode.src);
    final picture = recorder.endRecording();
    final original = await picture.toImage(512, 2048);
    picture.dispose();
    final bytes = await original.toByteData(format: ImageByteFormat.png);
    original.dispose();
    final data = await encodeComicPreview(bytes!.buffer.asUint8List());
    final codec = await instantiateImageCodec(base64Decode(data.split(',').last));
    final image = (await codec.getNextFrame()).image;
    expect([image.width, image.height], [256, 1024]);
    image.dispose();
    codec.dispose();
  });
}
