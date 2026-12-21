import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'app_storage.dart';

/// Bộ nhớ đệm trên đĩa, có hạn dùng, nằm trong thư mục cache của hệ thống
/// (hệ điều hành có thể tự dọn khi thiếu chỗ — không chứa gì quan trọng).
///
/// Mỗi mục là một file `<namespace>/<khoá>.<ext>`; thời điểm ghi là
/// `lastModified` của file, nên đọc không cần mở file thừa.
class DiskCache {
  DiskCache._(this.namespace, this.maxAge, this._ext);

  /// Dữ liệu trang web (danh sách, thông tin truyện, chương…): tối đa 1 ngày.
  static final DiskCache data = DiskCache._('data', const Duration(days: 1), 'json');

  /// Ảnh bìa: hiếm khi đổi, giữ 30 ngày.
  static final DiskCache images = DiskCache._('images', const Duration(days: 30), 'img');

  /// Dịch truyện tranh: chữ nhận diện trên ảnh, bản dịch, bảng tên riêng của truyện. Giữ 30 ngày.
  static final DiskCache comic = DiskCache._('comic', const Duration(days: 30), 'json');

  final String namespace;
  final Duration maxAge;
  final String _ext;

  static Future<Directory>? _root;
  Future<Directory>? _dir;

  static Future<Directory> _cacheRoot() => _root ??= getApplicationCacheDirectory();

  Future<Directory> dir() => _dir ??= () async {
    final d = Directory(AppStorage.join((await _cacheRoot()).path, namespace));
    await d.create(recursive: true);
    return d;
  }();

  Future<File> _file(String key) async => File(AppStorage.join((await dir()).path, '${urlKey(key)}.$_ext'));

  /// File còn hạn của [key], hoặc null.
  Future<File?> freshFile(String key) async {
    final f = await _file(key);
    final stat = await f.stat();
    return stat.type == FileSystemEntityType.file && DateTime.now().difference(stat.modified) < maxAge ? f : null;
  }

  Future<File> fileFor(String key) => _file(key);

  /// JSON còn hạn của [key], hoặc null (hết hạn, chưa có, hỏng).
  Future<Object?> readJson(String key) async {
    final f = await freshFile(key);
    return f == null ? null : AppStorage.readJson(f);
  }

  Future<void> writeJson(String key, Object? value) async {
    try {
      await AppStorage.writeJson(await _file(key), value);
      unawaited(pruneIfDue());
    } on FileSystemException {
      // Hết chỗ / thư mục bị dọn: bỏ qua, lần sau tải lại.
    }
  }

  Future<void> remove(String key) async {
    final f = await _file(key);
    if (await f.exists()) await f.delete();
  }

  DateTime? _checkedAt;

  /// Chỉ dọn cache vừa ghi, tối đa một lần mỗi ngày kể cả khi mở lại app.
  Future<void> pruneIfDue() async {
    final now = DateTime.now();
    const interval = Duration(days: 1);
    if (_checkedAt != null && now.difference(_checkedAt!) < interval) return;
    _checkedAt = now;
    try {
      final stamp = File(AppStorage.join((await dir()).parent.path, '.pruned_$namespace'));
      if (await stamp.exists() && now.difference(await stamp.lastModified()) < interval) return;
      await prune();
      await stamp.writeAsString('');
    } on FileSystemException {
      // Cache có thể bị hệ thống dọn bất kỳ lúc nào.
    }
  }

  /// Xoá các mục quá hạn.
  Future<void> prune() async {
    try {
      final cutoff = DateTime.now().subtract(maxAge);
      await for (final e in (await dir()).list(followLinks: false)) {
        if (e is! File) continue;
        final stat = await e.stat();
        if (stat.type == FileSystemEntityType.file && !stat.modified.isAfter(cutoff)) await e.delete();
      }
    } on FileSystemException {
      // Không quan trọng.
    }
  }

  /// Đọc JSON trong cache; không có thì gọi [load], lưu kết quả rồi trả về.
  /// [refresh]: bỏ qua cache (vẫn lưu kết quả mới).
  Future<T> getOrLoad<T>(
    String key, {
    required Future<T> Function() load,
    required T Function(Map<String, dynamic> json) decode,
    required Map<String, dynamic> Function(T value) encode,
    bool Function(T value)? shouldStore,
    bool refresh = false,
  }) async {
    if (!refresh) {
      final j = await readJson(key);
      if (j is Map) {
        try {
          return decode(Map<String, dynamic>.from(j));
        } catch (_) {
          // Định dạng cũ / hỏng: tải lại.
        }
      }
    }
    final value = await load();
    if (shouldStore == null || shouldStore(value)) {
      unawaited(writeJson(key, encode(value)));
    } else if (refresh) {
      unawaited(remove(key));
    }
    return value;
  }

  static String encodeKey(List<Object?> parts) => jsonEncode(parts);
}
