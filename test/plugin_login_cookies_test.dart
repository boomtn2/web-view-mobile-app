import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/source/domain/plugin.dart';

void main() {
  const scripts = {'bookList': 'a.js', 'bookDetail': 'b.js', 'chapter': 'c.js'};

  test('đọc loginCookies', () {
    final m = PluginManifest.fromJson({
      'id': 'x',
      'name': 'X',
      'baseUrl': 'https://x.test',
      'loginCookies': {
        'from': 'https://forum.test/',
        'names': ['express.sid', ' '],
      },
      'scripts': scripts,
    });
    expect(m.loginCookies?.from, 'https://forum.test/');
    expect(m.loginCookies?.names, ['express.sid']);
  });

  test('không có loginCookies', () {
    final m = PluginManifest.fromJson({'id': 'x', 'name': 'X', 'baseUrl': 'https://x.test', 'scripts': scripts});
    expect(m.loginCookies, isNull);
  });

  test('loginCookies thiếu names thì báo lỗi', () {
    expect(
      () => PluginManifest.fromJson({
        'id': 'x',
        'name': 'X',
        'baseUrl': 'https://x.test',
        'loginCookies': {'from': 'https://forum.test/'},
        'scripts': scripts,
      }),
      throwsFormatException,
    );
  });

  test('plugin WikiCV đăng nhập qua forum.dichtienghoa.com', () {
    final j = jsonDecode(File('plugins/wikicv/plugin.json').readAsStringSync()) as Map<String, dynamic>;
    final m = PluginManifest.fromJson(j);
    expect(m.loginUrl, startsWith('https://forum.dichtienghoa.com/'));
    expect(m.loginCookies?.from, startsWith('https://forum.dichtienghoa.com'));
    expect(m.loginCookies?.names, contains('express.sid'));
  });
}
