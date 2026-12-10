import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Thư mục dữ liệu của app và tiện ích đọc/ghi file JSON.
class AppStorage {
  AppStorage._();

  static Directory? _root;

  static Future<Directory> root() async => _root ??= await getApplicationSupportDirectory();

  /// Dùng thư mục khác thay cho thư mục của app (test).
  @visibleForTesting
  static void overrideRoot(Directory dir) => _root = dir;

  /// Thư mục con (tạo nếu chưa có).
  static Future<Directory> dir(String name) async {
    final d = Directory(join((await root()).path, name));
    await d.create(recursive: true);
    return d;
  }

  static String join(String a, String b) => '$a${Platform.pathSeparator}$b';

  static Future<Object?> readJson(File f) async {
    try {
      if (!await f.exists()) return null;
      return jsonDecode(await f.readAsString());
    } catch (_) {
      return null; // file hỏng: coi như chưa có
    }
  }

  /// Ghi qua file tạm rồi đổi tên, tránh hỏng file khi app bị tắt giữa chừng.
  static Future<void> writeJson(File f, Object? value) async {
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(value), flush: true);
    await tmp.rename(f.path);
  }
}

/// Khoá ngắn, ổn định cho một URL (FNV-1a 64 bit), dùng làm tên file.
String urlKey(String url) {
  var h = 0xcbf29ce484222325; // tràn số 64 bit là chủ ý
  for (final b in utf8.encode(url)) {
    h ^= b;
    h *= 0x100000001b3;
  }
  String half(int v) => (v & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0');
  return half(h >> 32) + half(h);
}
