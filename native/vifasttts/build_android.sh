#!/usr/bin/env bash
# Build thư viện ViFastTts cho Android: android/app/src/main/jniLibs/<abi>/libvifasttts_ffi.so
#
# Không đóng gói ONNX Runtime riêng: Rust nạp động libonnxruntime.so (1.28) mà
# sherpa-onnx đã có sẵn trong APK. ViFastTts gốc đòi C API mức 31 (ORT ≥ 1.31),
# nhưng model của nó chỉ dùng opset 18 nên script hạ crate `ort` xuống api-28.
# Khi nâng sherpa_onnx: ORT mới vẫn hỗ trợ API cũ, chỉ cần ORT ≥ 1.28.
#
# Cần: rustup (toolchain 1.99.1 + target Android), cargo-ndk, Android NDK.
#   rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
#   cargo install cargo-ndk
# Windows: dùng toolchain *-windows-gnu và có MinGW-w64 (as.exe, dlltool.exe) trên PATH.
set -euo pipefail

VIFAST_REPO="https://github.com/vifast-oss/ViFastTts.git"
VIFAST_REV="3b0265257bf7650cd2c0869b1dda6895f8aa275d"
ORT_API="api-28"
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
git -C "$SRC" checkout --quiet --force "$VIFAST_REV"

# 2) Hạ mức C API của ORT (Android dùng load-dynamic) để chạy với ORT 1.28 của sherpa-onnx.
ORT_TOML="$SRC/rust/crates/adapters/outbound/ort/Cargo.toml"
perl -pi -e "s/\"load-dynamic\", \"api-\\d+\"/\"load-dynamic\", \"$ORT_API\"/" "$ORT_TOML"
grep -q "\"load-dynamic\", \"$ORT_API\"" "$ORT_TOML" || { echo "Không sửa được mức API trong $ORT_TOML" >&2; exit 1; }

# 3) Rust → libvifasttts_ffi.so cho từng ABI.
args=()
for abi in "${ABIS[@]}"; do args+=(-t "$abi"); done
(cd "$SRC/rust" && cargo ndk "${args[@]}" -P 24 -o "$OUT" build --release -p vifasttts-ffi)

# Bản cũ từng đóng gói ORT 1.31 riêng: xoá nếu còn.
for abi in "${ABIS[@]}"; do rm -f "$OUT/$abi/libvifast_ort.so"; done

echo "Xong: $OUT/{$(IFS=,; echo "${ABIS[*]}")}/libvifasttts_ffi.so"
