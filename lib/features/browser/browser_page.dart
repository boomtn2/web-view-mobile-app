import 'dart:async';
import 'dart:collection';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/webview/ad_block.dart';
import '../../core/webview/web_error.dart';
import '../../core/webview/webview_engine.dart';
import '../../core/widgets/paper/paper.dart';
import '../../l10n/l10n.dart';
import 'google_sign_in.dart';

/// Trình duyệt hiển thị để người dùng tự đăng nhập hoặc xác minh Cloudflare.
/// Cookie dùng chung với WebView ngầm của [WebViewEngine].
///
/// Không đặt user agent riêng: cookie xác minh của Cloudflare gắn với user
/// agent, phải giống WebView ngầm thì mới dùng lại được.
///
/// Hiệu năng: widget WebView được tạo một lần và giữ nguyên (xem [_webView]),
/// tiến trình tải cập nhật qua [ValueNotifier], nên các thay đổi trạng thái
/// không dựng lại WebView.
class BrowserPage extends StatefulWidget {
  const BrowserPage({super.key, required this.url, required this.title, this.hint});

  final String url;
  final String title;
  final String? hint;

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  static const _slowAfter = Duration(seconds: 8);
  static final _challengeTitle = RegExp(
    r'Just a moment|Attention Required|Checking your browser|請稍候|请稍候',
    caseSensitive: false,
  );
  static const _webSchemes = {'http', 'https', 'about', 'data', 'blob', 'javascript', 'file'};

  InAppWebViewController? _controller;
  final _progress = ValueNotifier<double>(0);
  Timer? _slowTimer;

  late Widget _webView = _createWebView(widget.url);
  int _generation = 0;

  bool _loading = true;
  bool _slow = false;
  String? _pageTitle;
  WebUri? _url;
  String? _requestedUrl;
  bool _canBack = false;
  bool _canForward = false;

  /// Lỗi mạng: trang không có nội dung, phủ màn hình lỗi lên WebView.
  WebLoadError? _error;

  /// Renderer đã chết: phải tạo WebView mới, không reload được.
  bool _dead = false;

  /// Lỗi HTTP: trang vẫn có nội dung do máy chủ trả về, chỉ hiện dải báo.
  WebLoadError? _httpError;
  bool _challenge = false;
  late bool _showHint = widget.hint != null;

  bool _adBlock = true;
  int _blockedOnPage = 0;
  int _blockedNav = 0;
  int get _blocked => _blockedOnPage + _blockedNav;

  @override
  void dispose() {
    _slowTimer?.cancel();
    _progress.dispose();
    super.dispose();
  }

  // --------------------------------------------------------------------------
  // WebView

  /// Cài đặt của WebView hiện tại; giữ lại để đổi user agent mà không đụng tới
  /// các cài đặt khác.
  late InAppWebViewSettings _settings;

  /// User agent mặc định của WebView (lấy khi cần lần đầu).
  String? _defaultUa;

  /// Đang dùng user agent trình duyệt cho trang đăng nhập Google.
  bool _googleUa = false;

  Widget _createWebView(String url) => InAppWebView(
    key: ValueKey(_generation),
    initialUrlRequest: URLRequest(url: WebUri(url)),
    initialSettings: _settings = InAppWebViewSettings(
      javaScriptEnabled: true,
      domStorageEnabled: true,
      // Không tự phát video/âm thanh (quảng cáo video), tiết kiệm pin và mạng.
      mediaPlaybackRequiresUserGesture: true,
      // Chặn cửa sổ bật lên không do người dùng bấm; cửa sổ do người dùng bấm
      // thì đi qua onCreateWindow để mở ngay trong trang này.
      javaScriptCanOpenWindowsAutomatically: false,
      supportMultipleWindows: true,
      allowsBackForwardNavigationGestures: true,
      contentBlockers: _adBlock ? AdBlock.contentBlockers() : const [],
      // Không gửi X-Requested-With (tên gói app): Google dùng nó để nhận ra WebView.
      requestedWithHeaderOriginAllowList: const {},
    ),
    initialUserScripts: UnmodifiableListView(_adBlock ? AdBlock.userScripts() : const <UserScript>[]),
    onWebViewCreated: (c) => _controller = c,
    onLoadStart: _onLoadStart,
    onProgressChanged: (_, p) => _progress.value = p / 100,
    onLoadStop: (c, url) => _onLoadStop(c),
    onTitleChanged: (_, title) => _onTitle(title),
    onUpdateVisitedHistory: (c, url, _) => _refreshNav(c, url),
    shouldOverrideUrlLoading: _shouldOverrideUrlLoading,
    onCreateWindow: _onCreateWindow,
    onReceivedError: _onReceivedError,
    onReceivedHttpError: _onReceivedHttpError,
    onRenderProcessGone: (_, _) => _onCrashed(),
    onWebContentProcessDidTerminate: (_) => _onCrashed(),
  );

