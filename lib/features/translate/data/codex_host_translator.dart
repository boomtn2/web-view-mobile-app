import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../app/bootstrap.dart';
import '../../../core/error/exceptions.dart';
import '../../../core/storage/app_storage.dart';
import '../../../l10n/l10n.dart';
import 'api_translator.dart';
import 'translator.dart';

/// Địa chỉ và mã truy cập của Codex Host (dự án `codex-host`).
@immutable
class CodexHostConfig {
  const CodexHostConfig({required this.url, this.token = ''});

  /// Máy ảo Android thấy máy tính chạy host qua 10.0.2.2.
  static CodexHostConfig get defaults =>
      CodexHostConfig(url: !kIsWeb && Platform.isAndroid ? 'http://10.0.2.2:8787' : 'http://127.0.0.1:8787');

  final String url;
  final String token;

  factory CodexHostConfig.fromJson(Map<String, dynamic> j) => CodexHostConfig(
    url: (j['url'] as String?)?.trim().isNotEmpty == true ? j['url'] as String : defaults.url,
    token: j['token'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {'url': url, 'token': token};

  /// Từ ô nhập: nhận cả link đầy đủ host in ra (`https://…/?token=…`).
  /// Chỉ giữ scheme://host:port; token trong link dùng khi ô token để trống.
  static CodexHostConfig fromInput(String rawUrl, String rawToken) {
    var u = rawUrl.trim();
    var token = rawToken.trim();
    if (u.isEmpty) return CodexHostConfig(url: u, token: token);
    if (!u.contains('://')) u = 'http://$u';
    final uri = Uri.tryParse(u);
    if (uri == null || !uri.hasAuthority) {
      while (u.endsWith('/')) {
        u = u.substring(0, u.length - 1);
      }
      return CodexHostConfig(url: u, token: token);
    }
    if (token.isEmpty) token = uri.queryParameters['token']?.trim() ?? '';
    return CodexHostConfig(url: '${uri.scheme}://${uri.authority}', token: token);
  }
}

/// Dịch chương qua Codex Host: `POST /api/translate`, nhận NDJSON từng dòng
/// (`{"t":"delta","d":...}` … `{"t":"done","text":...}`).
class CodexHostTranslator extends ApiTranslator {
  CodexHostTranslator._();

  static final CodexHostTranslator instance = CodexHostTranslator._();

  static const Duration _connectTimeout = Duration(seconds: 8);

  final ValueNotifier<CodexHostConfig> config = ValueNotifier(CodexHostConfig.defaults);
  static Future<File> _file() async => File(AppStorage.join((await AppStorage.root()).path, 'codex_host.json'));

  late final Future<void> _ready = guardInit('codex host', _load(), null);
  Future<void> load() => _ready;

  Future<void> _load() async {
    final j = await AppStorage.readJson(await _file());
    if (j is Map) config.value = CodexHostConfig.fromJson(Map<String, dynamic>.from(j));
  }

  Future<void> save(CodexHostConfig value) async {
    await load();
    config.value = value;
    await AppStorage.writeJson(await _file(), value.toJson());
  }

  Uri _endpoint(String path) {
    final base = config.value.url;
    final uri = Uri.tryParse('$base$path');
    if (base.isEmpty || uri == null || !uri.hasAuthority) {
      throw TranslateException(tr.errCodexNoUrl);
    }
    return uri;
  }

  Future<HttpClientResponse> _post(HttpClient client, Map<String, Object?> body) async {
    final uri = _endpoint('/api/translate');
    final req = await client.postUrl(uri);
    req.headers.contentType = ContentType.json;
    final token = config.value.token.trim();
    if (token.isNotEmpty) req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    req.add(utf8.encode(jsonEncode(body)));
    return req.close();
  }

  /// Gửi một lượt dịch ([body] của `POST /api/translate`), trả về toàn bộ văn bản;
  /// [onPartial] nhận bản đang viết.
  @override
  Future<String> request(
    Map<String, Object?> body,
    void Function(String) onPartial, [
    bool Function()? isCancelled,
  ]) async {
    await load();
    final client = HttpClient()..connectionTimeout = _connectTimeout;
    // Huỷ giữa chừng: đóng kết nối, host thấy client ngắt sẽ dừng Codex.
    final watch = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (isCancelled?.call() ?? false) client.close(force: true);
    });
    try {
      final res = await _post(client, body);
      if (res.statusCode != HttpStatus.ok) throw await _httpError(res);

      final buffer = StringBuffer();
      var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
      await for (final line in res.transform(utf8.decoder).transform(const LineSplitter())) {
        if (line.isEmpty) continue;
        final m = jsonDecode(line) as Map<String, dynamic>;
        switch (m['t']) {
          case 'reset':
            buffer.clear();
          case 'delta':
            buffer.write(m['d'] as String);
            // Cập nhật màn hình tối đa ~6 lần/giây.
            final now = DateTime.now();
            if (now.difference(lastEmit) > const Duration(milliseconds: 160)) {
              lastEmit = now;
              onPartial(buffer.toString());
            }
          case 'done':
            return m['text'] as String? ?? buffer.toString();
          case 'error':
            throw TranslateException('Codex: ${m['message']}');
        }
      }
      _throwIfCancelled(isCancelled);
      throw TranslateException(tr.errCodexDisconnected);
    } on TranslateException {
      rethrow;
    } on Object catch (e) {
      _throwIfCancelled(isCancelled);
      throw _networkError(e);
    } finally {
      watch.cancel();
      client.close(force: true);
    }
  }

  void _throwIfCancelled(bool Function()? isCancelled) {
    if (isCancelled?.call() ?? false) throw TranslateException(tr.translationCancelled);
  }

  Future<TranslateException> _httpError(HttpClientResponse res) async {
    String? message;
    try {
      final body = await res.transform(utf8.decoder).join();
      message = (jsonDecode(body) as Map<String, dynamic>)['error'] as String?;
    } catch (_) {}
    return switch (res.statusCode) {
      HttpStatus.unauthorized => TranslateException(tr.errCodexBadToken),
      HttpStatus.notFound => TranslateException(tr.errCodexOutdated),
      HttpStatus.methodNotAllowed => TranslateException(message ?? tr.errCodexBadUrl),
      HttpStatus.tooManyRequests => TranslateException(message ?? tr.errCodexLocked),
      _ => TranslateException(message ?? tr.errCodexHttp(res.statusCode)),
    };
  }

  Exception _networkError(Object e) {
    final url = config.value.url;
    if (e is SocketException || e is HttpException || e is TimeoutException) {
      return NetworkUnavailableException(tr.errCodexUnreachable(url));
    }
    if (e is FormatException) {
      return TranslateException(tr.errCodexStrangeResponse(url));
    }
    return TranslateException(tr.errTranslateFailed(e));
  }

  /// Kiểm tra địa chỉ và token: gửi yêu cầu rỗng, host trả 400 nếu mọi thứ ổn.
  Future<String> testConnection(CodexHostConfig candidate) async {
    final previous = config.value;
    config.value = candidate;
    final client = HttpClient()..connectionTimeout = _connectTimeout;
    try {
      final res = await _post(client, {'text': ''}).timeout(const Duration(seconds: 10));
      if (res.statusCode == HttpStatus.badRequest) {
        await res.drain<void>();
        return tr.codexConnected;
      }
      throw await _httpError(res);
    } on TranslateException {
      rethrow;
    } on Object catch (e) {
      throw _networkError(e);
    } finally {
      client.close(force: true);
      config.value = previous;
    }
  }
}
