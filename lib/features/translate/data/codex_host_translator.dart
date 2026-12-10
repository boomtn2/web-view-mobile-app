import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/storage/app_storage.dart';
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
class CodexHostTranslator implements ChapterTranslator {
  CodexHostTranslator._();

  static final CodexHostTranslator instance = CodexHostTranslator._();

  /// Codex nhận ngữ cảnh dài; chỉ chia khi chương rất dài để mỗi lượt không
  /// chạy quá lâu. Chữ Hán dịch ra dài hơn nên mỗi lượt ít hơn.
  static const Map<String, int> maxCharsPerPart = {'vi': 12000, 'zh': 6000};
  static const Duration _connectTimeout = Duration(seconds: 8);

  final ValueNotifier<CodexHostConfig> config = ValueNotifier(CodexHostConfig.defaults);
  final Map<String, List<String>> _cache = {};
  final Map<String, Future<List<String>>> _inflight = {};

  static Future<File> _file() async => File(AppStorage.join((await AppStorage.root()).path, 'codex_host.json'));

  Future<void> load() async {
    final j = await AppStorage.readJson(await _file());
    if (j is Map) config.value = CodexHostConfig.fromJson(Map<String, dynamic>.from(j));
  }

  Future<void> save(CodexHostConfig value) async {
    config.value = value;
    await AppStorage.writeJson(await _file(), value.toJson());
  }

  @override
  List<String>? cached(String chapterUrl) => _cache[chapterUrl];

  @override
  void forget(String chapterUrl) => _cache.remove(chapterUrl);

  @override
  Future<List<String>> translateChapter(
    String chapterUrl,
    List<String> paragraphs, {
    String language = 'vi',
    void Function(TranslationProgress)? onProgress,
    bool Function()? isCancelled,
  }) {
    final done = _cache[chapterUrl];
    if (done != null) return Future.value(done);
    return _inflight[chapterUrl] ??= _translate(paragraphs, language, onProgress, isCancelled)
        .then((result) => _cache[chapterUrl] = result)
        .whenComplete(() {
          _inflight.remove(chapterUrl);
        });
  }

  Future<List<String>> _translate(
    List<String> paragraphs,
    String language,
    void Function(TranslationProgress)? onProgress,
    bool Function()? isCancelled,
  ) async {
    final parts = splitIntoParts(paragraphs, maxCharsPerPart[language] ?? 12000);
    final prompt = TranslatePrompts.forLanguage(language);
    final out = <String>[];
    for (var i = 0; i < parts.length; i++) {
      final text = await _request('$prompt\n\n${parts[i].join('\n\n')}', (partial) {
        onProgress?.call(
          TranslationProgress(part: i + 1, totalParts: parts.length, paragraphs: [...out, ...toParagraphs(partial)]),
        );
      }, isCancelled);
      out.addAll(toParagraphs(text));
      onProgress?.call(TranslationProgress(part: i + 1, totalParts: parts.length, paragraphs: List.of(out)));
    }
    return out;
  }

  Uri _endpoint(String path) {
    final base = config.value.url;
    final uri = Uri.tryParse('$base$path');
    if (base.isEmpty || uri == null || !uri.hasAuthority) {
      throw const TranslateException('Chưa đặt địa chỉ Codex Host. Mở menu ⋮ › Cài đặt Codex Host.');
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

  /// Gửi một lượt dịch, trả về toàn bộ văn bản; [onPartial] nhận bản đang viết.
  Future<String> _request(String text, void Function(String) onPartial, bool Function()? isCancelled) async {
    final client = HttpClient()..connectionTimeout = _connectTimeout;
    // Huỷ giữa chừng: đóng kết nối, host thấy client ngắt sẽ dừng Codex.
    final watch = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (isCancelled?.call() ?? false) client.close(force: true);
    });
    try {
      final res = await _post(client, {'text': text});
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
      throw const TranslateException('Codex Host ngắt kết nối giữa chừng. Bấm Dịch lại.');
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
    if (isCancelled?.call() ?? false) throw const TranslateException('Đã huỷ dịch.');
  }

  Future<TranslateException> _httpError(HttpClientResponse res) async {
    String? message;
    try {
      final body = await res.transform(utf8.decoder).join();
      message = (jsonDecode(body) as Map<String, dynamic>)['error'] as String?;
    } catch (_) {}
    return switch (res.statusCode) {
      HttpStatus.unauthorized => const TranslateException(
        'Sai mã truy cập (token). Nhập token mà Codex Host in ra trong Cài đặt Codex Host.',
      ),
      HttpStatus.notFound => const TranslateException(
        'Địa chỉ này không phải Codex Host bản mới (thiếu /api/translate). Hãy cập nhật và chạy lại host.',
      ),
      HttpStatus.methodNotAllowed => TranslateException(
        message ?? 'Địa chỉ sai: chỉ nhập phần https://… (không kèm đường dẫn), token nhập ô riêng.',
      ),
      HttpStatus.tooManyRequests => TranslateException(
        message ?? 'Sai token quá nhiều lần, host tạm khoá. Thử lại sau 15 phút.',
      ),
      _ => TranslateException(message ?? 'Codex Host báo lỗi HTTP ${res.statusCode}.'),
    };
  }

  TranslateException _networkError(Object e) {
    final url = config.value.url;
    if (e is SocketException || e is HttpException || e is TimeoutException) {
      return TranslateException(
        'Không kết nối được Codex Host ($url). Kiểm tra host đang chạy; '
        'máy ảo dùng 10.0.2.2, điện thoại thật dùng IP LAN của máy tính '
        '(chạy host với --host 0.0.0.0).',
      );
    }
    if (e is FormatException) {
      return TranslateException('Phản hồi lạ từ $url — địa chỉ có đúng là Codex Host không?');
    }
    return TranslateException('Lỗi khi dịch: $e');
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
        return 'Kết nối tốt. Codex Host sẵn sàng dịch.';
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
