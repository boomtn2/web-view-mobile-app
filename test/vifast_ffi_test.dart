import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/tts/data/vifast/vifast_ffi.dart';

/// WAV PCM16 mono [rate] Hz, [samples] mẫu; [extra] thêm khối LIST trước `data`.
Uint8List _wav({required int rate, required int samples, bool extra = false}) {
  final data = samples * 2;
  final list = extra ? 8 + 4 : 0;
  final b = BytesBuilder();
  void u32(int v) => b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  void u16(int v) => b.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());
  b.add('RIFF'.codeUnits);
  u32(36 + list + data);
  b.add('WAVE'.codeUnits);
  b.add('fmt '.codeUnits);
  u32(16);
  u16(1);
  u16(1);
  u32(rate);
  u32(rate * 2);
  u16(2);
  u16(16);
  if (extra) {
    b.add('LIST'.codeUnits);
    u32(4);
    b.add('INFO'.codeUnits);
  }
  b.add('data'.codeUnits);
  u32(data);
  b.add(Uint8List(data));
  return b.toBytes();
}

void main() {
  test('độ dài WAV 24 kHz', () {
    expect(wavSeconds(_wav(rate: 24000, samples: 48000)), closeTo(2.0, 1e-9));
  });

  test('bỏ qua khối lạ trước data', () {
    expect(wavSeconds(_wav(rate: 24000, samples: 12000, extra: true)), closeTo(0.5, 1e-9));
  });

  test('dữ liệu hỏng trả 0', () {
    expect(wavSeconds(Uint8List(8)), 0);
    expect(wavSeconds(Uint8List.fromList('RIFF....WAVE'.codeUnits)), 0);
  });
}
