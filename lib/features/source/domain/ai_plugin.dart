import 'dart:convert';

import '../../../core/storage/app_storage.dart';
import '../../../l10n/l10n.dart';

/// Only CSS data originates from the model. File names and executable code belong to the app.
class AiPlugin {
  AiPlugin(this.home);

  final Uri home;
  final _scripts = <String, String>{};
  String _language = 'vi';
  String? _searchUrl;
  String? _loginUrl;
  String? get loginUrl => _loginUrl;

  // Navigation is discovered locally, never supplied by the model.
  void discover(Map<String, dynamic> page) {
    final login = page['login'];
    if (login is String && accepts(login) && login.length < 1024) {
      _loginUrl ??= login;
    }
    final action = page['action'], key = page['key'];
    if (action is! String || !accepts(action) || key is! String || !RegExp(r'^[a-zA-Z][\w-]{0,39}$').hasMatch(key)) {
      return;
    }
    final target = Uri.parse(action);
    if (target.hasQuery || target.hasFragment) return;
    _searchUrl ??= '$action?$key={query}';
  }

  static const files = {'bookList': 'book_list.js', 'bookDetail': 'book_detail.js', 'chapter': 'chapter.js'};
  static const fields = {
    'bookList': ['books', 'next'],
    'bookDetail': ['title', 'chapters', 'cover', 'author', 'description'],
    'chapter': ['title', 'content', 'images', 'prev', 'next', 'book'],
  };

  static Uri website(String input) {
    final raw = input.trim();
    final uri = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
    if (uri == null ||
        !{'https', 'http'}.contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        !RegExp(r'^[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,63}$').hasMatch(uri.host) ||
        uri.host.endsWith('.local') ||
        uri.host.endsWith('.localhost')) {
      throw FormatException(tr.errInvalidUrl(raw));
    }
    return uri.removeFragment();
  }

  String get host => home.host.replaceFirst(RegExp(r'^www\.'), '');
  bool accepts(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == home.scheme || (home.scheme == 'http' && uri.scheme == 'https')) &&
        !uri.hasPort &&
        uri.userInfo.isEmpty &&
        uri.host.replaceFirst(RegExp(r'^www\.'), '') == host;
  }

  String add(String role, String reply) {
    final start = reply.indexOf('{'), end = reply.lastIndexOf('}');
    if (start < 0 || end <= start || reply.length > 8000) throw FormatException(tr.errBadPluginJson);
    final data = jsonDecode(reply.substring(start, end + 1)) as Map<String, dynamic>;
    final selectors = <String, String>{};
    for (final key in fields[role]!) {
      final value = data[key];
      if (value == null || value == '') continue;
      if (value is! String || value.length > 180 || !RegExp(r'''^[a-zA-Z0-9_#.* >+~,:=\[\]"'/-]+$''').hasMatch(value)) {
        throw FormatException(tr.errBadPluginJson);
      }
      if (value.trim().isNotEmpty) selectors[key] = value.trim();
    }
    if (role == 'chapter' &&
        selectors.values.any(
          (selector) => selector
              .toLowerCase()
              .split(',')
              .any((part) => const {'*', 'body', 'html', 'img', 'div', 'a'}.contains(part.trim())),
        )) {
      throw FormatException(tr.aiPluginFailed);
    }
    if (role == 'bookList' && const ['zh', 'vi', 'en', 'ja', 'ko'].contains(data['language'])) {
      _language = data['language'] as String;
    }
    if (switch (role) {
      'bookList' => selectors['books'] == null,
      'bookDetail' => selectors['chapters'] == null,
      _ => selectors['images'] == null && selectors['content'] == null,
    }) {
      throw FormatException(tr.errBadPluginJson);
    }
    final config = jsonEncode({...selectors, 'reverse': data['reverse'] == true, 'host': host, 'scheme': home.scheme});
    return _scripts[role] = 'const cfg=$config;\n$_common\n${_body[role]}';
  }

  Map<String, String> bundle(String chapterUrl) {
    if (!files.keys.every(_scripts.containsKey) || !accepts(chapterUrl)) throw FormatException(tr.errBadPluginJson);
    final path = Uri.parse(chapterUrl).path;
    final chapterPattern = RegExp.escape(path).replaceAll(RegExp(r'\d+'), r'[0-9]+');
    final manifest = {
      'id': 'ai_${urlKey(host)}',
      'api': 1,
      'version': 1,
      'name': host,
      'language': _language,
      'baseUrl': home.origin,
      if (_loginUrl != null) 'loginUrl': _loginUrl,
      if (_searchUrl != null) 'searchUrl': _searchUrl,
      'hosts': [host],
      'categories': {tr.homePage: home.toString()},
      'links': {'list': '^${RegExp.escape(home.path.isEmpty ? '/' : home.path)}\$', 'chapter': '^$chapterPattern\$'},
      'scripts': files,
    };
    return {'plugin.json': jsonEncode(manifest), for (final role in files.keys) files[role]!: _scripts[role]!};
  }

  static const _common = r'''
const all = k => cfg[k] ? Array.from(document.querySelectorAll(cfg[k])) : [];
const one = k => cfg[k] ? document.querySelector(cfg[k]) : null;
const link = e => {
  const a=e?.closest('a[href]') || e?.querySelector('a[href]');
  if(!a || !a.getAttribute('href') || a.getAttribute('href').startsWith('#')) return null;
  const u = new URL(a.href, location.href);
  return (u.protocol==='https:' || (cfg.scheme==='http' && u.protocol==='http:')) && !u.username && !u.password && !u.port &&
    u.hostname.replace(/^www\./,'')===cfg.host && u.href!==location.href ? u.href : null;
};
const image = e => {
  if (!e) return null;
  const u=abs(e.getAttribute('data-original') || e.getAttribute('data-src') || e.getAttribute('data-lazy-src') || e.getAttribute('src'));
  return /^https?:\/\//i.test(u) ? u : null;
};
const entries = key => {
  const rows=new Map();
  for (const e of all(key)) {
    const url=link(e), img=e.querySelector('img') || e.closest('article,li')?.querySelector('img');
    const title=e.title || txt(e) || img?.alt;
    if(url && title && !rows.has(url)) rows.set(url,{title,url,coverUrl:image(img)});
  }
  return Array.from(rows.values());
};
''';

  static const _body = {
    'bookList': r'''
await waitFor(()=>one('books'),6000);
return JSON.stringify({sections:[{title:'',books:entries('books')}],nextPageUrl:link(one('next'))});
''',
    'bookDetail': r'''
await waitFor(()=>one('chapters'),6000);
const chapters=entries('chapters');
if(cfg.reverse) chapters.reverse();
return JSON.stringify({url:location.href,title:txt(one('title')) || meta('og:title') || document.title,
  author:txt(one('author')),description:txt(one('description')) || meta('description'),
  coverUrl:image(one('cover')) || abs(meta('og:image')),index:{chapters,pages:[]}});
''',
    'chapter': r'''
await waitFor(()=>one('images') || one('content'),6000);
const images=Array.from(new Set(all('images').map(image).filter(Boolean)));
const paragraphs=all('content').flatMap(e=>(e.innerText || '').split(/\n+/)).map(s=>s.trim()).filter(Boolean);
return JSON.stringify({url:location.href,title:txt(one('title')) || document.title,images,paragraphs,
  bookUrl:link(one('book')),bookTitle:txt(one('book')),prevUrl:link(one('prev')),nextUrl:link(one('next'))});
''',
  };
}
