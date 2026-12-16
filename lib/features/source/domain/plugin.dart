/// Mô tả một plugin nguồn truyện (`plugin.json`) và kho plugin (`index.json`).
///
/// Plugin không chứa code Dart: chỉ có thông tin trang web và các script
/// JavaScript chạy trong WebView ngầm. Xem `plugins/README.md`.
library;

import '../../../l10n/l10n.dart';
import 'novel_source.dart';

/// Phiên bản định dạng plugin mà app hiểu. Plugin có `api` lớn hơn sẽ bị từ chối.
const int pluginApiVersion = 1;

/// Các vai trò script mà app biết dùng.
abstract final class ScriptRole {
  static const lib = 'lib';
  static const bookList = 'bookList';
  static const search = 'search';
  static const searchSubmit = 'searchSubmit';
  static const bookDetail = 'bookDetail';
  static const toc = 'toc';
  static const tocPage = 'tocPage';
  static const chapter = 'chapter';

  static const all = {lib, bookList, search, searchSubmit, bookDetail, toc, tocPage, chapter};
  static const required = {bookList, bookDetail, chapter};
}

final RegExp _idRe = RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$');
final RegExp _fileRe = RegExp(r'^[A-Za-z0-9_-][A-Za-z0-9_.-]{0,99}\.js$');

String _str(Map<String, dynamic> j, String key, {bool required = false}) {
  final v = j[key];
  if (v == null || (v is String && v.trim().isEmpty)) {
    if (required) throw FormatException(tr.errPluginMissingKey(key));
    return '';
  }
  if (v is! String) throw FormatException(tr.errMustBeString(key));
  return v.trim();
}

int _int(Map<String, dynamic> j, String key, int fallback) {
  final v = j[key];
  if (v == null) return fallback;
  if (v is num) return v.toInt();
  throw FormatException(tr.errMustBeNumber(key));
}

String _httpUrl(String value, String key) {
  final uri = Uri.tryParse(value);
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty) {
    throw FormatException(tr.errNotHttpUrl(key, value));
  }
  return value;
}

/// Cookie lấy từ trang đăng nhập [from] (giá trị đã giải mã URL) để dùng cho
/// trang của plugin. Xem `loginCookies` trong plugins/README.md.
class LoginCookies {
  const LoginCookies({required this.from, required this.names});

  final String from;
  final List<String> names;
}

/// Một lựa chọn trong bộ lọc: [label] hiển thị, [value] gửi lên URL.
class FilterOption {
  const FilterOption(this.label, this.value);

  final String label;
  final String value;
}

/// Nhóm con của một bộ lọc (vd. các nhóm tag); [title] có thể rỗng.
class FilterSection {
  const FilterSection(this.title, this.options);

  final String title;
  final List<FilterOption> options;
}

/// Một tham số lọc trên URL tìm kiếm, vd. `genre=a&genre=b`.
class FilterGroup {
  const FilterGroup({
    required this.key,
    required this.title,
    required this.sections,
    this.single = false,
    this.excludeKey,
  });

  /// Tên tham số trên URL.
  final String key;
  final String title;
  final List<FilterSection> sections;

  /// Chỉ được chọn một giá trị (hoặc không chọn).
  final bool single;

  /// Tham số dùng cho giá trị bị loại trừ (vd. `ntag`); null nếu không hỗ trợ.
  final String? excludeKey;

  Iterable<FilterOption> get options => sections.expand((s) => s.options);
}

/// Bộ lọc tìm kiếm khai báo sẵn trong plugin (`searchFilters`): app tự dựng URL
/// từ lựa chọn của người dùng rồi tải trang bằng script `bookList`.
class SearchFilters {
  const SearchFilters({required this.url, required this.groups, this.queryKey});

