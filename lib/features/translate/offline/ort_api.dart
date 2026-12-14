import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// Gọi C API của ONNX Runtime qua dart:ffi, chỉ những hàm máy dịch offline cần.
///
/// Không đóng gói ORT riêng: trên Android dùng `libonnxruntime.so` của sherpa-onnx
/// (đã có trong app); trên máy tính (test) dùng thư viện truyền vào [OrtApi.open].
///
/// Vị trí hàm trong bảng `OrtApi` lấy từ `onnxruntime_c_api.h` (bảng chỉ thêm vào
/// cuối qua các phiên bản, nên vị trí cố định). Mọi lời gọi đều đồng bộ: chỉ dùng
/// trong isolate riêng.
class OrtApi {
  OrtApi._(this._api);

  /// Mức C API yêu cầu: ORT ≥ 1.17 đều có (sherpa-onnx đang dùng 1.28).
  static const apiVersion = 17;

  // Vị trí trong struct OrtApi.
  static const _getErrorMessage = 2;
  static const _createEnv = 3;
  static const _createSession = 7;
  static const _createSessionFromArray = 8;
  static const _run = 9;
  static const _createSessionOptions = 10;
  static const _setGraphOptimizationLevel = 23;
  static const _setIntraOpNumThreads = 24;
  static const _setInterOpNumThreads = 25;
  static const _createTensorWithData = 49;
  static const _getTensorMutableData = 51;
  static const _getDimensionsCount = 61;
  static const _getDimensions = 62;
  static const _getTensorTypeAndShape = 65;
  static const _createCpuMemoryInfo = 69;
  static const _releaseStatus = 93;
  static const _releaseSession = 95;
  static const _releaseValue = 96;
  static const _releaseTypeAndShape = 99;
  static const _releaseSessionOptions = 100;

  static const typeFloat = 1;
  static const typeInt64 = 7;
  static const typeBool = 9;

  final Pointer<Pointer<Void>> _api;
  late final Pointer<Void> _env = _makeEnv();
  late final Pointer<Void> _memInfo = _makeMemInfo();

  static OrtApi? _instance;

  /// Mở ONNX Runtime ở [libraryPath] (một lần mỗi isolate).
  static OrtApi open(String libraryPath) {
    final existing = _instance;
    if (existing != null) return existing;
    final lib = DynamicLibrary.open(libraryPath);
    final base = lib.lookupFunction<Pointer<Pointer<Void>> Function(), Pointer<Pointer<Void>> Function()>(
      'OrtGetApiBase',
    )();
    final getApi = base[0]
        .cast<NativeFunction<Pointer<Pointer<Void>> Function(Uint32)>>()
        .asFunction<Pointer<Pointer<Void>> Function(int)>();
    final api = getApi(apiVersion);
    if (api == nullptr) throw const OrtException('ONNX Runtime quá cũ (cần C API $apiVersion)');
    return _instance = OrtApi._(api);
  }

  Pointer<NativeFunction<N>> _p<N extends Function>(int index) => _api[index].cast<NativeFunction<N>>();

  /// Ném lỗi nếu [status] khác null.
  void _check(Pointer<Void> status) {
    if (status == nullptr) return;
    final msg = _p<Pointer<Utf8> Function(Pointer<Void>)>(_getErrorMessage)
        .asFunction<Pointer<Utf8> Function(Pointer<Void>)>()(status)
        .toDartString();
    _p<Void Function(Pointer<Void>)>(_releaseStatus).asFunction<void Function(Pointer<Void>)>()(status);
    throw OrtException(msg);
  }

  Pointer<Void> _makeEnv() {
    final out = calloc<Pointer<Void>>();
    final id = 'offline-mt'.toNativeUtf8();
    try {
      _check(
        _p<Pointer<Void> Function(Int32, Pointer<Utf8>, Pointer<Pointer<Void>>)>(_createEnv)
            .asFunction<Pointer<Void> Function(int, Pointer<Utf8>, Pointer<Pointer<Void>>)>()(
          3,
          id,
          out,
        ), // 3 = ORT_LOGGING_LEVEL_ERROR
      );
      return out.value;
    } finally {
      calloc.free(out);
      malloc.free(id);
    }
  }

