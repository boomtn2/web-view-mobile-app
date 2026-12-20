import 'dart:async';
import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/features/reader/presentation/batch_translation.dart';
import 'package:webview/features/source/domain/book.dart';
import 'package:webview/features/translate/data/api_translator.dart';
import 'package:webview/features/translate/data/chatgpt_translator.dart';
import 'package:webview/features/translate/presentation/translate_cubit.dart';

class _StalledWebView extends Fake implements InAppWebViewController {
  final opened = Completer<void>();
  @override
  Future<void> loadUrl({
    required URLRequest urlRequest,
    WebUri? allowingReadAccessTo,
    Uri? iosAllowingReadAccessTo,
  }) async {
    opened.complete();
  }
}

class _Api extends ApiTranslator {
  final pending = <Completer<String>>[];
  final checks = <bool Function()?>[];
  @override
  Future<String> request(Map<String, Object?> body, void Function(String) onPartial, [bool Function()? isCancelled]) {
    final reply = Completer<String>();
    checks.add(isCancelled);
    pending.add(reply);
    return reply.future;
  }
}

ChapterContent chapter(String name, [String? next]) =>
    ChapterContent(url: name, bookTitle: 'book', title: name, paragraphs: ['paragraph $name'], nextUrl: next);

void main() {
  test('Parallel parts publish in order and retry only the invalid part', () async {
    final api = _Api();
    final progress = <List<String>>[];
    final job = api.translateChapter('long', [
      'a' * 3000,
      'b' * 3000,
      'c' * 3000,
    ], onProgress: (p) => progress.add(p.paragraphs));
    expect(api.pending, hasLength(2));
    api.pending[1].complete('{"id":"1","t":"B"}');
    await Future<void>.delayed(Duration.zero);
    expect(progress, isEmpty);
    expect(api.pending, hasLength(3));
    api.pending[0].complete('bad');
    await Future<void>.delayed(Duration.zero);
    expect(api.pending, hasLength(4));
    api.pending[3].complete('{"id":"1","t":"A"}');
    api.pending[2].complete('{"id":"1","t":"C"}');
    expect(await job, ['A', 'B', 'C']);
    expect(progress.map((p) => p.join()), ['A', 'AB', 'ABC']);
  });

  test('Invalid replies stop after one retry and cancel the sibling request', () async {
    final api = _Api();
    final job = api.translateChapter('invalid', List.filled(3, 'a' * 3000));
    api.pending.first.complete('bad');
    await Future<void>.delayed(Duration.zero);
    expect(api.pending, hasLength(3));
    api.pending.last.complete('bad again');
    await expectLater(job, throwsException);
    expect(api.checks[1]!(), isTrue);
    api.pending[1].complete('late');
    await Future<void>.delayed(Duration.zero);
    expect(api.pending, hasLength(3));
    expect(api.cached('invalid'), isNull);
  });

  test('Cancellation stops both workers and prevents further requests', () async {
    final api = _Api();
    var stop = false;
    final job = api.translateChapter('cancel', List.filled(3, 'a' * 3000), isCancelled: () => stop);
    stop = true;
    expect(api.checks.map((check) => check!()), [true, true]);
    for (final pending in api.pending) {
      pending.complete('late');
    }
    await expectLater(job, throwsException);
    expect(api.pending, hasLength(2));
    expect(api.cached('cancel'), isNull);
  });

  test('ChatGPT releases its queue while waiting for a page that never finishes loading', () async {
    final web = _StalledWebView();
    final api = ChatGptTranslator.instance..attach(web);
    addTearDown(() => api.detach(web));
    var stop = false;
    final result = api.translateChapter('stalled', ['text'], isCancelled: () => stop);
    await web.opened.future;
    stop = true;
    await expectLater(result, throwsA(isA<ChatGptException>()));
    expect(await api.translateChapter('empty', []), isEmpty);
  }, timeout: const Timeout(Duration(seconds: 3)));
  test('A to B to A never joins a cancelled job, late completion cannot remove the new job', () async {
    final api = _Api();
    final reader = TranslateCubit(() => api, enabled: true);
    final a = reader.translate(chapter('a'), 'vi');
    reader.cancel();
    final b = reader.translate(chapter('b'), 'vi');
    reader.reset();
    final again = reader.translate(chapter('a'), 'vi');
    expect(api.pending, hasLength(3));
    expect(api.checks.map((c) => c!()), [true, true, false]);
    api.pending[0].complete('obsolete');
    api.pending[1].complete('wrong');
    await Future.wait([a, b]);
    expect(api.cached('a'), isNull);
    expect(api.cached('b'), isNull);
    expect(reader.running, isTrue);
    final shared = api.translateChapter('a', ['paragraph a']);
    expect(api.pending, hasLength(3));
    api.pending[2].complete('{"id":"1","t":"correct"}');
    await again;
    expect(await shared, ['correct']);
    expect(reader.state.translated, ['correct']);
    expect(reader.running, isFalse);
    await reader.close();
  });
  test('Closing the reader cancels a multipart translation before another request', () async {
    final api = _Api();
    final reader = TranslateCubit(() => api, enabled: true);
    final job = reader.translate(chapter('text' * 5000), 'zh');
    await reader.close();
    expect(api.checks.single!(), isTrue);
    api.pending.single.complete('late');
    await job;
    expect(api.pending, hasLength(1));
  });
  test('Batch follows chapter links once, stops on cycles and restores translations after restart', () async {
    final root = await Directory.systemTemp.createTemp('translation');
    AppStorage.overrideRoot(root);
    addTearDown(() => root.delete(recursive: true));
    final api = _Api();
    final reader = TranslateCubit(() => api, cacheId: () => 'test', enabled: true);
    final worker = reader.fork();
    final names = <String>[];
    final count = await translateSequence(
      first: chapter('a', 'b'),
      count: 5,
      load: (url) async => chapter(url, 'a'),
      cancelled: () => false,
      translate: (c, i) async {
        names.add(c.url);
        final job = worker.translate(c, 'vi');
        while (api.pending.length <= i) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
        api.pending[i].complete('{"id":"1","t":"translated ${c.url}"}');
        await job;
      },
    );
    expect(count, 2);
    expect(names, ['a', 'b']);
    expect(reader.state.translated, isNull);
    final restored = TranslateCubit(() => throwingApi, cacheId: () => 'test', enabled: true);
    await restored.translate(chapter('b', 'a'), 'vi');
    expect(restored.state.translated, ['translated b']);
    await restored.close();
    await worker.close();
    await reader.close();
  }, timeout: const Timeout(Duration(seconds: 6)));
  test('Cancel during load skips the following chapter', () async {
    var stop = false;
    final names = <String>[];
    final count = await translateSequence(
      first: chapter('a', 'b'),
      count: 4,
      load: (url) async {
        stop = true;
        return chapter(url);
      },
      translate: (c, i) async {
        names.add(c.url);
      },
      cancelled: () => stop,
    );
    expect(count, 1);
    expect(names, ['a']);
  });
}

final throwingApi = _Offline();

class _Offline extends ApiTranslator {
  @override
  Future<String> request(Map<String, Object?> body, void Function(String) onPartial, [bool Function()? isCancelled]) =>
      throw StateError('No network');
}
