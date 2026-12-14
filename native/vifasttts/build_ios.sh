#!/usr/bin/env bash
# Build ViFastTts cho iOS (chạy trên macOS có Xcode đầy đủ):
#
#   ios/vifasttts/vifasttts.xcframework
#     ios-arm64/vifasttts.framework                  (máy thật)
#     ios-arm64-simulator/vifasttts.framework        (simulator Apple Silicon)
#
# Mỗi framework là thư viện ĐỘNG gồm Rust (crate vifasttts-ffi) + ONNX Runtime
# 1.30 link tĩnh bên trong, chỉ xuất các hàm `vifasttts_*`. sherpa-onnx trong app
# mang ORT 1.28 riêng; giấu symbol ORT của ViFastTts để hai bản không đè nhau.
# Dart mở bằng DynamicLibrary.open('vifasttts.framework/vifasttts').
#
# Cần: Xcode, rustup (toolchain 1.99.1). ORT iOS: script tự tải gói
# onnxruntime-c 1.30.0, hoặc đặt ORT_XCFRAMEWORK=/đường/dẫn/onnxruntime.xcframework.
#
# Sau khi build: cd ios && pod install
set -euo pipefail

VIFAST_REPO="https://github.com/vifast-oss/ViFastTts.git"
VIFAST_REV="3b0265257bf7650cd2c0869b1dda6895f8aa275d"
ORT_VERSION="1.30.0" # crate ort của ViFastTts trên iOS dùng api-30
MIN_IOS="15.1"       # tối thiểu của onnxruntime-c 1.30
NAME="vifasttts"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="$(cd "$HERE/../.." && pwd)"
OUT="$APP/ios/vifasttts/$NAME.xcframework"
WORK="${WORK:-$HERE/.build}"
SRC="$WORK/ViFastTts"
STAGE="$WORK/ios"

xcodebuild -version >/dev/null 2>&1 || { echo "Cần Xcode đầy đủ (sudo xcode-select -s /Applications/Xcode.app)" >&2; exit 2; }
mkdir -p "$WORK"

# 1) Mã nguồn ViFastTts, ghim đúng commit đã thử trên Android.
if [ ! -d "$SRC/.git" ]; then
  git clone --filter=blob:none "$VIFAST_REPO" "$SRC"
fi
git -C "$SRC" fetch --quiet origin "$VIFAST_REV" || true
git -C "$SRC" checkout --quiet "$VIFAST_REV"

# 2) ONNX Runtime iOS (framework tĩnh).
ORT="${ORT_XCFRAMEWORK:-}"
if [ -z "$ORT" ]; then
  zip="$WORK/pod-archive-onnxruntime-c-$ORT_VERSION.zip"
  [ -f "$zip" ] || curl -sSfL -o "$zip" "https://download.onnxruntime.ai/pod-archive-onnxruntime-c-$ORT_VERSION.zip"
  rm -rf "$WORK/ort-ios" && mkdir -p "$WORK/ort-ios"
  unzip -q "$zip" -d "$WORK/ort-ios"
  ORT="$(find "$WORK/ort-ios" -maxdepth 2 -name 'onnxruntime.xcframework' -type d | head -1)"
fi
[ -d "$ORT" ] || { echo "Không thấy onnxruntime.xcframework" >&2; exit 2; }
ort_slice() { # $1: ios-arm64 | simulator
  local d
  if [ "$1" = simulator ]; then
    d="$(find "$ORT" -maxdepth 1 -type d -name 'ios-*simulator' | head -1)"
  else
    d="$(find "$ORT" -maxdepth 1 -type d -name 'ios-arm64' | head -1)"
  fi
  [ -n "$d" ] || { echo "ORT thiếu slice $1 trong $ORT" >&2; exit 2; }
  echo "$d/onnxruntime.framework/onnxruntime"
}

# 3) Rust staticlib cho máy thật và simulator.
TARGETS=(aarch64-apple-ios aarch64-apple-ios-sim)
rustup target add --toolchain 1.99.1 "${TARGETS[@]}" >/dev/null
for t in "${TARGETS[@]}"; do
  (cd "$SRC/rust" && IPHONEOS_DEPLOYMENT_TARGET="$MIN_IOS" \
    ORT_IOS_XCFWK_PATH="$ORT" cargo rustc --release -p vifasttts-ffi --target "$t" --crate-type staticlib)
