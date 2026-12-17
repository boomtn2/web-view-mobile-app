import 'dart:io';

import '../core/storage/app_storage.dart';

/// Cài đặt chung của app (ngôn ngữ, giao diện sáng/tối…) trong một file
/// `<thư mục app>/app_settings.json`. Các lần ghi được xếp hàng để hai cài
/// đặt đổi cùng lúc không ghi đè lẫn nhau.
abstract final class AppSettings {
  static Future<void> _queue = Future.value();

  static Future<File> _file() async => File(AppStorage.join((await AppStorage.root()).path, 'app_settings.json'));

  static Future<Map<String, Object?>> _read() async {
    final j = await AppStorage.readJson(await _file());
    return j is Map ? Map<String, Object?>.from(j) : <String, Object?>{};
  }

  /// Giá trị đã lưu của [key], null nếu chưa có.
  static Future<Object?> read(String key) async => (await _read())[key];

  /// Lưu [value] cho [key]; null = xoá.
  static Future<void> write(String key, Object? value) {
    final next = _queue.then((_) async {
      final map = await _read();
      if (value == null) {
        map.remove(key);
      } else {
        map[key] = value;
      }
      await AppStorage.writeJson(await _file(), map);
    });
    _queue = next.catchError((Object _) {});
    return next;
  }
}
