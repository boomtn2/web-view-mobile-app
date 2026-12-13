# Giọng ViFastTts

Giọng **Ngọc Huyền** của [ViFastTts](https://github.com/vifast-oss/ViFastTts) chạy trên máy,
cạnh các giọng Piper của sherpa-onnx. Chỉ có trên Android và iOS.

| Thành phần | Vị trí |
|---|---|
| Model `.vfts` (76 MB, acoustic + vocoder + frontend) | `assets/tts/vifasttts-ngochuyen/` |
| Android: C ABI + ONNX Runtime 1.31.1 | `android/app/src/main/jniLibs/<abi>/libvifasttts_ffi.so`, `libvifast_ort.so` |
| iOS: framework động (ORT 1.30 link tĩnh bên trong) | `ios/vifasttts/vifasttts.xcframework` |
| Binding Dart | `lib/features/tts/data/vifast/vifast_ffi.dart` |
| Tổng hợp (isolate) | `lib/features/tts/data/sherpa/sherpa_worker.dart` |

Commit ViFastTts đang dùng: `3b0265257bf7650cd2c0869b1dda6895f8aa275d` (v0.3.5).

## Vì sao cần ORT riêng

sherpa-onnx đi kèm ONNX Runtime 1.28; ViFastTts cần API ≥ 31 (Android) / 30 (iOS).

- **Android:** bản 1.31.1 được đổi tên file **và SONAME** thành `libvifast_ort.so`, nên
  hai bản ORT cùng nằm trong APK mà không thư viện nào nạp nhầm bản kia. Rust nạp ORT
  theo đường dẫn trong `VIFASTT_ORT_DYLIB` (Dart đặt bằng `setenv` trước khi mở thư viện),
  vì vậy `build.gradle.kts` bật `useLegacyPackaging` để thư viện native được giải nén ra
  `nativeLibraryDir`; `MainActivity` trả đường dẫn đó qua kênh `webview/native`.
- **iOS:** ORT link tĩnh vào `vifasttts.framework`, framework chỉ xuất các hàm
  `vifasttts_*`, nên symbol ORT của nó không đụng bản của sherpa-onnx.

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