  factory SearchFilters.fromJson(Map<String, dynamic> j) {
    final url = _httpUrl(_str(j, 'url', required: true), 'searchFilters.url');
    final query = _str(j, 'query');
    final groups = <FilterGroup>[];
    List<FilterOption> opts(Object? raw) => [
      if (raw is List)
        for (final o in raw)
          if (o is List && o.length >= 2 && o[0] is String && o[1] is String && '${o[1]}'.isNotEmpty)
            FilterOption((o[0] as String).trim(), o[1] as String),
    ];
    for (final g in (j['groups'] is List ? j['groups'] as List : const [])) {
      if (g is! Map) continue;
      final m = Map<String, dynamic>.from(g);
      final key = _str(m, 'key', required: true);
      final sections = <FilterSection>[
        if (m['options'] != null) FilterSection('', opts(m['options'])),
        if (m['sections'] is List)
          for (final s in m['sections'] as List)
            if (s is Map) FilterSection(_str(Map<String, dynamic>.from(s), 'title'), opts(s['options'])),
      ]..removeWhere((s) => s.options.isEmpty);
      if (sections.isEmpty) continue;
      final exclude = _str(m, 'exclude');
      groups.add(
        FilterGroup(
          key: key,
          title: _str(m, 'title').isEmpty ? key : _str(m, 'title'),
          sections: sections,
          single: m['single'] == true,
          excludeKey: exclude.isEmpty ? null : exclude,
        ),
      );
    }
    if (groups.isEmpty) throw FormatException(tr.errPluginMissingKey('searchFilters.groups'));
    return SearchFilters(url: url, groups: groups, queryKey: query.isEmpty ? null : query);
  }

  /// URL gốc, có thể đã kèm tham số cố định (vd. `?qs=1`).
  final String url;
  final List<FilterGroup> groups;

  /// Tham số chứa từ khoá; null nếu trang không tìm theo chữ.
  final String? queryKey;

  /// Dựng URL tìm kiếm. [include]/[exclude]: khoá nhóm → các giá trị đã chọn.
  /// Giá trị lặp lại thành nhiều tham số cùng tên, giữ thứ tự khai báo nhóm.
  String buildUrl({
    String query = '',
    Map<String, Set<String>> include = const {},
    Map<String, Set<String>> exclude = const {},
  }) {
    final base = Uri.parse(url);
    final params = <MapEntry<String, String>>[
      for (final e in base.queryParametersAll.entries)
        for (final v in e.value) MapEntry(e.key, v),
    ];
    void put(String key, String value) {
      params.removeWhere((p) => p.key == key);
      params.add(MapEntry(key, value));
    }

    final taken = <String>{};
    for (final g in groups) {
      final inc = include[g.key] ?? const <String>{};
      final valid = g.options.map((o) => o.value).toSet();
      final chosen = [
        for (final v in inc)
          if (valid.contains(v)) v,
      ];
      if (g.single) {
        if (chosen.isNotEmpty) put(g.key, chosen.first);
      } else {
        params.removeWhere((p) => p.key == g.key && !taken.contains(g.key));
        taken.add(g.key);
        for (final v in chosen) {
          params.add(MapEntry(g.key, v));
        }
      }
      final ex = g.excludeKey;
      if (ex != null) {
        params.removeWhere((p) => p.key == ex && !taken.contains(ex));
        taken.add(ex);
        for (final v in exclude[g.key] ?? const <String>{}) {
          if (valid.contains(v) && !inc.contains(v)) params.add(MapEntry(ex, v));
        }
      }
    }
    final q = queryKey;
    if (q != null) put(q, query.trim());

    final qs = params.map((p) => '${Uri.encodeQueryComponent(p.key)}=${Uri.encodeQueryComponent(p.value)}').join('&');
    return base.replace(query: qs.isEmpty ? null : qs).toString();
  }
}

/// Mẫu đường dẫn (regex khớp với phần path của URL) để biết link người dùng
/// dán vào là trang truyện, chương hay danh sách. Không khớp mẫu nào: truyện.
class LinkPatterns {
  const LinkPatterns({this.book, this.chapter, this.list});

  factory LinkPatterns.fromJson(Map<String, dynamic> j) {
    RegExp? re(String key) {
      final v = _str(j, key);
      if (v.isEmpty) return null;
      try {
        return RegExp(v);
      } on FormatException {
        throw FormatException(tr.errMustBeString('links.$key'));
      }
    }

    return LinkPatterns(book: re('book'), chapter: re('chapter'), list: re('list'));
  }

  final RegExp? book;
  final RegExp? chapter;
  final RegExp? list;

  LinkKind kindOf(String url) {
    final path = Uri.tryParse(url)?.path ?? '';
    final p = path.isEmpty ? '/' : path;
    if (chapter?.hasMatch(p) ?? false) return LinkKind.chapter;
    if (book?.hasMatch(p) ?? false) return LinkKind.book;
    if (list?.hasMatch(p) ?? false) return LinkKind.list;
    return LinkKind.book;
  }
}

