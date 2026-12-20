import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/webview/webview_engine.dart';
import '../../../l10n/l10n.dart';
import '../domain/book.dart';
import '../domain/novel_source.dart';
import '../domain/plugin.dart';

/// Nguồn truyện chạy theo một plugin: mở trang trong WebView ngầm rồi chạy
/// script của plugin để đọc dữ liệu. Mọi trang web dùng chung luồng xử lý này;
/// khác biệt giữa các trang nằm hết trong script.
class PluginSource extends NovelSource {
  PluginSource(this.plugin, this._engine);

  final LoadedPlugin plugin;
  final WebViewEngine _engine;
  final _chapterGap = ChapterGap();

  PluginManifest get _m => plugin.manifest;

  @override
  String get id => _m.id;
  @override
  String get name => _m.name;
  @override
  String get baseUrl => _m.baseUrl;
  @override
  String get language => _m.language;
  @override
  Map<String, String> get categories => _m.categories;
  @override
  String? get loginUrl => _m.loginUrl;
  @override
  String get searchHint => _m.searchHint ?? super.searchHint;
  @override
  bool get audio => _m.audio;
  @override
  SearchFilters? get searchFilters => _m.searchFilters;
  @override
  LinkKind linkKind(String url) => _m.links.kindOf(url);
  @override
  bool ownsHost(String host) => _m.ownsHost(host);

  bool _has(String role) => plugin.scripts.containsKey(role);

  /// Chạy script [role] trên trang đang mở. Script nhận sẵn [jsCommon] và `lib`.
  Future<Map<String, dynamic>> _run(String role, [Map<String, dynamic> args = const {}]) {
    final code = plugin.scripts[role];
    if (code == null) throw SourceException(tr.errPluginMissingScript(name, role));
    final lib = plugin.scripts[ScriptRole.lib] ?? '';
    return _engine.eval('$jsCommon\n$lib\n$code', args);
  }

  /// Mở [url] trong WebView ngầm, chép cookie đăng nhập trước (nếu plugin cần).
  Future<void> _open(String url, {bool force = false}) async {
    await _syncLoginCookies();
    await _engine.open(url, force: force);
  }

  /// Trang đăng nhập ở tên miền khác (WikiCV đăng nhập qua forum.dichtienghoa.com):
  /// lấy cookie phiên ở trang đó, giải mã URL (`s%3A...` → `s:...`), đặt trong dấu nháy kép
  /// (`"s:..."`, giống cookie wikicv.org tạo khi đăng nhập bằng trình duyệt) rồi đặt cho [baseUrl].
  /// Cookie HttpOnly nên phải đọc qua [CookieManager], script trong trang không đọc được.
  Future<void> _syncLoginCookies() async {
    final login = _m.loginCookies;
    if (login == null) return;
    try {
      final cookies = CookieManager.instance();
      final target = WebUri('$baseUrl/');
      final source = await cookies.getCookies(url: WebUri(login.from));
      for (final name in login.names) {
        final c = source.where((c) => c.name == name).firstOrNull;
        final raw = c?.value?.toString();
        if (raw == null || raw.isEmpty) continue;
        final value = '"${_decode(raw)}"';
        final current = await cookies.getCookie(url: target, name: name);
        if (current?.value?.toString() == value) continue;
        await cookies.setCookie(
          url: target,
          name: name,
          value: value,
          path: '/',
          expiresDate: c?.expiresDate,
          isSecure: target.scheme == 'https',
          isHttpOnly: true,
          sameSite: HTTPCookieSameSitePolicy.LAX,
        );
        _engine.invalidate();
      }
    } catch (e) {
      debugPrint('Không chép được cookie đăng nhập cho $name: $e');
    }
  }

  static String _decode(String v) {
    // Bỏ nháy kép nếu trang nguồn đã đặt sẵn.
    if (v.length >= 2 && v.startsWith('"') && v.endsWith('"')) v = v.substring(1, v.length - 1);
    try {
      return Uri.decodeComponent(v);
    } on ArgumentError {
      return v;
    }
  }

