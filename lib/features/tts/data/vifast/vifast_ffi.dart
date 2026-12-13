import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// `VifasttOptions` trong `vifasttts.h`.
final class _Options extends Struct {
  @Float()
  external double speed;

  @Float()
  external double alpha;

  @Size()
  external int maxChars;

  @Uint8()
  external int fixedPauses;

  @Uint8()
  external int peakNormalize;
}

typedef _EngineNewC = Pointer<Void> Function(Pointer<Utf8> acoustic, Pointer<Utf8> vocoder);
typedef _EngineFreeC = Void Function(Pointer<Void> engine);
typedef _EngineFree = void Function(Pointer<Void> engine);
typedef _SynthesizeC = Pointer<Uint8> Function(
  Pointer<Void> engine,
  Pointer<Utf8> text,
  Pointer<_Options> options,
  Pointer<Size> outLen,
);
typedef _BufferFreeC = Void Function(Pointer<Uint8> ptr, Size len);
typedef _BufferFree = void Function(Pointer<Uint8> ptr, int len);
typedef _LastErrorC = Pointer<Utf8> Function();
typedef _SetenvC = Int32 Function(Pointer<Utf8> name, Pointer<Utf8> value, Int32 overwrite);
typedef _Setenv = int Function(Pointer<Utf8> name, Pointer<Utf8> value, int overwrite);

class VifastException implements Exception {
  const VifastException(this.message);
  final String message;

  @override
  String toString() => 'ViFastTts: $message';
}

/// Âm thanh WAV do ViFastTts tạo ra.
class VifastAudio {
  const VifastAudio(this.wav, this.seconds);

  /// File WAV đầy đủ (PCM16, mono, 24 kHz).
  final Uint8List wav;
  final double seconds;
}

/// Gọi C ABI của ViFastTts (`libvifasttts_ffi`, xem native/vifasttts/).
///
/// - Android: `libvifasttts_ffi.so` trong jniLibs, dùng chung ONNX Runtime
///   (`libonnxruntime.so`, 1.28) của sherpa-onnx: Rust build với C API mức 28,
///   nạp ORT theo đường dẫn trong biến môi trường `VIFASTT_ORT_DYLIB`, nên cần
///   [open] với thư mục thư viện native của app.
/// - iOS: `vifasttts.framework` (ORT đã link tĩnh bên trong).
///
/// Mọi hàm chạy đồng bộ: chỉ gọi trong isolate tổng hợp, không gọi trên UI.
class VifastFfi {
  VifastFfi._(DynamicLibrary lib)
    : _engineNew = lib.lookupFunction<_EngineNewC, _EngineNewC>('vifasttts_engine_new'),
      _engineFree = lib.lookupFunction<_EngineFreeC, _EngineFree>('vifasttts_engine_free'),
      _synthesize = lib.lookupFunction<_SynthesizeC, _SynthesizeC>('vifasttts_synthesize'),
      _bufferFree = lib.lookupFunction<_BufferFreeC, _BufferFree>('vifasttts_buffer_free'),
      _lastError = lib.lookupFunction<_LastErrorC, _LastErrorC>('vifasttts_last_error');

  /// ONNX Runtime của sherpa-onnx trong jniLibs (xem native/vifasttts/build_android.sh).
  static const androidOrtLibrary = 'libonnxruntime.so';

  static VifastFfi? _instance;

  /// Nạp thư viện (một lần mỗi isolate). [nativeLibraryDir]: thư mục
  /// `applicationInfo.nativeLibraryDir` trên Android.
  static VifastFfi open({String? nativeLibraryDir}) {
    final existing = _instance;
    if (existing != null) return existing;
    final DynamicLibrary lib;
    if (Platform.isAndroid) {
      if (nativeLibraryDir == null) throw const VifastException('thiếu thư mục thư viện native');
      final ort = '$nativeLibraryDir/$androidOrtLibrary';
      if (!File(ort).existsSync()) throw VifastException('không thấy $ort');
      _setenv('VIFASTT_ORT_DYLIB', ort);
      lib = DynamicLibrary.open('libvifasttts_ffi.so');
    } else if (Platform.isIOS) {
      lib = DynamicLibrary.open('vifasttts.framework/vifasttts');
    } else {
      throw const VifastException('chỉ hỗ trợ Android và iOS');
    }
    return _instance = VifastFfi._(lib);
  }

