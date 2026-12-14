import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/tts/data/sherpa/audio_trim.dart';

void main() {
  const sr = 22050;

  /// [leadMs] im lặng (có nhiễu nhỏ) + [toneMs] tiếng + [trailMs] im lặng.
  Float32List clip(int leadMs, int toneMs, int trailMs) {
    int n(int ms) => sr * ms ~/ 1000;
    final out = Float32List(n(leadMs) + n(toneMs) + n(trailMs));
    for (var i = 0; i < out.length; i++) {
      out[i] = 0.0005 * math.sin(i * 0.3); // nhiễu nền
    }
    for (var i = 0; i < n(toneMs); i++) {
      out[n(leadMs) + i] = 0.5 * math.sin(2 * math.pi * 220 * i / sr);
    }
    return out;
  }

  double ms(Float32List s) => s.length * 1000 / sr;

  test('cắt lặng đầu còn ~20 ms, lặng cuối còn ~100 ms', () {
    final out = trimSilence(clip(290, 1000, 240), sr);
    expect(ms(out), closeTo(1000 + 20 + 100, 25));
  });

  test('mẩu đã gọn thì giữ nguyên', () {
    final input = clip(10, 500, 50);
    expect(trimSilence(input, sr), same(input));
  });

  test('toàn im lặng hoặc rỗng thì giữ nguyên', () {
    final silent = Float32List(sr);
    expect(trimSilence(silent, sr), same(silent));
    expect(trimSilence(Float32List(0), sr), isEmpty);
  });
}
