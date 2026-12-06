#!/usr/bin/env bash
# build-ios.sh — build libZKGuard.a v2 trên macOS (Xcode command line tools)
#
#   chmod +x build-ios.sh && ./build-ios.sh
#
# Kết quả:
#   build/libZKGuard.a       (arm64 + arm64e, máy thật)
#   build/libZKGuard-sim.a   (arm64 + x86_64, simulator)
#
# Lưu ý bảo mật: -fvisibility=hidden ẩn toàn bộ symbol nội bộ, chỉ 13 hàm ZKG*
# (khai báo ZKG_API trong header) được export. strip -S bỏ bảng debug.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

OUT="$ROOT/build"
rm -rf "$OUT"
mkdir -p "$OUT/device" "$OUT/sim"

MIN_IOS="13.0"
CFLAGS_COMMON=(
  -O2 -fPIC -fvisibility=hidden -fstack-protector-strong
  -D_FORTIFY_SOURCE=2 -Wall -Wno-unused-parameter -Wno-deprecated-declarations
)
SRC_C=(src/zkg_sha256.c src/zkg_json.c src/zkg_macho.c src/zkg_env.c src/zkg_strings.c src/zkg_core.c)
SRC_M=(src/zkg_bridge.m)

build_slice() {
  local sdk="$1" arch="$2" outdir="$3" minflag="$4"
  local out="$outdir/$arch"
  mkdir -p "$out"
  for f in "${SRC_C[@]}"; do
    xcrun -sdk "$sdk" clang -arch "$arch" "$minflag" "${CFLAGS_COMMON[@]}" \
      -std=c99 -c "$f" -o "$out/$(basename "${f%.c}").o"
  done
  for f in "${SRC_M[@]}"; do
    xcrun -sdk "$sdk" clang -arch "$arch" "$minflag" "${CFLAGS_COMMON[@]}" \
      -fblocks -c "$f" -o "$out/$(basename "${f%.m}").o"
  done
  xcrun libtool -static -o "$out/libZKGuard-$arch.a" "$out"/*.o
  # bỏ symbol debug/local cho gọn + khó đọc
  xcrun strip -S -x "$out/libZKGuard-$arch.a" 2>/dev/null || true
}

echo "==> Building device slices"
build_slice iphoneos arm64  "$OUT/device" "-mios-version-min=$MIN_IOS"
build_slice iphoneos arm64e "$OUT/device" "-mios-version-min=$MIN_IOS"
xcrun lipo -create "$OUT/device/arm64/libZKGuard-arm64.a" \
                    "$OUT/device/arm64e/libZKGuard-arm64e.a" \
                    -output "$OUT/libZKGuard.a"

echo "==> Building simulator slices"
build_slice iphonesimulator arm64  "$OUT/sim" "-mios-simulator-version-min=$MIN_IOS"
build_slice iphonesimulator x86_64 "$OUT/sim" "-mios-simulator-version-min=$MIN_IOS"
xcrun lipo -create "$OUT/sim/arm64/libZKGuard-arm64.a" \
                    "$OUT/sim/x86_64/libZKGuard-x86_64.a" \
                    -output "$OUT/libZKGuard-sim.a"

echo "==> Done"
xcrun lipo -info "$OUT/libZKGuard.a"
xcrun lipo -info "$OUT/libZKGuard-sim.a"

echo
echo "==> Export symbol (chỉ nên thấy ZKG*):"
xcrun nm -gU "$OUT/libZKGuard.a" 2>/dev/null | grep ' T ' || true

echo
echo "Copy build/libZKGuard.a và include/ZKGuard.h vào project."
echo "Nhớ đổi app_version mỗi lần phát hành (self-hash baseline lưu theo version)."
