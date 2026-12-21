import 'dart:async';
import 'dart:collection';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../l10n/l10n.dart';
import '../error/exceptions.dart';
import '../storage/cache_maintenance.dart';
import '../utils/background.dart';
import 'ad_block.dart';
import 'web_error.dart';

/// Hàm JavaScript dùng chung cho script của mọi nguồn.
/// Ghép với script của nguồn: `jsCommon + r'''...'''`.
const String jsCommon = r'''
const abs = (h) => { if (!h || h.startsWith('#') || h.startsWith('javascript:')) return null; try { return new URL(h, location.href).href; } catch (e) { return null; } };
const txt = (el) => el ? el.textContent.replace(/\s+/g, ' ').trim() : '';
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const waitFor = async (fn, ms) => {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    try { const v = fn(); if (v) return v; } catch (e) {}
    await sleep(200);
  }
  return null;
};
const meta = (p) => {
  const m = document.querySelector('meta[property="' + p + '"], meta[name="' + p + '"]');
  return m ? (m.getAttribute('content') || '').trim() : '';
};
''';

const String _pageStateScript = r'''
const t = document.title || '';
const challenge = /Just a moment|Attention Required|Checking your browser|請稍候|请稍候/i.test(t)
  || !!document.querySelector('#challenge-form, #challenge-stage, #cf-challenge-running');
return JSON.stringify({ challenge, ready: document.readyState !== 'loading', url: location.href });
''';

/// Một WebView chạy ngầm (headless) dùng chung cho mọi nguồn truyện.
///
/// Trang được tải và chạy JavaScript như trình duyệt thật. Cookie dùng chung
/// với các [InAppWebView] hiển thị, nên đăng nhập hay xác minh Cloudflare ở
/// màn hình trình duyệt cũng có hiệu lực ở đây. Các yêu cầu chạy lần lượt.
class WebViewEngine {
  WebViewEngine._();

  static final WebViewEngine instance = WebViewEngine._();

  static const Duration _loadTimeout = Duration(seconds: 30);
  static const Duration _challengeWait = Duration(seconds: 20);

  /// Chặn thêm riêng cho WebView ngầm: không cần đăng nhập Google ở đây,
  /// trong khi trình duyệt hiển thị thì cần.
  static const Set<String> _extraBlockedHosts = {'apis.google.com'};

  HeadlessInAppWebView? _headless;
  InAppWebViewController? _controller;
  Completer<void>? _pageLoad;
  String? _currentUrl;
  String? _loadingUrl;
  int _mainFrameStatus = 0;
  Future<void> _queue = Future.value();

  /// Chạy [task] sau khi các yêu cầu trước đó xong (một WebView chỉ mở được
  /// một trang tại một thời điểm).
  Future<T> serial<T>(Future<T> Function() task) {
    final result = _queue.then((_) => task());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Gọi sau khi đăng nhập/xác minh để lần sau tải lại trang.
  void invalidate() => _currentUrl = null;

  /// Kết thúc yêu cầu WebView đang chờ khi mạng vừa mất.
  void cancelNetwork() {
    _currentUrl = null;
    _finishLoad(NetworkUnavailableException());
  }

  /// Mở [url]. Bỏ qua nếu trang đang mở chính là [url], trừ khi [force].
  /// Tự chờ trang xác minh Cloudflare (nếu có) qua đi.
  Future<void> open(String url, {bool force = false}) async {
    final controller = await _ensureStarted();
    if (!force && _currentUrl == url) return;

    _currentUrl = null;
    _loadingUrl = url;
    _mainFrameStatus = 0;
    final load = _pageLoad = Completer<void>();
    await controller.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
    await _awaitLoad(load);
    await _afterNavigation(url);
  }

  /// Chờ trang tải xong. Hết thời gian chờ vẫn tiếp tục: nội dung chính
  /// thường đã có. Lỗi mạng được diễn đạt lại (phân biệt mất mạng).
  Future<void> _awaitLoad(Completer<void> load) async {
    try {
      await load.future.timeout(_loadTimeout, onTimeout: () {});
    } on _LoadFailure catch (f) {
      final error = await f.error.resolveOffline();
      if (error.title == tr.webOfflineTitle) throw NetworkUnavailableException(error.summary);
      throw SourceException(error.summary);
    }
  }

  /// Chạy [functionBody] (ví dụ gửi form) rồi chờ trang chuyển xong.
  Future<void> runAndWaitForNavigation(String functionBody, [Map<String, dynamic> arguments = const {}]) async {
    final url = _currentUrl ?? '';
    _currentUrl = null;
    _mainFrameStatus = 0;
    final load = _pageLoad = Completer<void>();
    await eval(functionBody, arguments);
    await _awaitLoad(load);
    await _afterNavigation(url);
  }

  Future<void> _afterNavigation(String requestedUrl) async {
    var state = await _pageState();
    if (state['challenge'] == true) {
      final end = DateTime.now().add(_challengeWait);
      while (state['challenge'] == true && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(seconds: 1));
        state = await _pageState();
      }
      if (state['challenge'] == true) {
        throw ChallengeRequiredException(requestedUrl);
      }
      // Qua xác minh: trang thật vừa tải lại, mã lỗi cũ không còn đúng.
      _mainFrameStatus = 0;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }

    final code = _mainFrameStatus;
    if (code >= 400) {
      throw SourceException(code == 403 ? tr.errHttp403 : WebLoadError.http(code).summary);
    }
    _currentUrl = requestedUrl;
  }

