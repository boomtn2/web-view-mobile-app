// Kiểm tra mọi plugin trong thư mục plugins/: plugin.json hợp lệ, đủ file
// script, khớp với index.json, và (nếu máy có Node.js) script đúng cú pháp.
// Chạy: flutter test test/plugins_bundle_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/webview/webview_engine.dart';
import 'package:webview/features/source/domain/plugin.dart';

Map<String, dynamic> _json(File f) => Map<String, dynamic>.from(jsonDecode(f.readAsStringSync()) as Map);

bool _hasNode() {
  try {
    return Process.runSync('node', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

void main() {
  final root = Directory('plugins');
  final index = _json(File('plugins/index.json'));
  final entries = [for (final e in index['plugins'] as List<Object?>) Map<String, dynamic>.from(e! as Map)];
  final dirs = root.listSync().whereType<Directory>().toList();
  final node = _hasNode();

  test('index.json liệt kê đúng các thư mục plugin', () {
    final listed = {for (final e in entries) e['id']};
    final onDisk = {for (final d in dirs) d.uri.pathSegments.where((s) => s.isNotEmpty).last};
    expect(listed, onDisk);
  });

  for (final e in entries) {
    final id = e['id'] as String;
    group('plugin $id', () {
      final dir = File('plugins/${e['url']}').parent;
      late PluginManifest m;

      setUpAll(() => m = PluginManifest.fromJson(_json(File('plugins/${e['url']}'))));

      test('plugin.json hợp lệ và khớp index.json', () {
        expect(m.id, id);
        expect(m.version, e['version'], reason: 'version trong index.json phải bằng plugin.json');
        if (e['language'] != null) expect(m.language, e['language']);
      });

      test('đủ file script, mỗi file trả về JSON', () {
        for (final MapEntry(key: role, value: file) in m.scripts.entries) {
          final f = File('${dir.path}/$file');
          expect(f.existsSync(), isTrue, reason: 'thiếu $file (vai trò $role)');
          if (role != ScriptRole.lib) {
            expect(f.readAsStringSync(), contains('return'), reason: '$file phải return kết quả');
          }
        }
      });

      test('script đúng cú pháp JavaScript', () {
        if (!node) {
          markTestSkipped('không có Node.js');
          return;
        }
        final lib = m.scripts[ScriptRole.lib];
        final libCode = lib == null ? '' : File('${dir.path}/$lib').readAsStringSync();
        final tmp = Directory.systemTemp.createTempSync('plugin_check');
        addTearDown(() => tmp.deleteSync(recursive: true));
        for (final MapEntry(key: role, value: file) in m.scripts.entries) {
          if (role == ScriptRole.lib) continue;
          // Giống app: thân một hàm async, có sẵn các tham số query/start/size.
          final code = File('${dir.path}/$file').readAsStringSync();
          final wrapped = File('${tmp.path}/$file')
            ..writeAsStringSync('(async (query, start, size) => {\n$jsCommon\n$libCode\n$code\n})');
          final r = Process.runSync('node', ['--check', wrapped.path]);
          expect(r.exitCode, 0, reason: '$file: ${r.stderr}');
        }
      });
    });
  }
}
