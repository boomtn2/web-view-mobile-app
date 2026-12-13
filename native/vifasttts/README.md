# Giọng ViFastTts

Giọng **Ngọc Huyền** của [ViFastTts](https://github.com/vifast-oss/ViFastTts) chạy trên máy,
cạnh các giọng Piper của sherpa-onnx. Chỉ có trên Android và iOS.

| Thành phần | Vị trí |
|---|---|
| Model ONNX: `acoustic.onnx` (30 MB) + `vocoder.onnx` (52 MB) | `assets/tts/vifasttts-ngochuyen/` |
| Android: C ABI (dùng ORT 1.28 của sherpa-onnx) | `android/app/src/main/jniLibs/<abi>/libvifasttts_ffi.so` |
| iOS: framework động (ORT 1.30 link tĩnh bên trong) | `ios/vifasttts/vifasttts.xcframework` |
| Binding Dart | `lib/features/tts/data/vifast/vifast_ffi.dart` |
| Tổng hợp (isolate) | `lib/features/tts/data/sherpa/sherpa_worker.dart` |

Commit ViFastTts đang dùng: `3b0265257bf7650cd2c0869b1dda6895f8aa275d` (v0.3.5).

## Model ONNX và ONNX Runtime

Giống các giọng Piper trong `assets/tts/`, giọng này là file ONNX rời (`voice.json`:
`{"engine":"vifast","model":"acoustic.onnx","vocoder":"vocoder.onnx"}`), giải nén từ bundle
`n0-ngochuyen.vfts` (sha256 ghi trong `LICENSE.md` của giọng). Hai model không chạy thẳng
bằng sherpa-onnx được: acoustic nhận 7 đặc trưng/âm tiết do frontend tiếng Việt của ViFastTts
tạo ra (chuẩn hoá số, ngày, viết tắt, từ tiếng Anh, ranh giới câu...), vocoder trả phổ cần
làm nét mel + ISTFT. Phần đó nằm trong thư viện Rust (`vifasttts_engine_new(acoustic, vocoder)`);
dữ liệu frontend build sẵn trong thư viện nên kết quả giống hệt khi nạp `.vfts`.

- **Android:** không đóng gói ORT riêng. Model dùng opset 18, nên Rust build với C API mức 28
  và nạp `libonnxruntime.so` (1.28) của sherpa-onnx theo đường dẫn trong `VIFASTT_ORT_DYLIB`
  (Dart đặt bằng `setenv` trước khi mở thư viện). `build.gradle.kts` bật `useLegacyPackaging`
  để thư viện native được giải nén ra `nativeLibraryDir`; `MainActivity` trả đường dẫn đó qua
  kênh `webview/native`. ORT mới hơn vẫn hỗ trợ API cũ, nên nâng sherpa_onnx không phải build lại
  (chỉ cần ORT ≥ 1.28).
- **iOS:** sherpa-onnx gói ORT bên trong `SherpaOnnxC.xcframework`, không dùng chung được, nên
  ORT 1.30 link tĩnh vào `vifasttts.framework`; framework chỉ xuất các hàm `vifasttts_*`.

## Build lại

### Android (Windows / macOS / Linux)

```bash
rustup toolchain install 1.99.1
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
cargo install cargo-ndk
ANDROID_NDK_HOME=$ANDROID_HOME/ndk/28.2.13676358 native/vifasttts/build_android.sh
```

Trên Windows: dùng toolchain `1.99.1-x86_64-pc-windows-gnu` (không cần Visual Studio) và đặt
`bin/` của một bộ MinGW-w64 đầy đủ (vd. winlibs, cần `as.exe` + `dlltool.exe`) lên `PATH`.

### iOS (macOS + Xcode)

```bash
native/vifasttts/build_ios.sh     # tạo ios/vifasttts/vifasttts.xcframework
cd ios && pod install
```

Podfile chỉ thêm pod `vifasttts` khi đã có xcframework; chưa build thì app iOS vẫn chạy,
giọng ViFastTts tự ẩn. Nếu không tải được ORT iOS, tải tay gói `onnxruntime-c` 1.30.0 rồi
chạy `ORT_XCFRAMEWORK=/đường/dẫn/onnxruntime.xcframework native/vifasttts/build_ios.sh`.

## Giấy phép

Code ViFastTts: MIT hoặc Apache-2.0. **Model Ngọc Huyền dựng từ dataset CC BY-NC 4.0: chỉ
dùng phi thương mại**, không giả giọng; cần xử lý trước khi phát hành lên store.