  Future<Map<String, dynamic>> _pageState() async {
    try {
      return await eval(_pageStateScript);
    } catch (_) {
      // Trang đang chuyển hướng: coi như vẫn đang xác minh, thử lại sau.
      return const {'challenge': true};
    }
  }

  /// Chạy một script (thân hàm async trả về chuỗi JSON) và giải mã kết quả.
  Future<Map<String, dynamic>> eval(String functionBody, [Map<String, dynamic> arguments = const {}]) async {
    final controller = await _ensureStarted();
    final result = await controller.callAsyncJavaScript(functionBody: functionBody, arguments: arguments);
    if (result == null) {
      throw SourceException(tr.errWebViewNoResult);
    }
    if (result.error != null) {
      throw SourceException(tr.errJavaScript('${result.error}'));
    }
    // Script có thể trả về chuỗi JSON hoặc trả thẳng một object.
    final value = result.value;
    final decoded = value is String ? await decodeJsonInBackground(value) : value;
    if (decoded is! Map) {
      throw SourceException(tr.errInvalidData);
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> dispose() async {
    await _headless?.dispose();
    _headless = null;
    _controller = null;
    _currentUrl = null;
  }

  // ---------------------------------------------------------------------------

  Future<InAppWebViewController> _ensureStarted() async {
    await CacheMaintenance.webView();
    final existing = _controller;
    if (existing != null) return existing;

    final created = Completer<InAppWebViewController>();
    final headless = HeadlessInAppWebView(
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        domStorageEnabled: true,
        // Không chặn ảnh: có trang dùng onerror đổi src ảnh bìa khi tải lỗi.
        mediaPlaybackRequiresUserGesture: true,
        // WebView ngầm không có người xem: không mở cửa sổ mới.
        javaScriptCanOpenWindowsAutomatically: false,
        supportMultipleWindows: false,
        // Chỉ có hiệu lực trên iOS/macOS; Android chặn bằng script (xem AdBlock).
        contentBlockers: AdBlock.contentBlockers(_extraBlockedHosts),
      ),
      initialUserScripts: UnmodifiableListView(AdBlock.userScripts(_extraBlockedHosts)),
      onWebViewCreated: (controller) {
        if (!created.isCompleted) created.complete(controller);
      },
      onLoadStop: (controller, url) => _finishLoad(),
      onReceivedError: (controller, request, error) {
        if (!_isMainFrame(request)) return;
        // Báo lỗi ngay (trước onLoadStop của trang lỗi); câu chữ được tinh
        // chỉnh ở _awaitLoad.
        final friendly = WebLoadError.fromResourceError(error);
        if (friendly != null) _finishLoad(_LoadFailure(friendly));
      },
      // Không xử lý thì Android đóng luôn cả ứng dụng khi renderer chết.
      onRenderProcessGone: (controller, detail) => _onCrashed(),
      onWebContentProcessDidTerminate: (controller) => _onCrashed(),
      onReceivedHttpError: (controller, request, response) {
        // Chỉ ghi lại mã lỗi: trang xác minh Cloudflare cũng trả về 403,
        // phải chờ xem nó có tự qua không rồi mới báo lỗi.
        if (_isMainFrame(request)) _mainFrameStatus = response.statusCode ?? 0;
      },
    );
    _headless = headless;
    await headless.run();
    return _controller = await created.future;
  }

  /// Lỗi của chính trang đang mở (không phải ảnh, script... trong trang).
  bool _isMainFrame(WebResourceRequest request) {
    final flag = request.isForMainFrame;
    if (flag != null) return flag;
    return request.url.toString() == _loadingUrl;
  }

  /// Renderer chết: WebView này không dùng được nữa. Báo lỗi cho yêu cầu đang
  /// chạy và bỏ WebView; yêu cầu sau sẽ tạo WebView mới.
  void _onCrashed() {
    final dead = _headless;
    _headless = null;
    _controller = null;
    _currentUrl = null;
    _finishLoad(SourceException(WebLoadError.crashed.summary));
    unawaited(dead?.dispose());
  }

  void _finishLoad([Object? error]) {
    final c = _pageLoad;
    if (c == null || c.isCompleted) return;
    error == null ? c.complete() : c.completeError(error);
  }
}

/// Lỗi mạng của trang chính, chờ được diễn đạt lại trong [WebViewEngine._awaitLoad].
class _LoadFailure implements Exception {
  const _LoadFailure(this.error);
  final WebLoadError error;

  @override
  String toString() => error.summary;
}
