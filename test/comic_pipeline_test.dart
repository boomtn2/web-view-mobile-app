import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/comic/data/comic_ocr.dart';
import 'package:webview/features/comic/data/comic_translator.dart';
import 'package:webview/features/comic/domain/comic_layout.dart';
import 'package:webview/features/comic/domain/comic_text.dart';
import 'package:webview/features/comic/presentation/comic_translate_cubit.dart';
import 'package:webview/features/source/domain/book.dart';
import 'package:webview/features/translate/data/api_translator.dart';
import 'package:webview/features/translate/data/mirai_translator.dart';

class _Api extends MiraiTranslator {
  _Api() : super('fake', 'gpt-5.6-sol');
  final requests = <List<String>>[];
  final pending = <Completer<void>>[];
  int running = 0, peak = 0;
  @override
  Future<String> request(
    Map<String, Object?> body,
    void Function(String) onPartial, [
    bool Function()? isCancelled,
  ]) async {
    final lines = (body['text'] as String).split('---\n').last.trim().split('\n');
    final ids = lines.map((line) => line.split('\t').first).toList();
    requests.add(ids);
    final gate = Completer<void>();
    pending.add(gate);
    running++;
    if (running > peak) peak = running;
    onPartial('{"id":"${ids.first}","t":"Hi"}\n');
    await gate.future;
    running--;
    return ids.map((id) => '{"id":"$id","t":"Việt $id"}').join('\n');
  }
}

class _Pages extends ComicTranslator {
  _Pages(this.count);
  final int count;
  final downloads = <String>[];
  final hold = Completer<void>();
  @override
  Future<void> keepImage(String chapter, String url) async {
    downloads.add(url);
    if (url == '2') await hold.future;
  }

  @override
  Future<Map<String, String>> glossary(String book) async => {};
  @override
  Future<void> savePage(ComicPageText page, String language) async {}
  @override
  Future<ComicPageText?> cachedPage(String url, String language) async => ComicPageText(
    url: url,
    width: 600,
    height: 800,
    bubbles: [for (var i = 0; i < count; i++) ComicBubble(id: '$url.$i', box: Rect.zero, source: 'Chào bạn.')],
  );
}

class _CountingOcr extends _Pages {
  _CountingOcr() : super(1);
  int scans = 0;
  final prompts = <String>[];
  @override
  Future<ComicPageText?> cachedPage(String url, String language) async => null;
  @override
  Future<ComicOcrResult> recognize(
    String url, {
    required String language,
    required int page,
    Map<String, String>? headers,
    bool Function()? isCancelled,
  }) async {
    scans++;
    return ComicOcrResult(
      ComicPageText(
        url: url,
        width: 100,
        height: 200,
        bubbles: [
          if (url != 'blank')
            ComicBubble(id: '$page.1', box: const Rect.fromLTWH(.2, .3, .1, .2), source: 'ocr-$scans'),
        ],
      ),
      {},
    );
  }

  @override
  Future<ComicReply> translateBatch(
    List<ComicBubble> bubbles, {
    required String sourceLanguage,
    ApiTranslator? api,
    Map<String, String> crops = const {},
    Map<String, String> glossary = const {},
    void Function(Map<String, String>)? onPartial,
    bool Function()? isCancelled,
  }) async {
    prompts.add(bubbles.map((b) => b.source).join(','));
    return ComicReply({for (final b in bubbles) b.id: 'version ${prompts.length}'}, {});
  }
}

