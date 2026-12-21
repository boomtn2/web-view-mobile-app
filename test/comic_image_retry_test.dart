import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/core/storage/comic_files.dart';
import 'package:webview/core/storage/disk_cache.dart';
import 'package:webview/core/widgets/cached_image.dart';
import 'package:webview/features/comic/data/comic_translator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('OCR keeps offline chapter images without calling the downloader', () async {
    final root = await Directory.systemTemp.createTemp('comic-offline');
    addTearDown(() => root.delete(recursive: true));
    AppStorage.overrideRoot(root);
    await ComicFiles('chapter', download: true).save('page', () async => Uint8List.fromList([7, 8]));
    final translator = ComicTranslator(download: (_, _) => throw StateError('Unexpected download'));
    await translator.keepImage('chapter', 'page');
    final saved = await ComicFiles('chapter').image('page');
    expect(await saved.readAsBytes(), [7, 8]);
  });

  test('OCR retries a failed reader download immediately and saves the image', () async {
    final root = await Directory.systemTemp.createTemp('comic-retry');
    addTearDown(() => root.delete(recursive: true));
    AppStorage.overrideRoot(root);
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => root.path);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final previous = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previous);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var requests = 0;
    server.listen((request) async {
      if (++requests == 1) {
        request.response.statusCode = 503;
      } else {
        request.response.headers.contentType = ContentType('image', 'jpeg');
        request.response.add([1, 2, 3]);
      }
      await request.response.close();
    });
    final chapter = 'http://127.0.0.1:${server.port}/chapter';
    final url = '$chapter/34.jpg';
    final cache = ImageFileCache.instance;
    final headers = {'Referer': chapter};
    await expectLater(cache.bytes(url, headers), throwsA(isA<HttpException>()));
    await expectLater(cache.bytes(url, headers), throwsStateError);
    await ComicTranslator.instance.keepImage(chapter, url);
    expect(await cache.bytes(url, headers), [1, 2, 3]);
    final staleUrl = '$chapter/35.jpg';
    final stale = await DiskCache.images.fileFor(staleUrl);
    await stale.writeAsBytes([4, 5]);
    await stale.setLastModified(DateTime.now().subtract(const Duration(days: 31)));
    await ComicTranslator.instance.keepImage(chapter, staleUrl);
    expect(await (await ComicFiles(chapter).image(staleUrl)).readAsBytes(), [4, 5]);
    expect(requests, 2);
  });
}
