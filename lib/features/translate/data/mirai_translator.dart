import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../app/bootstrap.dart';
import '../../../core/error/exceptions.dart';
import '../../../l10n/l10n.dart';
import 'api_translator.dart';
import 'codex_host_translator.dart';
import 'mirai_activity.dart';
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

  static final Future<void> _ready = guardInit('mirai', _load(), null);
  static Future<void> load() => _ready;
  static Future<void> _load() async {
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
        throw await _httpError(res);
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
      throw NetworkUnavailableException();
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
    final stream = input['mode'] != 'comic' || images.isNotEmpty || selected != 'gpt-5.6-sol';
    return {
      'model': selected,
      'temperature': 0.9,
      'max_tokens': 4000,
      if (stream) 'stream_options': {'include_usage': true},
      'stream': stream,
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

  // Lease a dedicated client so cancelling one stream never closes its sibling.
  static const comicConcurrency = 4;
  final _idle = <HttpClient>[];

  @override
  Future<String> request(
    Map<String, Object?> body,
    void Function(String) onPartial, [
    bool Function()? isCancelled,
  ]) async {
    if (identical(this, current)) {
      await load();
      if (!identical(this, current)) return current.request(body, onPartial, isCancelled);
    }
    if (key.trim().isEmpty) throw TranslateException(tr.miraiMissing);
    final client = _idle.isNotEmpty
        ? _idle.removeLast()
        : (HttpClient()
            ..connectionTimeout = const Duration(seconds: 12)
            ..idleTimeout = const Duration(seconds: 45));
    var reusable = false;
    final phase = MiraiActivity.begin();
    void check() {
      if (isCancelled?.call() ?? false) throw TranslateException(tr.translationCancelled);
    }

    final timer = Timer.periodic(const Duration(milliseconds: 350), (_) {
      if (isCancelled?.call() ?? false) client.close(force: true);
    });
    try {
      check();
      final req = await client.postUrl(Uri.parse('$endpoint/chat/completions'));
      req.followRedirects = false;
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $key');
      req.headers.contentType = ContentType.json;
      final bytes = utf8.encode(jsonEncode(payload(body)));
      req.contentLength = bytes.length;
      req.add(bytes);
      await req.flush().timeout(const Duration(seconds: 90));
      check();
      final response = req.close();
      phase?.call(MiraiPhase.waiting);
      final res = await response.timeout(const Duration(seconds: 180));
      check();
      if (res.statusCode != 200) throw await _httpError(res);

      final buffer = StringBuffer();
      final nonStreaming = StringBuffer();
      var sawSse = false;
      final jsonBody = res.headers.contentType?.mimeType == 'application/json';
      final incoming = res.timeout(const Duration(seconds: 90)).transform(utf8.decoder).map((chunk) {
        if (jsonBody && chunk.trim().isNotEmpty) phase?.call(MiraiPhase.receiving);
        return chunk;
      });
      var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
      await for (final line in incoming.transform(const LineSplitter())) {
        check();
        if (line.isEmpty) continue;
        if (!line.startsWith('data:')) {
          if (!sawSse) {
            nonStreaming.writeln(line);
            if (line.trimLeft().startsWith('{')) phase?.call(MiraiPhase.receiving);
          }
          continue;
        }
        sawSse = true;
        final data = line.substring(5).trim();
        if (data.isEmpty) continue;
        if (data == '[DONE]') break;
        final event = jsonDecode(data);
        if (event is! Map<String, dynamic>) continue;
        final error = event['error'];
        if (error != null) {
          final message = error is Map ? error['message']?.toString() : error.toString();
          throw TranslateException(
            message?.trim().isNotEmpty == true ? message!.replaceAll(key, '***') : tr.miraiInvalid,
          );
        }
        final choices = event['choices'];
        if (choices is! List || choices.isEmpty || choices.first is! Map) continue;
        if ((choices.first as Map)['finish_reason'] == 'length') throw TranslateException(tr.miraiTruncated);
        final delta = (choices.first as Map)['delta'];
        final content = delta is Map ? delta['content'] : null;
        if (content is! String || content.isEmpty) continue;
        phase?.call(MiraiPhase.receiving);
        buffer.write(content);
        final now = DateTime.now();
        if (now.difference(lastEmit) >= const Duration(milliseconds: 120)) {
          lastEmit = now;
          onPartial(buffer.toString());
        }
      }
      check();
      if (!sawSse && nonStreaming.isNotEmpty) {
        reusable = true;
        final result = jsonDecode(nonStreaming.toString());
        if (result is! Map<String, dynamic>) throw TranslateException(tr.miraiInvalid);
        final text = readReply(result);
        onPartial(text);
        return text;
      }
      reusable = true;
      final text = buffer.toString().trim();
      if (text.isEmpty) throw TranslateException(tr.miraiInvalid);
      onPartial(text);
      return text;
    } on TranslateException {
      rethrow;
    } on FormatException {
      throw TranslateException(tr.miraiInvalid);
    } catch (_) {
      check();
      throw NetworkUnavailableException();
    } finally {
      phase?.call(null);
      timer.cancel();
      if (reusable && _idle.length < comicConcurrency && !(isCancelled?.call() ?? false)) {
        _idle.add(client);
      } else {
        client.close(force: true);
      }
    }
  }

  Future<TranslateException> _httpError(HttpClientResponse res) async {
    String? detail;
    try {
      final raw = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 20));
      final result = jsonDecode(raw);
      final error = result is Map ? result['error'] : null;
      detail = error is Map ? error['message']?.toString() : error?.toString();
    } catch (_) {}
    final suffix = detail?.trim().isNotEmpty == true ? ': ${detail!.trim().replaceAll(key, '***')}' : '';
    if (res.statusCode == 401 || res.statusCode == 403) {
      return TranslateException('${tr.miraiAuth}$suffix');
    }
    return TranslateException('${tr.miraiHttp(res.statusCode)}$suffix');
  }
}
