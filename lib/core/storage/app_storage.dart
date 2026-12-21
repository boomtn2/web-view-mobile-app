import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../utils/background.dart';

/// Thư mục dữ liệu của app và tiện ích đọc/ghi file JSON.
class AppStorage {
  AppStorage._();

  static Future<Directory>? _root;

  // Các tác vụ khởi động dùng chung một lần gọi path_provider.
  static Future<Directory> root() => _root ??= getApplicationSupportDirectory().onError((error, stack) {
    _root = null;
    Error.throwWithStackTrace(error!, stack);
  });

  /// Dùng thư mục khác thay cho thư mục của app (test).
  @visibleForTesting
  static void overrideRoot(Directory dir) => _root = Future.value(dir);

  /// Thư mục con (tạo nếu chưa có).
  static Future<Directory> dir(String name) async {
    final d = Directory(join((await root()).path, name));
    await d.create(recursive: true);
    return d;
  }

  static String join(String a, String b) => '$a${Platform.pathSeparator}$b';

  /// Đọc file JSON; file lớn (tủ sách, mục lục, chương…) giải mã ở isolate riêng.
  static Future<Object?> readJson(File f) async {
    try {
      if (!await f.exists()) return null;
      return await readJsonFile(f.path);
    } catch (_) {
      return null; // file hỏng: coi như chưa có
    }
  }

  /// Lượt ghi đang chạy theo từng file: ghi cùng file thì nối đuôi nhau.
  static final Map<String, Future<void>> _writes = {};

  /// Mã hoá và ghi ở isolate riêng, qua file tạm rồi đổi tên (tránh hỏng file
  /// khi app bị tắt giữa chừng). Các lượt ghi cùng một file chạy lần lượt.
  static Future<void> writeJson(File f, Object? value) {
    final path = f.path;
    final previous = _writes[path] ?? Future<void>.value();
    final next = previous.catchError((Object _) {}).then((_) => writeJsonFile(path, value));
    _writes[path] = next;
    return next.whenComplete(() {
      if (identical(_writes[path], next)) _writes.remove(path);
    });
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
