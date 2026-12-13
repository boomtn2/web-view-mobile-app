#!/usr/bin/env bash
# Build thư viện ViFastTts cho Android, đặt vào android/app/src/main/jniLibs/<abi>/:
#
#   libvifasttts_ffi.so  C ABI của ViFastTts (Rust, crate vifasttts-ffi)
#   libvifast_ort.so     ONNX Runtime 1.31.1 (Rust nạp động, cần API ≥ 31)
#
# sherpa-onnx trong app đã có libonnxruntime.so bản 1.28 nên bản 1.31.1 được
# đổi cả tên file lẫn SONAME thành libvifast_ort.so: hai bản cùng nằm trong APK,
# không thư viện nào nạp nhầm bản của bên kia.
#
# Cần: rustup (toolchain 1.99.1 + target Android), cargo-ndk, Android NDK.
#   rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
#   cargo install cargo-ndk
# Windows: dùng toolchain *-windows-gnu và có MinGW-w64 (as.exe, dlltool.exe) trên PATH.
set -euo pipefail

VIFAST_REPO="https://github.com/vifast-oss/ViFastTts.git"
VIFAST_REV="3b0265257bf7650cd2c0869b1dda6895f8aa275d"
ORT_VERSION="1.31.1"
ABIS=(arm64-v8a armeabi-v7a x86_64)

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="$(cd "$HERE/../.." && pwd)"
OUT="$APP/android/app/src/main/jniLibs"
WORK="${WORK:-$HERE/.build}"
SRC="$WORK/ViFastTts"

: "${ANDROID_NDK_HOME:?Đặt ANDROID_NDK_HOME (vd. \$ANDROID_HOME/ndk/28.2.13676358)}"
mkdir -p "$WORK" "$OUT"

# 1) Mã nguồn ViFastTts, ghim đúng commit đã thử.
if [ ! -d "$SRC/.git" ]; then
  git clone --filter=blob:none "$VIFAST_REPO" "$SRC"
fi
git -C "$SRC" fetch --quiet origin "$VIFAST_REV" || true
git -C "$SRC" checkout --quiet "$VIFAST_REV"

# 2) Rust → libvifasttts_ffi.so cho từng ABI.
args=()
for abi in "${ABIS[@]}"; do args+=(-t "$abi"); done
(cd "$SRC/rust" && cargo ndk "${args[@]}" -P 24 -o "$OUT" build --release -p vifasttts-ffi)

# 3) ONNX Runtime Android từ Maven, đổi tên + SONAME.
AAR="$WORK/onnxruntime-android-$ORT_VERSION.aar"
if [ ! -f "$AAR" ]; then
  curl -sSfL -o "$AAR" \
    "https://repo1.maven.org/maven2/com/microsoft/onnxruntime/onnxruntime-android/$ORT_VERSION/onnxruntime-android-$ORT_VERSION.aar"
fi
X="$WORK/ort-$ORT_VERSION"
rm -rf "$X"
mkdir -p "$X"
if command -v unzip >/dev/null; then
  unzip -q "$AAR" 'jni/*' -d "$X"
else
  # Git Bash trên Windows không có unzip.
  cp "$AAR" "$X/ort.zip"
  powershell.exe -NoProfile -Command "Expand-Archive -Path '$(cygpath -w "$X/ort.zip")' -DestinationPath '$(cygpath -w "$X")' -Force"
fi
for abi in "${ABIS[@]}"; do
  dst="$OUT/$abi/libvifast_ort.so"
  cp "$X/jni/$abi/libonnxruntime.so" "$dst"
  # "libonnxruntime.so\0" (18 byte) → "libvifast_ort.so\0\0" (18 byte): giữ nguyên độ dài.
  perl -0777 -pi -e 's/libonnxruntime\.so\x00/libvifast_ort.so\x00\x00/ or die "không thấy SONAME\n"' "$dst"
done

echo "Xong: $OUT/{$(IFS=,; echo "${ABIS[*]}")}/{libvifasttts_ffi.so,libvifast_ort.so}"