  Never _login(String fallbackUrl) => throw LoginRequiredException(loginUrl ?? fallbackUrl);

  Future<BookListPage> _readBookList(String url) async {
    final json = await _run(ScriptRole.bookList);
    final page = BookListPage.fromJson(json);
    if (page.isEmpty && json['loginRequired'] == true) _login(url);
    return page;
  }

  @override
  Future<BookListPage> fetchBookList(String url) => _engine.serial(() async {
    await _open(url, force: true);
    return _readBookList(url);
  });

  @override
  Future<BookListPage> search(String query) {
    final q = query.trim();
    final template = _m.searchUrl;
    if (template != null) {
      return fetchBookList(template.replaceAll('{query}', Uri.encodeQueryComponent(q)));
    }
    if (!_has(ScriptRole.search)) {
      return Future.error(SourceException(tr.errNoSearch(name)));
    }
    return _engine.serial(() async {
      await _open('$baseUrl/', force: true);
      final form = await _run(ScriptRole.search, {'query': q});
      if (form['ok'] != true) {
        throw SourceException(tr.errNoSearchBox(name));
      }
      final url = form['url'] as String?;
      if (url != null && url.isNotEmpty) {
        await _open(url, force: true);
      } else {
        await _engine.runAndWaitForNavigation(
          '$jsCommon\n${plugin.scripts[ScriptRole.lib] ?? ''}\n${plugin.scripts[ScriptRole.searchSubmit]}',
          {'query': q},
        );
      }
      return _readBookList(baseUrl);
    });
  }

  @override
  Future<BookDetail> fetchBook(String bookUrl) => _engine.serial(() async {
    await _open(bookUrl, force: true);
    final json = await _run(ScriptRole.bookDetail);
    if (json['loginRequired'] == true) _login(bookUrl);
    var detail = BookDetail.fromJson(json);

    // Mục lục nằm ở trang riêng (có thể chia nhiều trang).
    final tocUrl = json['tocUrl'] as String?;
    if (tocUrl != null && tocUrl.isNotEmpty && _has(ScriptRole.toc)) {
      final chapters = await _loadToc(tocUrl);
      if (chapters.isNotEmpty) {
        detail = detail.copyWith(
          index: ChapterIndex(chapters: chapters, pages: const []),
        );
      }
    }
    final chapters = detail.index.chapters;
    if (detail.firstChapterUrl == null && chapters.isNotEmpty) {
      detail = detail.copyWith(firstChapterUrl: chapters.first.url);
    }
    return detail;
  });

  Future<List<ChapterRef>> _loadToc(String tocUrl) async {
    final chapters = <ChapterRef>[];
    final seen = <String>{};
    String? url = tocUrl;
    for (var i = 0; url != null && i < _m.maxTocPages && seen.add(url); i++) {
      await _open(url, force: true);
      final json = await _run(ScriptRole.toc);
      chapters.addAll(ChapterIndex.fromJson(json).chapters);
      final next = json['nextPageUrl'] as String?;
      url = next == null || next.isEmpty ? null : next;
    }
    final unique = <String>{};
    return [
      for (final c in chapters)
        if (unique.add(c.url)) c,
    ];
  }

  @override
  Future<ChapterIndex> fetchChapterIndex(String bookUrl, IndexPage page) {
    if (!_has(ScriptRole.tocPage)) return super.fetchChapterIndex(bookUrl, page);
    return _engine.serial(() async {
      await _open(bookUrl);
      return ChapterIndex.fromJson(await _run(ScriptRole.tocPage, {'start': page.start, 'size': page.size}));
    });
  }