class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.api,
    required this.language,
    required this.baseUrl,
    required this.hosts,
    required this.categories,
    required this.scripts,
    this.description = '',
    this.author = '',
    this.loginUrl,
    this.loginCookies,
    this.searchUrl,
    this.searchHint,
    this.searchFilters,
    this.links = const LinkPatterns(),
    this.maxChapterPages = 10,
    this.maxTocPages = 50,
    this.audio = false,
  });

  factory PluginManifest.fromJson(Map<String, dynamic> j) {
    final id = _str(j, 'id', required: true);
    if (!_idRe.hasMatch(id)) {
      throw FormatException(tr.errBadPluginId(id));
    }
    final api = _int(j, 'api', 1);
    if (api > pluginApiVersion) {
      throw FormatException(tr.errPluginNeedsNewerApp(id, api, pluginApiVersion));
    }
    final baseUrl = _httpUrl(_str(j, 'baseUrl', required: true), 'baseUrl').replaceFirst(RegExp(r'/+$'), '');

    final hostsRaw = j['hosts'];
    final hosts = <String>[
      if (hostsRaw is List)
        for (final h in hostsRaw)
          if (h is String && h.trim().isNotEmpty) h.trim().toLowerCase(),
    ];
    if (hosts.isEmpty) hosts.add(Uri.parse(baseUrl).host.replaceFirst(RegExp(r'^www\.'), ''));

    // Giữ thứ tự tab như trong file (jsonDecode trả về LinkedHashMap).
    final categories = <String, String>{};
    final catRaw = j['categories'];
    if (catRaw is Map) {
      catRaw.forEach((k, v) {
        if (v is String) categories['$k'] = _httpUrl(v, 'categories.$k');
      });
    }
    if (categories.isEmpty) categories[tr.homePage] = '$baseUrl/';

    final scripts = <String, String>{};
    final scriptsRaw = j['scripts'];
    if (scriptsRaw is! Map) throw FormatException(tr.errPluginMissingKey('scripts'));
    scriptsRaw.forEach((role, file) {
      if (!ScriptRole.all.contains(role)) return; // vai trò lạ: bỏ qua cho tương thích.
      if (file is! String || !_fileRe.hasMatch(file)) {
        throw FormatException(tr.errBadScriptFile(role, file));
      }
      scripts['$role'] = file;
    });
    for (final role in ScriptRole.required) {
      if (!scripts.containsKey(role)) throw FormatException(tr.errPluginMissingScript('"$id"', role));
    }
    if (scripts.containsKey(ScriptRole.search) != scripts.containsKey(ScriptRole.searchSubmit)) {
      throw FormatException(tr.errSearchPair);
    }

    final searchUrl = _str(j, 'searchUrl');
    if (searchUrl.isNotEmpty && !searchUrl.contains('{query}')) {
      throw FormatException(tr.errSearchUrlQuery('{query}'));
    }
    final loginUrl = _str(j, 'loginUrl');
    final cookiesRaw = j['loginCookies'];
    LoginCookies? loginCookies;
    if (cookiesRaw is Map) {
      final from = _str(Map<String, dynamic>.from(cookiesRaw), 'from', required: true);
      final names = [
        if (cookiesRaw['names'] is List)
          for (final n in cookiesRaw['names'] as List)
            if (n is String && n.trim().isNotEmpty) n.trim(),
      ];
      if (names.isEmpty) throw FormatException(tr.errPluginMissingKey('loginCookies.names'));
      loginCookies = LoginCookies(from: _httpUrl(from, 'loginCookies.from'), names: names);
    }
    final filtersRaw = j['searchFilters'];
    final searchFilters = filtersRaw is Map ? SearchFilters.fromJson(Map<String, dynamic>.from(filtersRaw)) : null;
    final linksRaw = j['links'];
    final limits = j['limits'] is Map ? Map<String, dynamic>.from(j['limits'] as Map) : const <String, dynamic>{};

    return PluginManifest(
      id: id,
      name: _str(j, 'name', required: true),
      version: _int(j, 'version', 1),
      api: api,
      language: _str(j, 'language').isEmpty ? 'vi' : _str(j, 'language'),
      baseUrl: baseUrl,
      hosts: hosts,
      categories: categories,
      scripts: scripts,
      description: _str(j, 'description'),
      author: _str(j, 'author'),
      loginUrl: loginUrl.isEmpty ? null : _httpUrl(loginUrl, 'loginUrl'),
      loginCookies: loginCookies,
      searchUrl: searchUrl.isEmpty ? null : _httpUrl(searchUrl, 'searchUrl'),
      searchHint: _str(j, 'searchHint').isEmpty ? null : _str(j, 'searchHint'),
      searchFilters: searchFilters,
      links: linksRaw is Map ? LinkPatterns.fromJson(Map<String, dynamic>.from(linksRaw)) : const LinkPatterns(),
      maxChapterPages: _int(limits, 'chapterPages', 10).clamp(1, 100),
      maxTocPages: _int(limits, 'tocPages', 50).clamp(1, 500),
      audio: j['audio'] == true,
    );
  }

  final String id;
  final String name;
  final int version;
  final int api;
  final String description;
  final String author;

  /// 'vi' (convert Hán Việt) hoặc 'zh' (tiếng Trung): chọn yêu cầu dịch.
  final String language;
  final String baseUrl;

  /// Tên miền thuộc nguồn; tên miền con cũng được tính.
  final List<String> hosts;
  final Map<String, String> categories;

  /// Vai trò → tên file script (cùng thư mục với plugin.json).
  final Map<String, String> scripts;
  final String? loginUrl;

  /// Đăng nhập ở trang khác (vd. diễn đàn dùng chung tài khoản): chép cookie
  /// từ trang đó sang [baseUrl] trước khi tải trang.
  final LoginCookies? loginCookies;

  /// URL tìm kiếm có `{query}`; nếu không có thì dùng script `search`.
  final String? searchUrl;
  final String? searchHint;

  /// Bộ lọc tìm kiếm (thể loại, tag…) để app tự dựng URL; null nếu không có.
  final SearchFilters? searchFilters;

  /// Nhận dạng link dán vào (xem [LinkPatterns]).
  final LinkPatterns links;
  final int maxChapterPages;
  final int maxTocPages;

  /// Truyện audio: script `chapter` (hoặc mục lục) trả `audioUrl`.
  final bool audio;

  bool get canSearch => searchUrl != null || scripts.containsKey(ScriptRole.search);

  bool ownsHost(String host) {
    final h = host.toLowerCase();
    return hosts.any((d) => h == d || h.endsWith('.$d'));
  }
}