  Pointer<Void> _makeMemInfo() {
    final out = calloc<Pointer<Void>>();
    try {
      _check(
        _p<Pointer<Void> Function(Int32, Int32, Pointer<Pointer<Void>>)>(_createCpuMemoryInfo)
            .asFunction<Pointer<Void> Function(int, int, Pointer<Pointer<Void>>)>()(
          1,
          0,
          out,
        ), // OrtArenaAllocator, OrtMemTypeDefault
      );
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  /// Nạp model ONNX từ file [path], dùng [threads] luồng cho mỗi phép tính.
  OrtSession load(String path, {int threads = 4}) {
    final opts = calloc<Pointer<Void>>();
    final out = calloc<Pointer<Void>>();
    try {
      _check(
        _p<Pointer<Void> Function(Pointer<Pointer<Void>>)>(_createSessionOptions)
            .asFunction<Pointer<Void> Function(Pointer<Pointer<Void>>)>()(opts),
      );
      final o = opts.value;
      _check(
        _p<Pointer<Void> Function(Pointer<Void>, Int32)>(_setIntraOpNumThreads)
            .asFunction<Pointer<Void> Function(Pointer<Void>, int)>()(o, threads),
      );
      _check(
        _p<Pointer<Void> Function(Pointer<Void>, Int32)>(_setInterOpNumThreads)
            .asFunction<Pointer<Void> Function(Pointer<Void>, int)>()(o, 1),
      );
      _check(
        _p<Pointer<Void> Function(Pointer<Void>, Int32)>(_setGraphOptimizationLevel)
            .asFunction<Pointer<Void> Function(Pointer<Void>, int)>()(o, 99), // ORT_ENABLE_ALL
      );
      if (Platform.isWindows) {
        // Đường dẫn trên Windows là wchar_t: nạp từ bộ nhớ cho đơn giản.
        final bytes = File(path).readAsBytesSync();
        final buf = malloc<Uint8>(bytes.length);
        try {
          buf.asTypedList(bytes.length).setAll(0, bytes);
          _check(
            _p<Pointer<Void> Function(Pointer<Void>, Pointer<Uint8>, Size, Pointer<Void>, Pointer<Pointer<Void>>)>(
                  _createSessionFromArray,
                )
                .asFunction<
                  Pointer<Void> Function(Pointer<Void>, Pointer<Uint8>, int, Pointer<Void>, Pointer<Pointer<Void>>)
                >()(_env, buf, bytes.length, o, out),
          );
        } finally {
          malloc.free(buf);
        }
      } else {
        final p = path.toNativeUtf8();
        try {
          _check(
            _p<Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Void>, Pointer<Pointer<Void>>)>(
              _createSession,
            ).asFunction<Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Void>, Pointer<Pointer<Void>>)>()(
              _env,
              p,
              o,
              out,
            ),
          );
        } finally {
          malloc.free(p);
        }
      }
      _p<Void Function(Pointer<Void>)>(_releaseSessionOptions).asFunction<void Function(Pointer<Void>)>()(o);
      return OrtSession._(this, out.value);
    } finally {
      calloc.free(opts);
      calloc.free(out);
    }
  }

  /// Tensor từ dữ liệu [data] (Int64List / Float32List / Uint8List cho bool) với [shape].
  /// Dữ liệu được chép sang bộ nhớ native, giải phóng cùng tensor.
  OrtTensor tensor(TypedData data, List<int> shape) {
    final type = switch (data) {
      Float32List() => typeFloat,
      Int64List() => typeInt64,
      Uint8List() => typeBool,
      _ => throw ArgumentError('kiểu tensor không hỗ trợ'),
    };
    final bytes = data.lengthInBytes;
    final buf = malloc<Uint8>(bytes == 0 ? 1 : bytes);
    if (bytes > 0) buf.asTypedList(bytes).setAll(0, data.buffer.asUint8List(data.offsetInBytes, bytes));
    final dims = malloc<Int64>(shape.length);
    final out = calloc<Pointer<Void>>();
    try {
      for (var i = 0; i < shape.length; i++) {
        dims[i] = shape[i];
      }
      _check(
        _p<
              Pointer<Void> Function(
                Pointer<Void>,
                Pointer<Uint8>,
                Size,
                Pointer<Int64>,
                Size,
                Int32,
                Pointer<Pointer<Void>>,
              )
            >(_createTensorWithData)
            .asFunction<
              Pointer<Void> Function(
                Pointer<Void>,
                Pointer<Uint8>,
                int,
                Pointer<Int64>,
                int,
                int,
                Pointer<Pointer<Void>>,
              )
            >()(_memInfo, buf, bytes, dims, shape.length, type, out),
      );
      return OrtTensor._(this, out.value, buf);
    } catch (_) {
      malloc.free(buf);
      rethrow;
    } finally {
      malloc.free(dims);
      calloc.free(out);
    }
  }

  void _releaseValueFn(Pointer<Void> v) =>
      _p<Void Function(Pointer<Void>)>(_releaseValue).asFunction<void Function(Pointer<Void>)>()(v);
}

class OrtException implements Exception {
  const OrtException(this.message);
  final String message;

  @override
  String toString() => 'ONNX Runtime: $message';
}

/// Một giá trị tensor của ORT. Gọi [release] khi xong.
class OrtTensor {
  OrtTensor._(this._ort, this.ptr, [this._buffer]);

  final OrtApi _ort;
  final Pointer<Void> ptr;

  /// Bộ nhớ dữ liệu do ta cấp (tensor đầu vào); null với tensor ORT trả về.
  final Pointer<Uint8>? _buffer;
  bool _released = false;