  /// Chương dài có thể chia nhiều trang: script trả `nextPageUrl` thì đi tiếp
  /// và nối nội dung. Nếu script trả `chapterKey` mà trang sau khác key (và
  /// không có `nextPageSameChapter`), trang đó thực ra là chương sau.
  @override
  Future<ChapterContent> fetchChapter(String chapterUrl) => _engine.serial(() async {
    // Tải trước, đọc và tải hàng loạt đều đi qua hàng đợi WebView này.
    final delay = _chapterGap.remaining;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    try {
      return await _readChapter(chapterUrl);
    } finally {
      _chapterGap.restart();
    }
  });

  Future<ChapterContent> _readChapter(String chapterUrl) async {
    await _open(chapterUrl, force: true);
    final first = await _run(ScriptRole.chapter);
    final key = first['chapterKey'] as String?;
    final paragraphs = _paragraphs(first);
    final images = _images(first, chapterUrl);
    final visited = <String>{chapterUrl};
    var page = first;
    var next = _url(first['nextUrl']);

    for (var i = 1; i < _m.maxChapterPages; i++) {
      final candidate = _url(page['nextPageUrl']);
      if (candidate == null || !visited.add(candidate)) break;
      final sure = page['nextPageSameChapter'] == true;
      await _open(candidate, force: true);
      final more = await _run(ScriptRole.chapter);
      final moreKey = more['chapterKey'] as String?;
      if (!sure && key != null && moreKey != null && moreKey != key) {
        next = _url(more['chapterUrl']) ?? candidate;
        break;
      }
      paragraphs.addAll(_paragraphs(more));
      for (final img in _images(more, candidate)) {
        if (!images.contains(img)) images.add(img);
      }
      page = more;
      next = _url(more['nextUrl']);
    }

    final audioUrl = _audioUrl(first['audioUrl'], chapterUrl);
    if (paragraphs.isEmpty && images.isEmpty && audioUrl == null) {
      if (first['loginRequired'] == true) _login(chapterUrl);
      throw SourceException(tr.errNoChapterContent);
    }
    return ChapterContent(
      url: chapterUrl,
      bookTitle: first['bookTitle'] as String? ?? '',
      title: first['title'] as String? ?? '',
      paragraphs: paragraphs,
      nextUrl: next,
      prevUrl: _url(first['prevUrl']),
      bookUrl: _url(first['bookUrl']),
      audioUrl: audioUrl,
      images: images,
    );
  }
}

/// Tính từ lúc tải xong, kể cả khi lỗi. Thời gian lưu ảnh cũng được tính vào khoảng nghỉ.
class ChapterGap {
  ChapterGap({Random? random, Stopwatch? clock}) : _random = random ?? Random(), _clock = clock ?? Stopwatch();

  final Random _random;
  final Stopwatch _clock;
  Duration _interval = Duration.zero;

  Duration get remaining {
    final left = _interval - _clock.elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  void restart() {
    _interval = Duration(milliseconds: 1000 + _random.nextInt(1001));
    _clock
      ..reset()
      ..start();
  }
}

/// Link âm thanh tuyệt đối (script có thể trả đường dẫn tương đối).
String? _audioUrl(Object? v, String pageUrl) {
  final s = _url(v);
  if (s == null) return null;
  final uri = Uri.tryParse(pageUrl)?.resolve(s.trim());
  return uri != null && (uri.isScheme('https') || uri.isScheme('http')) ? uri.toString() : null;
}

/// Ảnh trang truyện tranh: URL tuyệt đối, bỏ trùng và ảnh nhúng `data:`.
List<String> _images(Map<String, dynamic> json, String pageUrl) {
  final out = <String>[];
  for (final v in json['images'] as List? ?? const []) {
    final s = _url(v)?.trim();
    if (s == null) continue;
    final uri = Uri.tryParse(pageUrl)?.resolve(s);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) continue;
    final u = uri.toString();
    if (!out.contains(u)) out.add(u);
  }
  return out;
}

List<String> _paragraphs(Map<String, dynamic> json) => [
  for (final p in json['paragraphs'] as List? ?? const [])
    if ('$p'.trim().isNotEmpty) '$p',
];

String? _url(Object? v) => v is String && v.isNotEmpty ? v : null;
