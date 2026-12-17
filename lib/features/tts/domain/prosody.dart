/// Nhấn nhá cho giọng đọc offline: mỗi mẩu đọc nhanh / chậm hơn một chút
/// và nghỉ dài / ngắn khác nhau tuỳ dấu câu và kiểu câu, thay vì đọc đều đều.
library;

/// Cách đọc một mẩu: hệ số nhân tốc độ và quãng nghỉ sau mẩu.
class Prosody {
  const Prosody(this.speed, this.pause);

  /// Nhân với tốc độ người dùng chọn (1 = giữ nguyên).
  final double speed;

  /// Khoảng lặng thêm vào cuối mẩu.
  final Duration pause;

  @override
  String toString() => 'Prosody($speed, ${pause.inMilliseconds}ms)';
}

const _closers = '"”’\'」』）)»';
const _openers = '"“‘\'「『（(«-–—';
final _ellipsis = RegExp(r'(…|\.{2,})$');

/// Mẩu ngắn không có dấu câu cuối: thường là tiêu đề chương, tên phần.
const int _headingMaxLength = 60;

/// Cách đọc mẩu [text] (một hoặc vài câu liền nhau):
///
/// - Kết thúc bằng "…": đọc chậm lại, nghỉ lâu — câu bỏ lửng.
/// - "?" / "!": nghỉ dài hơn câu kể; câu cảm đọc nhanh, dồn dập hơn một chút.
/// - Lời thoại (mở đầu bằng ngoặc kép, gạch đầu dòng): nhanh hơn lời kể một chút.
/// - Dòng ngắn không có dấu câu (tiêu đề): đọc chậm, nghỉ lâu.
/// - Câu dài bị cắt giữa chừng (hết ở dấu phẩy hay giữa câu): nghỉ rất ngắn / không nghỉ để đọc liền mạch.
///
/// Quãng nghỉ cộng thêm sau khoảng lặng ~60 ms còn giữ ở cuối mẩu ([trimSilence]),
/// nên giữ ngắn: nghỉ dài quá nghe như máy dừng giữa chừng.
Prosody prosodyFor(String text) {
  var s = text.trim();
  if (s.isEmpty) return const Prosody(1, Duration.zero);
  final dialogue = _openers.contains(s[0]);
  while (s.isNotEmpty && _closers.contains(s[s.length - 1])) {
    s = s.substring(0, s.length - 1).trimRight();
  }
  if (s.isEmpty) return const Prosody(1, Duration.zero);
  final last = s[s.length - 1];

  var speed = dialogue ? 1.05 : 1.0;
  int pauseMs;
  if (_ellipsis.hasMatch(s)) {
    speed *= 0.94;
    pauseMs = 320;
  } else if ('?？'.contains(last)) {
    pauseMs = 220;
  } else if ('!！'.contains(last)) {
    speed *= 1.03;
    pauseMs = 200;
  } else if ('.。'.contains(last)) {
    pauseMs = 140;
  } else if (';；:：'.contains(last)) {
    pauseMs = 100;
  } else if (',，、—–-'.contains(last)) {
    pauseMs = 50;
  } else if (s.length <= _headingMaxLength && !dialogue) {
    speed *= 0.92;
    pauseMs = 380;
  } else {
    pauseMs = 0;
  }
  return Prosody(speed.clamp(0.85, 1.12), Duration(milliseconds: pauseMs));
}