  static void _setenv(String name, String value) {
    final setenv = DynamicLibrary.open('libc.so').lookupFunction<_SetenvC, _Setenv>('setenv');
    final n = name.toNativeUtf8();
    final v = value.toNativeUtf8();
    try {
      setenv(n, v, 1);
    } finally {
      malloc.free(n);
      malloc.free(v);
    }
  }

  final _EngineNewC _engineNew;
  final _EngineFree _engineFree;
  final _SynthesizeC _synthesize;
  final _BufferFree _bufferFree;
  final _LastErrorC _lastError;

  String _error() {
    final p = _lastError();
    return p == nullptr ? 'lỗi không rõ' : p.toDartString();
  }

  /// Nạp model từ hai file ONNX rời: [acoustic] (văn bản → mel) và [vocoder]
  /// (mel → phổ). Frontend tiếng Việt (chuẩn hoá số, ngày, từ viết tắt...) đã
  /// build sẵn trong thư viện.
  VifastEngine load(String acoustic, String vocoder) {
    final a = acoustic.toNativeUtf8();
    final v = vocoder.toNativeUtf8();
    try {
      final engine = _engineNew(a, v);
      if (engine == nullptr) throw VifastException(_error());
      return VifastEngine._(this, engine);
    } finally {
      malloc.free(a);
      malloc.free(v);
    }
  }
}

/// Một model đã nạp. Gọi [dispose] khi đổi giọng.
class VifastEngine {
  VifastEngine._(this._ffi, this._ptr);

  final VifastFfi _ffi;
  Pointer<Void> _ptr;

  /// Đọc [text]. [speed] 1.0 = bình thường (ViFastTts giới hạn 0.5–2.0).
  VifastAudio synthesize(String text, {double speed = 1.0}) {
    if (_ptr == nullptr) throw const VifastException('engine đã giải phóng');
    final t = text.toNativeUtf8();
    final options = calloc<_Options>();
    final outLen = calloc<Size>();
    try {
      options.ref
        ..speed = speed
        ..alpha = 1.5
        ..maxChars = 300
        ..fixedPauses = 0
        ..peakNormalize = 0;
      final buf = _ffi._synthesize(_ptr, t, options, outLen);
      if (buf == nullptr) throw VifastException(_ffi._error());
      final len = outLen.value;
      try {
        final wav = Uint8List.fromList(buf.asTypedList(len));
        return VifastAudio(wav, wavSeconds(wav));
      } finally {
        _ffi._bufferFree(buf, len);
      }
    } finally {
      malloc.free(t);
      calloc.free(options);
      calloc.free(outLen);
    }
  }

  void dispose() {
    if (_ptr == nullptr) return;
    _ffi._engineFree(_ptr);
    _ptr = nullptr;
  }
}

/// Độ dài (giây) của file WAV PCM: tìm khối `fmt ` và `data` trong header RIFF.
double wavSeconds(Uint8List wav) {
  if (wav.length < 12) return 0;
  final b = ByteData.sublistView(wav);
  var byteRate = 0;
  var pos = 12;
  while (pos + 8 <= wav.length) {
    final id = String.fromCharCodes(wav, pos, pos + 4);
    final size = b.getUint32(pos + 4, Endian.little);
    final body = pos + 8;
    if (id == 'fmt ' && body + 12 <= wav.length) {
      byteRate = b.getUint32(body + 8, Endian.little);
    } else if (id == 'data') {
      final dataLen = size.clamp(0, wav.length - body);
      return byteRate > 0 ? dataLen / byteRate : 0;
    }
    pos = body + size + (size & 1);
  }
  return 0;
}