done
rust_lib() { echo "$SRC/rust/target/$1/release/libvifasttts_ffi.a"; }

# 4) Ghép thành thư viện động, chỉ xuất vifasttts_*.
rm -rf "$STAGE" && mkdir -p "$STAGE"
# Xcode 16's nm can report a non-zero status for newer LLVM metadata emitted
# by Rust while still printing all exported C symbols. Keep the symbols, then
# validate that the resulting export list is non-empty below.
nm -gU "$(rust_lib aarch64-apple-ios)" 2>/dev/null | awk '$3 ~ /^_vifasttts_/ {print $3}' | sort -u > "$STAGE/exports.txt" || true
[ -s "$STAGE/exports.txt" ] || { echo "Không tìm thấy symbol vifasttts_*" >&2; exit 1; }

link_dylib() { # $1 sdk, $2 arch, $3 rust target, $4 ort binary, $5 output
  local target_flag
  if [ "$1" = iphonesimulator ]; then target_flag="-target $2-apple-ios$MIN_IOS-simulator"; else target_flag="-target $2-apple-ios$MIN_IOS"; fi
  # ORT là framework tĩnh nhiều kiến trúc: tách đúng kiến trúc trước khi link.
  local ort_thin="$STAGE/ort-$1-$2.a"
  if lipo -info "$4" | grep -q 'Non-fat'; then cp "$4" "$ort_thin"; else lipo "$4" -thin "$2" -output "$ort_thin"; fi
  xcrun -sdk "$1" clang $target_flag -dynamiclib \
    -install_name "@rpath/$NAME.framework/$NAME" \
    -Wl,-force_load,"$(rust_lib "$3")" \
    "$ort_thin" \
    -Wl,-exported_symbols_list,"$STAGE/exports.txt" \
    -Wl,-dead_strip \
    -lc++ -lresolv \
    -framework CoreFoundation -framework Foundation -framework Network -framework Security \
    -framework SystemConfiguration -framework UIKit -weak_framework CoreML \
    -o "$5"
}

make_framework() { # $1 dir, $2 platform (iPhoneOS | iPhoneSimulator), rest: dylibs to lipo
  local dir="$1/$NAME.framework" platform="$2"
  shift 2
  mkdir -p "$dir"
  if [ "$#" -eq 1 ]; then
    cp "$1" "$dir/$NAME"
  else
    lipo -create "$@" -output "$dir/$NAME"
  fi
  cat > "$dir/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleExecutable</key><string>$NAME</string>
  <key>CFBundleIdentifier</key><string>org.vifast.$NAME</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleShortVersionString</key><string>0.3.5</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleSupportedPlatforms</key><array><string>$platform</string></array>
  <key>MinimumOSVersion</key><string>$MIN_IOS</string>
</dict>
</plist>
PLIST
}

ORT_DEVICE="$(ort_slice ios-arm64)"
ORT_SIM="$(ort_slice simulator)"
link_dylib iphoneos arm64 aarch64-apple-ios "$ORT_DEVICE" "$STAGE/device-arm64.dylib"
link_dylib iphonesimulator arm64 aarch64-apple-ios-sim "$ORT_SIM" "$STAGE/sim-arm64.dylib"
make_framework "$STAGE/device" iPhoneOS "$STAGE/device-arm64.dylib"
make_framework "$STAGE/sim" iPhoneSimulator "$STAGE/sim-arm64.dylib"

# Kiểm tra: không lộ symbol ORT ra ngoài.
if nm -gU "$STAGE/device/$NAME.framework/$NAME" | grep -q 'OrtGetApiBase'; then
  echo "Lỗi: symbol ORT bị xuất ra ngoài framework" >&2
  exit 1
fi

rm -rf "$OUT"
xcodebuild -create-xcframework \
  -framework "$STAGE/device/$NAME.framework" \
  -framework "$STAGE/sim/$NAME.framework" \
  -output "$OUT"
echo "Xong: $OUT"
echo "Tiếp theo: cd ios && pod install"