  void _onLoadStart(InAppWebViewController c, WebUri? url) {
    _requestedUrl = url?.toString();
    _progress.value = 0.05;
    _slowTimer?.cancel();
    _slowTimer = Timer(_slowAfter, () {
      if (mounted && _loading && _progress.value < 0.8) setState(() => _slow = true);
    });
    setState(() {
      _loading = true;
      _slow = false;
      _url = url ?? _url;
      _error = null;
      _httpError = null;
      _challenge = false;
      _blockedOnPage = 0;
      _blockedNav = 0;
    });
  }

  Future<void> _onLoadStop(InAppWebViewController c) async {
    _slowTimer?.cancel();
    _progress.value = 1;
    final blocked = _adBlock ? await AdBlock.blockedCount(c) : 0;
    final title = await c.getTitle();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _slow = false;
      _blockedOnPage = blocked;
    });
    _onTitle(title);
    await _refreshNav(c, null);
  }

  void _onTitle(String? title) {
    if (!mounted) return;
    final challenge = title != null && _challengeTitle.hasMatch(title);
    setState(() {
      _pageTitle = title;
      _challenge = challenge;
      // Trang xác minh Cloudflare trả về 403/503: không phải lỗi thật.
      if (challenge) _httpError = null;
    });
  }

  Future<void> _refreshNav(InAppWebViewController c, WebUri? url) async {
    final back = await c.canGoBack();
    final forward = await c.canGoForward();
    if (!mounted) return;
    setState(() {
      _canBack = back;
      _canForward = forward;
      if (url != null) _url = url;
    });
  }

  Future<NavigationActionPolicy> _shouldOverrideUrlLoading(InAppWebViewController c, NavigationAction action) async {
    final url = action.request.url;
    if (url == null) return NavigationActionPolicy.ALLOW;
    final scheme = url.scheme.toLowerCase();

    // intent://, market://, tel:... : trang muốn mở ứng dụng khác, thường là
    // quảng cáo chuyển sang cửa hàng ứng dụng.
    if (!_webSchemes.contains(scheme)) {
      _notify(context.l10n.blockedAppLaunch(scheme));
      return NavigationActionPolicy.CANCEL;
    }
    if (_adBlock && action.isForMainFrame && AdBlock.isAdUrl(url)) {
      _countBlockedNav();
      _notify(context.l10n.blockedAdRedirect);
      return NavigationActionPolicy.CANCEL;
    }
    // Vào/ra trang đăng nhập Google: đổi user agent rồi tải lại bằng user agent
    // mới (yêu cầu đang chờ đã mang user agent cũ). Chỉ tải lại được GET.
    if (action.isForMainFrame && await _switchUserAgent(c, url)) {
      final method = action.request.method?.toUpperCase() ?? 'GET';
      if (method == 'GET') {
        unawaited(c.loadUrl(urlRequest: URLRequest(url: url)));
        return NavigationActionPolicy.CANCEL;
      }
    }
    return NavigationActionPolicy.ALLOW;
  }

  /// Dùng user agent trình duyệt trên trang Google, mặc định ở trang khác.
  /// Trả về true nếu vừa đổi.
  Future<bool> _switchUserAgent(InAppWebViewController c, Uri url) async {
    final google = GoogleSignIn.isAuthPage(url);
    if (google == _googleUa) return false;
    final base = _defaultUa ??= await InAppWebViewController.getDefaultUserAgent();
    if (base.isEmpty) return false;
    _googleUa = google;
    _settings.userAgent = google ? GoogleSignIn.userAgent(base) : base;
    await c.setSettings(settings: _settings);
    return true;
  }

  /// Trang mở cửa sổ mới (target=_blank, window.open sau khi bấm): mở ngay
  /// trong trang này. Không có địa chỉ hoặc là quảng cáo thì chặn.
  Future<bool> _onCreateWindow(InAppWebViewController c, CreateWindowAction action) async {
    final url = action.request.url;
    final isWeb = url != null && (url.scheme == 'http' || url.scheme == 'https');
    if (!isWeb || (_adBlock && AdBlock.isAdUrl(url))) {
      if (_adBlock) _countBlockedNav();
      _notify(context.l10n.blockedPopup);
      return false;
    }
    await _switchUserAgent(c, url);
    await c.loadUrl(urlRequest: URLRequest(url: url));
    return false;
  }

  Future<void> _onReceivedError(InAppWebViewController c, WebResourceRequest request, WebResourceError error) async {
    if (!_isMainFrame(request)) return;
    var friendly = WebLoadError.fromResourceError(error);
    if (friendly == null) return;
    _slowTimer?.cancel();
    setState(() {
      _error = friendly;
      _loading = false;
      _slow = false;
    });
    // Phân biệt "mất mạng" với "sai tên miền" rồi cập nhật lời báo.
    final refined = await friendly.resolveOffline();
    if (mounted && identical(_error, friendly) && !identical(refined, friendly)) {
      setState(() => _error = refined);
    }
  }

  void _onReceivedHttpError(InAppWebViewController c, WebResourceRequest request, WebResourceResponse response) {
    if (!_isMainFrame(request) || _challenge) return;
    final code = response.statusCode ?? 0;
    if (code < 400) return;
    setState(() => _httpError = WebLoadError.http(code, response.reasonPhrase));
  }

  void _onCrashed() {
    _slowTimer?.cancel();
    _controller = null;
    if (!mounted) return;
    setState(() {
      _dead = true;
      _error = WebLoadError.crashed;
      _loading = false;
      _slow = false;
    });
  }

  bool _isMainFrame(WebResourceRequest request) =>
      request.isForMainFrame ?? request.url.toString() == (_requestedUrl ?? _url?.toString());

  // --------------------------------------------------------------------------
  // Hành động

  void _retry() {
    final url = _requestedUrl ?? _url?.toString() ?? widget.url;
    final c = _controller;
    if (_dead || c == null) {
      // Renderer đã chết: tạo WebView mới hoàn toàn.
      setState(() {
        _dead = false;
        _error = null;
        _generation++;
        _googleUa = false;
        _webView = _createWebView(url);
      });
      return;
    }
    setState(() => _error = null);
    c.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  void _stop() {
    _controller?.stopLoading();
    _slowTimer?.cancel();
    _progress.value = 1;
    setState(() {
      _loading = false;
      _slow = false;
    });
  }

  Future<void> _back() async {
    final c = _controller;
    if (c != null && await c.canGoBack()) {
      setState(() => _error = null);
      await c.goBack();
    }
  }

  Future<void> _forward() async {
    final c = _controller;
    if (c != null && await c.canGoForward()) {
      setState(() => _error = null);
      await c.goForward();
    }
  }

  Future<void> _setAdBlock(bool on) async {
    setState(() => _adBlock = on);
    final c = _controller;
    if (c == null) return;
    await c.removeUserScriptsByGroupName(groupName: AdBlock.groupName);
    if (on) await c.addUserScripts(userScripts: AdBlock.userScripts());
    final settings = await c.getSettings();
    if (settings != null) {
      settings.contentBlockers = on ? AdBlock.contentBlockers() : [];
      await c.setSettings(settings: settings);
    }
    await c.reload();
    if (!mounted) return;
    _notify(on ? context.l10n.adBlockOnReload : context.l10n.adBlockOffReload);
  }

  void _countBlockedNav() {
    if (mounted) setState(() => _blockedNav++);
  }

  String? _lastNotice;
  DateTime _lastNoticeAt = DateTime(0);

  /// Thông báo ngắn; cùng một nội dung chỉ báo một lần trong 4 giây.
  void _notify(String text) {
    if (!mounted) return;
    final now = DateTime.now();
    if (text == _lastNotice && now.difference(_lastNoticeAt) < const Duration(seconds: 4)) return;
    _lastNotice = text;
    _lastNoticeAt = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _showAdBlockSheet() async {
    final c = _controller;
    if (c != null && _adBlock) {
      final n = await AdBlock.blockedCount(c);
      if (mounted) setState(() => _blockedOnPage = n);
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _AdBlockSheet(
        enabled: _adBlock,
        blocked: _blocked,
        host: _url?.host,
        onChanged: (v) {
          Navigator.pop(sheetContext);
          _setAdBlock(v);
        },
      ),
    );
  }

  void _done() {
    // Cookie vừa đổi (đăng nhập/xác minh): lần sau WebView ngầm tải lại trang.
    context.read<WebViewEngine>().invalidate();
    context.pop(true);
  }

  Future<void> _onBack(bool didPop) async {
    if (didPop) return;
    final c = _controller;
    if (_error == null && c != null && await c.canGoBack()) {
      await c.goBack();
      return;
    }
    if (mounted) context.pop(false);
  }

  // --------------------------------------------------------------------------
  // Giao diện

  @override
  Widget build(BuildContext context) {
    final url = _url;
    final error = _error;
    final httpError = _httpError;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _onBack(didPop),
      child: Scaffold(
        appBar: PaperAppBar(
          title: _TitleBlock(
            // Khi lỗi, tiêu đề là của trang lỗi hệ thống ("Webpage not available").
            title: error == null && (_pageTitle?.trim().isNotEmpty ?? false) ? _pageTitle! : widget.title,
            url: url,
          ),
          actions: [TextButton(onPressed: _done, child: Text(context.l10n.done))],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: ValueListenableBuilder<double>(
              valueListenable: _progress,
              builder: (context, p, _) => AnimatedOpacity(
                opacity: _loading && error == null ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: LinearProgressIndicator(
                  value: p,
                  minHeight: 3,
                  color: Paper.cinnabar,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
          ),
        ),
        body: Column(
          children: [
            if (_showHint)
              _Banner(
                icon: Icons.info_outline_rounded,
                tone: _Tone.info,
                text: widget.hint!,
                onClose: () => setState(() => _showHint = false),
              ),
            if (_challenge && error == null)
              _Banner(
                icon: Icons.verified_user_outlined,
                tone: _Tone.info,
                title: context.l10n.verifyingTitle,
                text: context.l10n.verifyingText,
              ),
            if (httpError != null && error == null)
              _Banner(
                icon: httpError.icon,
                tone: _Tone.warning,
                title: httpError.title,
                text: httpError.message,
                actionLabel: context.l10n.retry,
                onAction: _retry,
                onClose: () => setState(() => _httpError = null),
              ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Giữ nguyên một instance: setState của trang không dựng lại WebView.
                  _webView,
                  if (error != null)
                    _ErrorOverlay(
                      error: error,
                      onRetry: error.canRetry ? _retry : null,
                      onBack: _canBack && !_dead ? _back : null,
                    ),
                  if (_slow && error == null)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: _SlowNotice(onStop: _stop, onDismiss: () => setState(() => _slow = false)),
                    ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: _BottomBar(
          canBack: _canBack && !_dead,
          canForward: _canForward && !_dead,
          loading: _loading,
          adBlock: _adBlock,
          blocked: _blocked,
          onBack: _back,
          onForward: _forward,
          onReload: _retry,
          onStop: _stop,
          onAdBlock: _showAdBlockSheet,
        ),
      ),
    );
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.title, required this.url});

  final String title;
  final WebUri? url;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final host = url?.host ?? '';
    final secure = url?.scheme == 'https';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (host.isNotEmpty)
          GestureDetector(
            onLongPress: () {
              Clipboard.setData(ClipboardData(text: url.toString()));
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(context.l10n.copiedPageUrl), duration: Duration(seconds: 2)));
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  secure ? Icons.lock_outline_rounded : Icons.lock_open_rounded,
                  size: 12,
                  color: secure ? Paper.inkFaint : Paper.cinnabar,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    secure ? host : '$host · ${context.l10n.notSecure}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: secure ? Paper.inkFaint : Paper.cinnabar),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

enum _Tone { info, warning }

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.tone,
    required this.text,
    this.title,
    this.actionLabel,
    this.onAction,
    this.onClose,
  });

  final IconData icon;
  final _Tone tone;
  final String? title;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final accent = tone == _Tone.warning ? Paper.cinnabarDeep : Paper.jadeEdge;
    final title = this.title;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Paper.pageDeep,
          border: Border(
            left: BorderSide(color: accent, width: 4),
            bottom: const BorderSide(color: Paper.edge),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 20, color: accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Paper.ink),
                    ),
                  Text(text, style: const TextStyle(fontSize: 13, color: Paper.inkSoft)),
                  if (actionLabel != null && onAction != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
                        onPressed: onAction,
                        child: Text(actionLabel!),
                      ),
                    ),
                ],
              ),
            ),
            if (onClose != null)
              IconButton(
                tooltip: context.l10n.hide,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: onClose,
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorOverlay extends StatelessWidget {
  const _ErrorOverlay({required this.error, this.onRetry, this.onBack});

  final WebLoadError error;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final detail = error.detail;
    return ColoredBox(
      color: Paper.page,
      child: Semantics(
        liveRegion: true,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PaperSurface(
                  style: PaperStyle.sunken,
                  seed: error.icon.codePoint,
                  radius: 6,
                  child: SizedBox.square(dimension: 72, child: Icon(error.icon, size: 36, color: Paper.cinnabarDeep)),
                ),
                const SizedBox(height: 18),
                Text(
                  error.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Paper.ink),
                ),
                const SizedBox(height: 8),
                Text(
                  error.message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14.5, height: 1.45, color: Paper.inkSoft),
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    if (onRetry != null)
                      PaperButton(
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(context.l10n.retry),
                        onPressed: onRetry,
                      ),
                    if (onBack != null)
                      PaperButton.plain(
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: Text(context.l10n.previousPage),
                        onPressed: onBack,
                      ),
                  ],
                ),
                if (detail != null) ...[
                  const SizedBox(height: 20),
                  SelectableText(
                    context.l10n.errorCode(detail),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, color: Paper.inkFaint),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlowNotice extends StatelessWidget {
  const _SlowNotice({required this.onStop, required this.onDismiss});

  final VoidCallback onStop;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Material(
        color: Paper.ink,
        elevation: 4,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          child: Row(
            children: [
              const Icon(Icons.network_check_rounded, size: 18, color: Paper.core),
              const SizedBox(width: 10),
              Expanded(
                child: Text(context.l10n.slowLoading, style: const TextStyle(color: Paper.core, fontSize: 13)),
              ),
              TextButton(
                onPressed: onStop,
                style: TextButton.styleFrom(foregroundColor: Paper.gold),
                child: Text(context.l10n.stop),
              ),
              TextButton(
                onPressed: onDismiss,
                style: TextButton.styleFrom(foregroundColor: Paper.core),
                child: Text(context.l10n.keepWaiting),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.canBack,
    required this.canForward,
    required this.loading,
    required this.adBlock,
    required this.blocked,
    required this.onBack,
    required this.onForward,
    required this.onReload,
    required this.onStop,
    required this.onAdBlock,
  });

  final bool canBack;
  final bool canForward;
  final bool loading;
  final bool adBlock;
  final int blocked;
  final VoidCallback onBack;
  final VoidCallback onForward;
  final VoidCallback onReload;
  final VoidCallback onStop;
  final VoidCallback onAdBlock;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Paper.pageLight,
        border: Border(top: BorderSide(color: Paper.edge)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(
                tooltip: context.l10n.previousPage,
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: canBack ? onBack : null,
              ),
              IconButton(
                tooltip: context.l10n.nextPage,
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: canForward ? onForward : null,
              ),
              loading
                  ? IconButton(
                      tooltip: context.l10n.stopLoading,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: onStop,
                    )
                  : IconButton(
                      tooltip: context.l10n.reload,
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed: onReload,
                    ),
              IconButton(
                tooltip: adBlock ? context.l10n.adBlockTooltipOn(blocked) : context.l10n.adBlockTooltipOff,
                onPressed: onAdBlock,
                icon: Badge(
                  isLabelVisible: adBlock && blocked > 0,
                  backgroundColor: Paper.jadeEdge,
                  label: Text(blocked > 99 ? '99+' : '$blocked'),
                  child: Icon(
                    adBlock ? Icons.shield_rounded : Icons.shield_outlined,
                    color: adBlock ? Paper.jadeEdge : Paper.inkFaint,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdBlockSheet extends StatelessWidget {
  const _AdBlockSheet({required this.enabled, required this.blocked, required this.host, required this.onChanged});

  final bool enabled;
  final int blocked;
  final String? host;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final where = host == null || host!.isEmpty ? context.l10n.thisPage : host!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(enabled ? Icons.shield_rounded : Icons.shield_outlined, color: Paper.jadeEdge, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    enabled
                        ? (blocked > 0 ? context.l10n.adBlockedCount(blocked) : context.l10n.adNoneDetected)
                        : context.l10n.adBlockIsOff,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Paper.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              enabled ? context.l10n.adBlockOnDetail(where) : context.l10n.adBlockOffDetail(where),
              style: const TextStyle(fontSize: 13.5, color: Paper.inkSoft),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: enabled,
              onChanged: onChanged,
              title: Text(context.l10n.adBlock),
              subtitle: Text(context.l10n.adBlockSubtitle),
            ),
          ],
        ),
      ),
    );
  }
}
