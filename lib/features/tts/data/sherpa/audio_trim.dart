import 'dart:math' as math;
import 'dart:typed_data';

/// Cắt bớt khoảng lặng ở đầu và cuối một mẩu âm thanh.
///
/// Mỗi câu / đoạn là một mẩu riêng; một số giọng Piper (vd. Hoài My, Nam Minh) tự thêm
/// 200–300 ms im lặng ở cả hai đầu, cộng lại thành quãng nghỉ dài giữa các câu.
/// Giữ lại [keepLead] trước tiếng đầu tiên và [keepTrail] sau tiếng cuối cùng để
/// câu không bị cụt và vẫn có một nhịp nghỉ ngắn tự nhiên.
///
/// "Im lặng" là các khung 10 ms có biên độ đỉnh dưới 2 % đỉnh cả mẩu (tối thiểu 0.003).
Float32List trimSilence(
  Float32List samples,
  int sampleRate, {
  Duration keepLead = const Duration(milliseconds: 20),
  Duration keepTrail = const Duration(milliseconds: 100),
}) {
  if (samples.isEmpty || sampleRate <= 0) return samples;
  var peak = 0.0;
  for (final s in samples) {
    peak = math.max(peak, s.abs());
  }
  final threshold = math.max(peak * 0.02, 0.003);
  final win = math.max(1, sampleRate ~/ 100);

  bool loud(int start) {
    final end = math.min(start + win, samples.length);
    for (var i = start; i < end; i++) {
      if (samples[i].abs() > threshold) return true;
    }
    return false;
  }

  var first = 0;
  while (first < samples.length && !loud(first)) {
    first += win;
  }
  if (first >= samples.length) return samples; // toàn im lặng: để nguyên
  var last = samples.length;
  while (last > first && !loud(math.max(last - win, 0))) {
    last -= win;
  }

  final lead = sampleRate * keepLead.inMicroseconds ~/ 1000000;
  final trail = sampleRate * keepTrail.inMicroseconds ~/ 1000000;
  final start = math.max(0, first - lead);
  final end = math.min(samples.length, last + trail);
  if (start == 0 && end == samples.length) return samples;
  return Float32List.sublistView(samples, start, end);
}

/// Thêm [pause] im lặng vào cuối mẩu (quãng nghỉ sau câu khi đọc có nhấn nhá).
Float32List padSilence(Float32List samples, int sampleRate, Duration pause) {
  final extra = sampleRate * pause.inMicroseconds ~/ 1000000;
  if (extra <= 0) return samples;
  return Float32List(samples.length + extra)..setAll(0, samples);
}
