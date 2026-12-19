import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../l10n/l10n.dart';
import 'api_translator.dart';
import 'codex_host_translator.dart';
import 'translator.dart';

extension TranslationApi on TranslateEngine {
  ApiTranslator get api => this == TranslateEngine.mirai ? MiraiTranslator.current : CodexHostTranslator.instance;
  String get apiName => this == TranslateEngine.mirai ? label : TranslateEngine.codex.label;
}

class MiraiTranslator extends ApiTranslator {
  MiraiTranslator(this.key, this.model, {this.visionModel = ''});
  final String key;
  final String model;
  final String visionModel;
  static const endpoint = 'https://api.miraiapi.com/v1';
  static const _storage = FlutterSecureStorage();
  static const _name = 'mirai_config_v1';
  static MiraiTranslator current = MiraiTranslator('', '');

  static Future<void> load() async {
    final raw = await _storage.read(key: _name);
    if (raw == null) return;
    final config = jsonDecode(raw) as Map;
    current = MiraiTranslator(
      config['key'] as String,
      config['model'] as String,
      visionModel: config['vision'] as String? ?? '',
    );
  }

  Future<void> save() async {
    if (key.isEmpty || model.isEmpty) throw TranslateException(tr.miraiMissing);
    await _storage.write(key: _name, value: jsonEncode({'key': key, 'model': model, 'vision': visionModel}));
    current = this;
  }

  static Future<void> clear() async {
    await _storage.delete(key: _name);
    current = MiraiTranslator('', '');
  }

  Future<Map<String, dynamic>> _call({Map<String, Object?>? payload, bool Function()? cancelled}) async {
    if (key.trim().isEmpty) throw TranslateException(tr.miraiMissing);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    void check() {
      if (cancelled?.call() ?? false) throw TranslateException(tr.translationCancelled);
    }

    final timer = Timer.periodic(const Duration(milliseconds: 350), (_) {
      if (cancelled?.call() ?? false) client.close(force: true);
    });
    try {
      check();
      final url = Uri.parse('$endpoint/${payload == null ? 'models' : 'chat/completions'}');
      final req = await client.openUrl(payload == null ? 'GET' : 'POST', url);
      req.followRedirects = false;
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $key');
      if (payload != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(payload)));
      }
      final res = await req.close().timeout(Duration(seconds: payload == null ? 20 : 180));
      check();
      if (res.statusCode != 200) {
        if (res.statusCode == 401 || res.statusCode == 403) throw TranslateException(tr.miraiAuth);
        throw TranslateException(tr.miraiHttp(res.statusCode));
      }
      final raw = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 60));
      check();
      final result = jsonDecode(raw);
      if (result is! Map<String, dynamic>) throw TranslateException(tr.miraiInvalid);
      return result;
    } on TranslateException {
      rethrow;
    } on FormatException {
      throw TranslateException(tr.miraiInvalid);
    } catch (_) {
      check();
      throw TranslateException(tr.miraiConnection);
    } finally {
      timer.cancel();
      client.close(force: true);
    }
  }

  Future<List<String>> models() async {
    final data = (await _call())['data'];
    if (data is! List) throw TranslateException(tr.miraiInvalid);
    final ids = {
      for (final item in data)
        if (item is Map && item['id'] is String) item['id'] as String,
    };
    if (ids.isEmpty) throw TranslateException(tr.miraiInvalid);
    return ids.toList()..sort();
  }

  Map<String, Object?> payload(Map<String, Object?> input) {
    final text = input['text'] as String;
    final images = input['images'] as List? ?? const [];
    final selected = images.isNotEmpty && visionModel.isNotEmpty ? visionModel : model;
    if (selected.isEmpty) throw TranslateException(tr.miraiMissing);
    return {
      'model': selected,
      'stream': false,
      'messages': [
        {
          'role': 'user',
          'content': images.isEmpty
              ? text
              : [
                  {'type': 'text', 'text': text},
                  for (final image in images)
                    {
                      'type': 'image_url',
                      'image_url': {'url': image},
                    },
                ],
        },
      ],
    };
  }

  static String readReply(Map<String, dynamic> response) {
    final choices = response['choices'];
    if (choices is List && choices.isNotEmpty && choices.first is Map) {
      final choice = choices.first as Map;
      if (choice['finish_reason'] == 'length') throw TranslateException(tr.miraiTruncated);
      final message = choice['message'];
      if (message is Map && message['content'] is String) {
        final text = (message['content'] as String).trim();
        if (text.isNotEmpty) return text;
      }
    }
    throw TranslateException(tr.miraiInvalid);
  }

  @override
  Future<String> request(
    Map<String, Object?> body,
    void Function(String) onPartial, [
    bool Function()? isCancelled,
  ]) async {
    final result = readReply(await _call(payload: payload(body), cancelled: isCancelled));
    onPartial(result);
    return result;
  }
}
