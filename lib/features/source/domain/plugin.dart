/// Mô tả một plugin nguồn truyện (`plugin.json`) và kho plugin (`index.json`).
///
/// Plugin không chứa code Dart: chỉ có thông tin trang web và các script
/// JavaScript chạy trong WebView ngầm. Xem `plugins/README.md`.
library;

import '../../../l10n/l10n.dart';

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
