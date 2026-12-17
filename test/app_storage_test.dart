import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/storage/app_storage.dart';
import 'package:webview/core/utils/background.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('app_storage_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  File file(String name) => File('${dir.path}/$name');

  test('ghi rồi đọc lại JSON lớn (qua isolate)', () async {
    final big = {
      'chapters': [
        for (var i = 0; i < 5000; i++) {'title': 'Chương $i', 'url': 'https://x/$i'},
      ],
    };
    final f = file('big.json');
    await AppStorage.writeJson(f, big);
    expect(f.lengthSync(), greaterThan(backgroundThreshold));
    expect(await AppStorage.readJson(f), big);
    expect(File('${f.path}.tmp').existsSync(), isFalse);
  });

  test('nhiều lượt ghi cùng file: chạy lần lượt, bản cuối thắng', () async {
    final f = file('seq.json');
    await Future.wait([
      for (var i = 0; i < 20; i++) AppStorage.writeJson(f, {'n': i}),
    ]);
    expect(await AppStorage.readJson(f), {'n': 19});
  });

  test('file hỏng hoặc chưa có: trả null, không ném lỗi', () async {
    expect(await AppStorage.readJson(file('none.json')), isNull);
    final bad = file('bad.json')..writeAsStringSync('{"a": ');
    expect(await AppStorage.readJson(bad), isNull);
  });

  test('giải mã chuỗi JSON lớn ở nền', () async {
    final s = '[${List.filled(10000, '"abc"').join(',')}]';
    expect((await decodeJsonInBackground(s) as List).length, 10000);
    expect(await decodeJsonInBackground('{"a":1}'), {'a': 1});
  });
}
