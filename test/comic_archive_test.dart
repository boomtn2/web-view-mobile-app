import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/core/storage/comic_files.dart';
import 'package:webview/core/widgets/cached_image.dart';
import 'package:webview/features/comic/data/comic_archive.dart';
import 'package:webview/features/comic/domain/comic_text.dart';
import 'package:webview/features/source/domain/book.dart';

void main() {
  test('Chương dịch dở vẫn giữ ảnh cuối chưa OCR', () async {
    final root = await Directory.systemTemp.createTemp('comic');
    addTearDown(() => root.delete(recursive: true));
    AppStorage.overrideRoot(root);
    const chapter = ChapterContent(
      url: 'partial',
      title: 'Chương',
      bookTitle: 'Truyện',
      paragraphs: [],
      images: ['first', 'last'],
    );
    await ComicFiles(chapter.url).save('last', () async => Uint8List.fromList([3, 4]));
    await ComicArchive(chapter, 'zh', {
      'first': const ComicPageText(url: 'first', width: 100, height: 200, bubbles: []),
    }).save();
    final saved = (await ComicArchive.find(chapter.url))!;
    expect(saved.complete, isFalse);
    expect(saved.chapter.images, ['first', 'last']);
    expect(await ImageFileCache.instance.bytes(saved.chapter.images.last, {'Referer': chapter.url}), [3, 4]);
  });

  test('Mở lại ảnh và bản dịch từ máy, xoá riêng từng bản', () async {
    final root = await Directory.systemTemp.createTemp('comic');
    addTearDown(() => root.delete(recursive: true));
    AppStorage.overrideRoot(root);
    const c = ChapterContent(url: 'chapter', title: 'Chương', bookTitle: 'Truyện', paragraphs: [], images: ['page']);
    final files = ComicFiles(c.url);
    await files.save('page', () async => Uint8List.fromList([1, 2]));
    await files.save('page', () => throw StateError('tải lại'));
    const page = ComicPageText(
      url: 'page',
      width: 10,
      height: 20,
      bubbles: [ComicBubble(id: '1.1', box: Rect.zero, source: '你好', translation: 'Xin chào')],
    );
    await ComicArchive(c, 'zh', {'page': page}).save();
    final saved = await ComicArchive.read((await ComicArchive.history()).single);
    expect(saved!.complete, isTrue);
    expect(saved.pages['page']!.bubbles.single.translation, 'Xin chào');
    Future<Uint8List> read() => ImageFileCache.instance.bytes('page', {'Referer': c.url});
    expect(await read(), [1, 2]);
    await ComicFiles(c.url, download: true).save('page', read);
    await files.remove();
    expect(await ComicArchive.history(), isEmpty);
    expect(await read(), [1, 2]);
  });
}