  List<int> get shape {
    final info = calloc<Pointer<Void>>();
    final count = calloc<Size>();
    try {
      _ort._check(
        _ort
            ._p<Pointer<Void> Function(Pointer<Void>, Pointer<Pointer<Void>>)>(OrtApi._getTensorTypeAndShape)
            .asFunction<Pointer<Void> Function(Pointer<Void>, Pointer<Pointer<Void>>)>()(ptr, info),
      );
      _ort._check(
        _ort
            ._p<Pointer<Void> Function(Pointer<Void>, Pointer<Size>)>(OrtApi._getDimensionsCount)
            .asFunction<Pointer<Void> Function(Pointer<Void>, Pointer<Size>)>()(info.value, count),
      );
      final n = count.value;
      final dims = calloc<Int64>(n == 0 ? 1 : n);
      try {
        _ort._check(
          _ort
              ._p<Pointer<Void> Function(Pointer<Void>, Pointer<Int64>, Size)>(OrtApi._getDimensions)
              .asFunction<Pointer<Void> Function(Pointer<Void>, Pointer<Int64>, int)>()(info.value, dims, n),
        );
        return [for (var i = 0; i < n; i++) dims[i]];
      } finally {
        calloc.free(dims);
        _ort._p<Void Function(Pointer<Void>)>(OrtApi._releaseTypeAndShape).asFunction<void Function(Pointer<Void>)>()(
          info.value,
        );
      }
    } finally {
      calloc.free(info);
      calloc.free(count);
    }
  }

  Pointer<Void> get _data {
    final out = calloc<Pointer<Void>>();
    try {
      _ort._check(
        _ort
            ._p<Pointer<Void> Function(Pointer<Void>, Pointer<Pointer<Void>>)>(OrtApi._getTensorMutableData)
            .asFunction<Pointer<Void> Function(Pointer<Void>, Pointer<Pointer<Void>>)>()(ptr, out),
      );
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  /// Dữ liệu float (xem trực tiếp bộ nhớ của tensor, hợp lệ tới khi [release]).
  Float32List floats(int count) => _data.cast<Float>().asTypedList(count);

  void release() {
    if (_released) return;
    _released = true;
    _ort._releaseValueFn(ptr);
    final b = _buffer;
    if (b != null) malloc.free(b);
  }
}

/// Một model đã nạp.
class OrtSession {
  OrtSession._(this._ort, this._ptr);

  final OrtApi _ort;
  Pointer<Void> _ptr;

  /// Chạy model với [inputs] (tên → tensor), trả về các đầu ra [outputNames] theo thứ tự.
  List<OrtTensor> run(Map<String, OrtTensor> inputs, List<String> outputNames) {
    final names = inputs.keys.toList();
    final inNames = calloc<Pointer<Utf8>>(names.length);
    final inValues = calloc<Pointer<Void>>(names.length);
    final outNames = calloc<Pointer<Utf8>>(outputNames.length);
    final outValues = calloc<Pointer<Void>>(outputNames.length);
    try {
      for (var i = 0; i < names.length; i++) {
        inNames[i] = names[i].toNativeUtf8();
        inValues[i] = inputs[names[i]]!.ptr;
      }
      for (var i = 0; i < outputNames.length; i++) {
        outNames[i] = outputNames[i].toNativeUtf8();
      }
      _ort._check(
        _ort
            ._p<
              Pointer<Void> Function(
                Pointer<Void>,
                Pointer<Void>,
                Pointer<Pointer<Utf8>>,
                Pointer<Pointer<Void>>,
                Size,
                Pointer<Pointer<Utf8>>,
                Size,
                Pointer<Pointer<Void>>,
              )
            >(OrtApi._run)
            .asFunction<
              Pointer<Void> Function(
                Pointer<Void>,
                Pointer<Void>,
                Pointer<Pointer<Utf8>>,
                Pointer<Pointer<Void>>,
                int,
                Pointer<Pointer<Utf8>>,
                int,
                Pointer<Pointer<Void>>,
              )
            >()(_ptr, nullptr, inNames, inValues, names.length, outNames, outputNames.length, outValues),
      );
      return [for (var i = 0; i < outputNames.length; i++) OrtTensor._(_ort, outValues[i])];
    } finally {
      for (var i = 0; i < names.length; i++) {
        malloc.free(inNames[i]);
      }
      for (var i = 0; i < outputNames.length; i++) {
        malloc.free(outNames[i]);
      }
      calloc.free(inNames);
      calloc.free(inValues);
      calloc.free(outNames);
      calloc.free(outValues);
    }
  }

  void release() {
    if (_ptr == nullptr) return;
    _ort._p<Void Function(Pointer<Void>)>(OrtApi._releaseSession).asFunction<void Function(Pointer<Void>)>()(_ptr);
    _ptr = nullptr;
  }
}