/// Một plugin đã nạp: manifest và nội dung các script.
class LoadedPlugin {
  const LoadedPlugin({required this.manifest, required this.scripts, this.installedFrom});

  final PluginManifest manifest;

  /// Vai trò → mã JavaScript.
  final Map<String, String> scripts;

  /// URL plugin.json đã tải về (để kiểm tra cập nhật).
  final String? installedFrom;
}

/// Một dòng trong `index.json` của kho plugin.
class RepoEntry {
  const RepoEntry({
    required this.id,
    required this.name,
    required this.version,
    required this.url,
    this.language = '',
    this.description = '',
  });

  final String id;
  final String name;
  final int version;
  final String language;
  final String description;

  /// URL tuyệt đối tới plugin.json.
  final String url;
}

/// Nội dung `index.json` của một kho.
class RepoIndex {
  const RepoIndex({required this.url, required this.name, required this.entries});

  /// [indexUrl] dùng để giải các đường dẫn tương đối trong `url` của plugin.
  factory RepoIndex.fromJson(Map<String, dynamic> j, Uri indexUrl) {
    final entries = <RepoEntry>[];
    for (final p in (j['plugins'] as List? ?? const [])) {
      if (p is! Map) continue;
      final m = Map<String, dynamic>.from(p);
      final id = m['id'];
      final url = m['url'];
      if (id is! String || !_idRe.hasMatch(id) || url is! String) continue;
      entries.add(
        RepoEntry(
          id: id,
          name: (m['name'] as String?) ?? id,
          version: (m['version'] as num?)?.toInt() ?? 1,
          language: (m['language'] as String?) ?? '',
          description: (m['description'] as String?) ?? '',
          url: indexUrl.resolve(url).toString(),
        ),
      );
    }
    return RepoIndex(url: indexUrl.toString(), name: (j['name'] as String?) ?? indexUrl.host, entries: entries);
  }

  final String url;
  final String name;
  final List<RepoEntry> entries;
}
