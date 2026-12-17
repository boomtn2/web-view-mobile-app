import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

/// Dữ liệu nhỏ hơn mức này xử lý ngay (tạo isolate tốn hơn tự làm).
const int backgroundThreshold = 16 * 1024;

/// Giải mã JSON. Chuỗi lớn (mục lục, nội dung chương…) giải mã ở isolate
/// riêng để không làm giật giao diện.
Future<Object?> decodeJsonInBackground(String source) async {
  if (source.length < backgroundThreshold) return jsonDecode(source);
  return Isolate.run(() => jsonDecode(source), debugName: 'json-decode');
}

/// Đọc và giải mã file JSON ở isolate riêng nếu file lớn.
Future<Object?> readJsonFile(String path) async {
  final f = File(path);
  if (await f.length() < backgroundThreshold) return jsonDecode(await f.readAsString());
  return Isolate.run(() async => jsonDecode(await File(path).readAsString()), debugName: 'json-read');
}

/// Mã hoá [value] thành JSON và ghi an toàn (qua file tạm rồi đổi tên) ở
/// isolate riêng: phần mã hoá chuỗi lớn và ghi đĩa không chạy trên luồng giao diện.
Future<void> writeJsonFile(String path, Object? value) =>
    Isolate.run(() => _writeJson(path, value), debugName: 'json-write');

Future<void> _writeJson(String path, Object? value) async {
  final tmp = File('$path.tmp');
  await tmp.writeAsString(jsonEncode(value), flush: true);
  await tmp.rename(path);
}
