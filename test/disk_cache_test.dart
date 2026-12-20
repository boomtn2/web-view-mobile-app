import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/disk_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Cache lookup and cleanup agree on expiry and preserve fresh files', () async {
    final root = await Directory.systemTemp.createTemp('cache-test');
    addTearDown(() => root.delete(recursive: true));
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => root.path);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final cache = DiskCache.images;
    expect(await cache.freshFile('missing'), isNull);
    final fresh = await cache.fileFor('fresh');
    final old = await cache.fileFor('old');
    await fresh.writeAsString('fresh');
    await old.writeAsString('old');
    await old.setLastModified(DateTime.now().subtract(cache.maxAge + const Duration(days: 1)));
    expect(await cache.freshFile('old'), isNull);
    expect((await cache.freshFile('fresh'))?.path, fresh.path);
    await cache.prune();
    expect(await old.exists(), isFalse);
    expect(await fresh.exists(), isTrue);
  });
}
