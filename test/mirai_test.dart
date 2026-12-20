import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/reader/domain/reader_settings.dart';
import 'package:webview/features/translate/data/mirai_translator.dart';
import 'package:webview/features/translate/data/translator.dart';

void main() {
  test('Only SOL comic text batches opt out of streaming', () {
    final client = MiraiTranslator('fake', 'gpt-5.6-sol');
    final comic = <String, Object?>{'mode': 'comic', 'text': 'hello'};
    expect(client.payload(comic)['stream'], false);
    expect(client.payload(comic).containsKey('stream_options'), false);
    expect(
      client.payload({
        ...comic,
        'images': ['image'],
      })['stream'],
      true,
    );
    expect(client.payload({'text': 'hello'})['stream'], true);
    expect(MiraiTranslator('fake', 'other').payload(comic)['stream'], true);
  });
  test('Settings keep Mirai selection without putting a key in reader settings', () {
    const settings = ReaderSettings(translateEngine: TranslateEngine.mirai);
    expect(ReaderSettings.fromJson(settings.toJson()).translateEngine, TranslateEngine.mirai);
    expect(TranslateEngine.mirai.api, isA<MiraiTranslator>());
    expect(TranslateEngine.codex.api, isNot(isA<MiraiTranslator>()));
  });
  test('Text and images use separate models and no host-specific fields', () {
    final client = MiraiTranslator('fake-test-credential', 'model-text', visionModel: 'model-vision');
    final text = client.payload({'text': 'chapter'});
    expect(text['model'], 'model-text');
    expect(text['temperature'], 0.9);
    expect(text['max_tokens'], 4000);
    expect(text['stream'], isTrue);
    expect(text['stream_options'], {'include_usage': true});
    expect(text['messages'], [
      {'role': 'user', 'content': 'chapter'},
    ]);
    final image = client.payload({
      'mode': 'comic',
      'text': 'review',
      'images': ['data:image/png;base64,AA=='],
    });
    expect(image['model'], 'model-vision');
    expect(image['messages'], [
      {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': 'review'},
          {
            'type': 'image_url',
            'image_url': {'url': 'data:image/png;base64,AA=='},
          },
        ],
      },
    ]);
    expect(image.containsKey('mode'), isFalse);
    expect(jsonEncode(image), isNot(contains(client.key)));
    expect(
      MiraiTranslator('fake', 'both').payload({
        'text': 'review',
        'images': ['img'],
      })['model'],
      'both',
    );
  });
  test('Incomplete replies and missing credentials never become a translation', () async {
    final response = {
      'choices': [
        {
          'finish_reason': 'stop',
          'message': {'content': ' Chào bạn! '},
        },
      ],
    };
    expect(MiraiTranslator.readReply(response), 'Chào bạn!');
    response['choices']!.first['finish_reason'] = 'length';
    expect(() => MiraiTranslator.readReply(response), throwsA(isA<TranslateException>()));
    expect(() => MiraiTranslator.readReply({}), throwsA(isA<TranslateException>()));
    await expectLater(MiraiTranslator('', 'test').models(), throwsA(isA<TranslateException>()));
    await expectLater(
      MiraiTranslator('fake', 'test').request({'text': 'abc'}, (_) {}, () => true),
      throwsA(isA<TranslateException>()),
    );
  });
}