Future<void> until(bool Function() ready) async {
  for (var i = 0; !ready() && i < 300; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(ready(), isTrue);
}

void main() {
  test('Cancelled OCR skips queued images before decoding', () async {
    await expectLater(
      ComicOcr.instance.recognize('stale', Uint8List(0), language: 'zh', page: 1, isCancelled: () => true),
      throwsStateError,
    );
  });
  const chapter = ChapterContent(
    url: 'test',
    bookTitle: 'Book',
    title: 'Chapter',
    paragraphs: [],
    images: ['1', '2', '3', '4'],
  );
  setUp(() async {
    final tmp = await Directory.systemTemp.createTemp('pipeline');
    AppStorage.overrideRoot(tmp);
    addTearDown(() => tmp.delete(recursive: true));
  });
  test('Retranslate reuses OCR across restarts, including blank pages; explicit rescan replaces it', () async {
    const ch = ChapterContent(url: 'ocr', bookTitle: 'Book', title: 'Ch', paragraphs: [], images: ['one', 'blank']);
    final service = _CountingOcr();
    final first = ComicTranslateCubit(service);
    await first.translate(ch, 'zh');
    expect(first.state.error, isNull);
    expect(service.scans, 2);
    await first.close();

    final next = ComicTranslateCubit(service);
    addTearDown(next.close);
    await next.translate(ch, 'zh', force: true);
    expect(next.state.error, isNull);
    expect(service.scans, 2);
    expect(service.downloads, ['one', 'blank']);
    expect(service.prompts, ['ocr-1', 'ocr-1']);
    expect(next.state.pages['one']!.bubbles.single.translation, 'version 2');
    expect(next.state.pages['blank']!.bubbles, isEmpty);
    await next.translate(ch, 'zh', rescan: true);
    expect(service.scans, 4);
    expect(service.prompts.last, 'ocr-3');
    await next.translate(ch, 'zh', force: true);
    expect(service.scans, 4);
    expect(service.prompts.last, 'ocr-3');
    expect(next.state.pages['one']!.bubbles.single.box, const Rect.fromLTWH(.2, .3, .1, .2));
    final reopened = ComicTranslateCubit(service);
    addTearDown(reopened.close);
    await reopened.translate(ch, 'zh');
    expect(service.scans, 4);
    expect(service.prompts.length, 4);
    expect(reopened.state.pages['one']!.bubbles.single.translation, 'version 4');
  });
  test('Mirai prefetches three images, sends before scan ends and handles out-of-order replies', () async {
    final pages = _Pages(12);
    final api = _Api();
    final c = ComicTranslateCubit(pages, api: () => api);
    addTearDown(c.close);
    final done = c.translate(chapter, 'zh');
    await until(() => api.requests.isNotEmpty);
    expect(pages.downloads.take(3), ['1', '2', '3']);
    expect(api.requests.first.length, 12);
    expect(c.state.translatedCount, 1);
    pages.hold.complete();
    await until(() => api.requests.length == 2);
    api.pending[1].complete();
    await until(() => c.state.translatedCount == 37);
    api.pending.first.complete();
    await done;
    expect(c.state.error, isNull);
    expect(c.state.translatedCount, 48);
    expect(api.peak, 2);
    expect(api.requests.expand((x) => x).toSet().length, 48);
    await c.translate(chapter, 'zh');
    expect(api.requests.length, 2);
  });
  test('Mirai starts four batches before any reply and refills the first free slot', () async {
    final pages = _Pages(50)..hold.complete();
    final api = _Api();
    final cubit = ComicTranslateCubit(pages, api: () => api);
    addTearDown(cubit.close);
    final done = cubit.translate(chapter, 'zh');
    await until(() => api.pending.length == 4);
    await until(() => cubit.state.scanned == 4);
    api.pending[2].complete();
    await until(() => api.pending.length == 5);
    api.pending[4].complete();
    await until(() => api.pending.length == 6);
    for (final gate in api.pending.reversed) {
      if (!gate.isCompleted) gate.complete();
    }
    await done;
    expect(api.peak, 4);
    expect(cubit.state.error, isNull);
    expect(api.requests.expand((ids) => ids).toSet(), hasLength(200));
    for (final page in cubit.state.pages.values) {
      for (final bubble in page.bubbles) {
        expect(bubble.translation, 'Việt ${bubble.id}');
      }
    }
  });
  test('Sparse pages dispatch while the next image is stalled and ignore cancelled replies', () async {
    final pages = _Pages(1);
    final api = _Api();
    final c = ComicTranslateCubit(pages, api: () => api);
    addTearDown(c.close);
    final done = c.translate(chapter, 'zh');
    await until(() => api.requests.isNotEmpty);
    expect(c.state.scanned, 1);
    c.reset();
    pages.hold.complete();
    api.pending.first.complete();
    await done;
    expect(c.state.pages, isEmpty);
  });
  test('Compact replies preserve empty bubbles and glossary terms', () {
    final result = parseComicReply('1.1|Đi mau!\n1.2|\n{"term":"字","vi":"Chữ"}');
    expect(result.translations, {'1.1': 'Đi mau!', '1.2': ''});
    expect(result.terms, {'字': 'Chữ'});
  });
}
