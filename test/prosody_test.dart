import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/tts/data/sherpa/audio_trim.dart';
import 'package:webview/features/tts/domain/prosody.dart';

import 'dart:typed_data';

void main() {
  int pause(String s) => prosodyFor(s).pause.inMilliseconds;
  double speed(String s) => prosodyFor(s).speed;

  test('quãng nghỉ theo dấu câu: bỏ lửng > hỏi > cảm > kể > phẩy > cắt giữa câu', () {
    final ellipsis = pause('Hắn im lặng hồi lâu…');
    final question = pause('Ngươi thật sự muốn đi sao?');
    final exclaim = pause('Không được!');
    final statement = pause('Trời đã tối.');
    final comma = pause('Sau khi trở về,');
    expect(ellipsis, greaterThan(question));
    expect(question, greaterThan(exclaim));
    expect(exclaim, greaterThan(statement));
    expect(statement, greaterThan(comma));
    expect(
      pause('Hắn bước vào trong phòng và nhìn quanh một lượt, không thấy ai cả nên mới ngồi xuống bên'),
      lessThan(comma),
    );
    expect(pause('Đi thôi...'), ellipsis, reason: '"..." cũng là bỏ lửng');
  });

  test('tốc độ: lời thoại nhanh hơn, bỏ lửng và tiêu đề chậm hơn', () {
    expect(speed('Trời đã tối.'), 1.0);
    expect(speed('“Đi mau lên.”'), greaterThan(1.0));
    expect(speed('- Đi mau lên.'), greaterThan(1.0));
    expect(speed('Hắn im lặng hồi lâu…'), lessThan(1.0));
    expect(speed('Chương 12: Gặp lại'), lessThan(1.0));
    expect(pause('Chương 12 Gặp lại'), greaterThan(pause('Trời đã tối.')));
  });

  test('dấu đóng ngoặc sau dấu câu vẫn nhận ra kiểu câu', () {
    expect(pause('“Ngươi là ai?”'), pause('Ngươi là ai?'));
    expect(pause('「Đi!」'), pause('Đi!'));
    expect(prosodyFor('').pause, Duration.zero);
    expect(prosodyFor('”').speed, 1.0);
  });

  test('thêm khoảng lặng vào cuối mẩu', () {
    final s = Float32List.fromList([0.5, -0.5]);
    final out = padSilence(s, 1000, const Duration(milliseconds: 10));
    expect(out.length, 12);
    expect(out.sublist(0, 2), [0.5, -0.5]);
    expect(out.skip(2).every((x) => x == 0), isTrue);
    expect(padSilence(s, 1000, Duration.zero), same(s));
  });
}
