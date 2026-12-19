import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/comic/data/comic_translator.dart';
import 'package:webview/features/comic/domain/comic_layout.dart';
import 'package:webview/features/comic/domain/comic_text.dart';
import 'package:webview/features/comic/presentation/comic_translate_cubit.dart';
import 'package:webview/features/source/domain/book.dart';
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
    onPartial('${ids.first}|Hi\n');
    await gate.future;
    running--;
    return ids.map((id) => '$id|Việt $id').join('\n');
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

Future<void> until(bool Function() ready) async {
  for (var i = 0; !ready() && i < 300; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(ready(), isTrue);
}

void main() {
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
