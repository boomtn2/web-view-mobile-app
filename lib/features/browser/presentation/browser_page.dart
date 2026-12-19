import 'dart:async';
import 'dart:collection';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/webview/ad_block.dart';
import '../../../core/webview/web_error.dart';
import '../../../core/webview/webview_engine.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';
import '../../comic/data/comic_translator.dart';
import '../../comic/domain/comic_text.dart';
import '../../comic/presentation/comic_translate_cubit.dart';
import '../../comic/presentation/comic_view.dart';
import '../../comic/presentation/web_comic_overlay.dart';
import '../../reader/presentation/reader_settings_cubit.dart';
import '../../source/domain/book.dart';
import '../../source/domain/novel_source.dart';
import '../../source/domain/plugin_repository.dart';
import '../../translate/data/mirai_translator.dart';
import '../domain/google_sign_in.dart';
import 'browser_widgets.dart';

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
    _comicSub?.cancel();
    _comicRescan?.cancel();
    _comic?.close();
    super.dispose();
  }

  // --------------------------------------------------------------------------
  // Dịch truyện tranh trên trang

  ComicTranslateCubit? _comic;
  StreamSubscription<ComicTranslateState>? _comicSub;
  bool _comicOn = false;

  /// Trang tải thêm ảnh khi cuộn (lười tải / cuộn vô tận): dịch xong thì xem lại
  /// có ảnh mới không để dịch tiếp.
  Timer? _comicRescan;

  /// URL ảnh → id các thẻ <img> mang ảnh đó; trang đã phủ (để chỉ phủ lại trang vừa đổi).
  final _comicIds = <String, List<String>>{};
  final _comicApplied = <String, ComicPageText>{};

  Future<void> _toggleComic() async {
    final c = _controller;
    if (c == null) return;
    if (_comicOn) return _stopComic(c);
    final overlay = WebComicOverlay(c);
    final found = await overlay.collect();
    if (!mounted) return;
    if (found.images.isEmpty) return _notify(context.l10n.comicNoImages);
    final settings = context.read<ReaderSettingsCubit>();
    final cubit = _comic ??= ComicTranslateCubit(
      ComicTranslator.instance,
      api: () => settings.state.translateEngine.api,
    );
    _comicIds.clear();
    _comicApplied.clear();
    await _comicSub?.cancel();
    _comicSub = cubit.stream.listen((s) => _applyComic(overlay, s));
    setState(() => _comicOn = true);
    _translateComic(found.images, found.lang);
    _comicRescan?.cancel();
    _comicRescan = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!_comicOn || cubit.state.running || cubit.state.error != null) return;
      final more = await overlay.collect();
      if (mounted && _comicOn && more.images.any((i) => !(_comicIds[i.url]?.contains(i.id) ?? false))) {
        _translateComic(more.images, more.lang);
      }
    });
  }

  /// Dịch các ảnh [images] (ảnh đã dịch thì lấy lại từ bộ đệm, không dịch lại).
  void _translateComic(List<WebComicImage> images, String lang) {
    final cubit = _comic;
    if (cubit == null) return;
    for (final img in images) {
      final ids = _comicIds.putIfAbsent(img.url, () => []);
      if (!ids.contains(img.id)) {
        ids.add(img.id);
        _comicApplied.remove(img.url); // thẻ mới mang ảnh cũ: phủ lại
      }
    }
    final pageUrl = _url?.toString() ?? widget.url;
    unawaited(
      cubit.translate(
        ChapterContent(
          url: pageUrl,
          bookTitle: _url?.host ?? '',
          title: _pageTitle ?? '',
          paragraphs: const [],
          images: _comicIds.keys.toList(),
        ),
        _comicLanguage(lang, pageUrl),
        book: _url?.host,
      ),
    );
  }

  /// Ngôn ngữ chữ trên ảnh: theo `<html lang>`, không có thì theo plugin của
  /// trang (nếu có), mặc định tiếng Trung (phần lớn truyện tranh raw).
  String _comicLanguage(String htmlLang, String pageUrl) {
    final l = htmlLang.toLowerCase();
    for (final code in const ['zh', 'ja', 'ko', 'en']) {
      if (l.startsWith(code)) return code;
    }
    final source = context.read<PluginRepository>().sourceForUrl(pageUrl);
    return source is MissingSource ? 'zh' : source.languageOf(pageUrl);
  }

  void _applyComic(WebComicOverlay overlay, ComicTranslateState s) {
    if (!_comicOn) return;
    unawaited(overlay.setHidden(s.showOriginal));
    for (final e in s.pages.entries) {
      if (identical(_comicApplied[e.key], e.value)) continue;
      _comicApplied[e.key] = e.value;
      for (final id in _comicIds[e.key] ?? const <String>[]) {
        unawaited(overlay.apply(id, e.value));
      }
    }
  }

  Future<void> _stopComic(InAppWebViewController? c) async {
    _comicRescan?.cancel();
    _comic?.reset();
    await _comicSub?.cancel();
    _comicSub = null;
    if (mounted) setState(() => _comicOn = false);
    if (c != null) await WebComicOverlay(c).clear();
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
    // Sang trang khác: lớp phủ cũ mất theo trang, bấm Dịch lại để dịch trang mới.
    if (_comicOn) unawaited(_stopComic(null));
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
    final friendly = WebLoadError.fromResourceError(error);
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
      builder: (sheetContext) => AdBlockSheet(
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
          title: BrowserTitleBlock(
            // Khi lỗi, tiêu đề là của trang lỗi hệ thống ("Webpage not available").
            title: error == null && (_pageTitle?.trim().isNotEmpty ?? false) ? _pageTitle! : widget.title,
            url: url,
          ),
          actions: [
            IconButton(
              tooltip: _comicOn ? context.l10n.translateOff : context.l10n.comicTranslatePage,
              isSelected: _comicOn,
              icon: const Icon(Icons.translate),
              onPressed: _toggleComic,
            ),
            TextButton(onPressed: _done, child: Text(context.l10n.done)),
          ],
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
                  color: context.paper.cinnabar,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
          ),
        ),
        body: Column(
          children: [
            if (_showHint)
              BrowserBanner(
                icon: Icons.info_outline_rounded,
                tone: BannerTone.info,
                text: widget.hint!,
                onClose: () => setState(() => _showHint = false),
              ),
            if (_challenge && error == null)
              BrowserBanner(
                icon: Icons.verified_user_outlined,
                tone: BannerTone.info,
                title: context.l10n.verifyingTitle,
                text: context.l10n.verifyingText,
              ),
            if (httpError != null && error == null)
              BrowserBanner(
                icon: httpError.icon,
                tone: BannerTone.warning,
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
                    BrowserErrorOverlay(
                      error: error,
                      onRetry: error.canRetry ? _retry : null,
                      onBack: _canBack && !_dead ? _back : null,
                    ),
                  if (_comic case final comic?)
                    BlocProvider.value(
                      value: comic,
                      child: ComicTranslateStatus(
                        onRetry: () async {
                          await _stopComic(_controller);
                          await _toggleComic();
                        },
                        onTurnOff: () => _stopComic(_controller),
                      ),
                    ),
                  if (_slow && error == null)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: BrowserSlowNotice(onStop: _stop, onDismiss: () => setState(() => _slow = false)),
                    ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: BrowserBottomBar(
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
