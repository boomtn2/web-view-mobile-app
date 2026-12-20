import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/translate/data/mirai_activity.dart';
import 'package:webview/features/translate/data/mirai_translator.dart';
import 'package:webview/l10n/l10n.dart';

class _Local extends Fake implements HttpClient {
  _Local(this.client, this.uri);
  final HttpClient client;
  final Uri uri;
  @override
  set connectionTimeout(Duration? value) => client.connectionTimeout = value;
  @override
  set idleTimeout(Duration value) => client.idleTimeout = value;
  @override
  Future<HttpClientRequest> postUrl(Uri url) => client.postUrl(uri);
  @override
  void close({bool force = false}) => client.close(force: force);
}

void main() {
  for (final streaming in [false, true]) {
    test('Mirai reports sending, waiting, receiving and idle (stream=$streaming)', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final client = HttpClient();
      addTearDown(() async {
        client.close(force: true);
        await server.close(force: true);
      });
      final local = _Local(client, Uri.parse('http://127.0.0.1:${server.port}/'));
      final api = MiraiTranslator('fake', 'gpt-5.6-sol');
      final activity = MiraiActivity();
      final labels = <String>[];
      activity.addListener(() => labels.add(activity.label(tr)));
      final job = HttpOverrides.runZoned(
        () => activity.track(() => api.request({'text': 'hi', if (!streaming) 'mode': 'comic'}, (_) {})),
        createHttpClient: (_) => local,
      );
      final request = await server.first;
      final body = jsonDecode(await utf8.decoder.bind(request).join()) as Map;
      expect(body['stream'], streaming);
      expect(labels, [tr.sendingToMirai, tr.miraiWaiting]);
      final response = request.response;
      if (streaming) {
        response.headers.contentType = ContentType('text', 'event-stream');
        response.write('data: {"choices":[{"delta":{"content":"Hi"}}]}\n\ndata: [DONE]\n');
      } else {
        response.headers.contentType = ContentType.json;
        response.write('{"choices":[{"message":{"content":"Hi"}}]}');
      }
      await response.close();
      expect(await job, 'Hi');
      expect(labels, [tr.sendingToMirai, tr.miraiWaiting, tr.miraiReceiving, '']);
    }, timeout: const Timeout(Duration(seconds: 6)));
  }
  test('Parallel requests stay separate and stale notifications are ignored', () async {
    final activity = MiraiActivity();
    await activity.track(() async {
      final first = MiraiActivity.begin()!;
      final second = MiraiActivity.begin()!;
      first(MiraiPhase.waiting);
      expect(activity.label(tr), contains(tr.sendingToMirai));
      expect(activity.label(tr), contains(tr.miraiWaiting));
      second(MiraiPhase.waiting);
      expect(activity.label(tr), '2 × ${tr.miraiWaiting}');
      first(null);
      expect(activity.label(tr), tr.miraiWaiting);
      activity.reset();
      second(MiraiPhase.receiving);
      expect(activity.label(tr), isEmpty);
    });
  });
}
