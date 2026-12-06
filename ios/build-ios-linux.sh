#!/usr/bin/env bash
# build-ios-linux.sh — build libZKGuard.a trên Linux/Windows (WSL) bằng zig cc.
# Không cần Mac, không cần Xcode. Kết quả là Mach-O arm64 thật, Xcode link được.
#
#   ZIG=/duong/dan/zig ./build-ios-linux.sh
#
# Yêu cầu: zig 0.13 trở lên (tải ở ziglang.org/download).
# Kết quả:
#   build/libZKGuard.a       — arm64, máy thật (device)
#   build/libZKGuard-sim.a   — arm64 + x86_64, simulator
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

ZIG="${ZIG:-zig}"
command -v "$ZIG" >/dev/null 2>&1 || { echo "Không thấy zig. Tải ở ziglang.org/download rồi đặt ZIG=/duong/dan/zig"; exit 1; }

# Thư mục header Darwin đi kèm zig (dùng cho sys/types.h, sys/sysctl.h...)
ZIG_LIB="$("$ZIG" env | python3 -c 'import sys,json;print(json.load(sys.stdin)["lib_dir"])')"
DARWIN_INC="$ZIG_LIB/libc/include/any-macos-any"

CFLAGS=(-O2 -fPIC -fvisibility=hidden -fstack-protector-strong -D_FORTIFY_SOURCE=2 -std=c99 -isystem "$DARWIN_INC")
SRC=(src/zkg_sha256.c src/zkg_json.c src/zkg_macho.c src/zkg_env.c src/zkg_strings.c src/zkg_core.c)
OBJC=(src/zkg_bridge.m)

rm -rf build/obj-device build/obj-sim-arm64 build/obj-sim-x86 build/libZKGuard.a build/libZKGuard-sim.a
mkdir -p build/obj-device build/obj-sim-arm64 build/obj-sim-x86

build_slice() {
  local target="$1" outdir="$2"
  for f in "${SRC[@]}"; do
    "$ZIG" cc -target "$target" "${CFLAGS[@]}" -c "$f" -o "$outdir/$(basename "${f%.c}").o"
  done
  for f in "${OBJC[@]}"; do
    "$ZIG" cc -target "$target" -O2 -fPIC -fvisibility=hidden -fstack-protector-strong -fblocks -std=gnu99 -c "$f" -o "$outdir/$(basename "${f%.m}").o"
  done
}

echo "==> device arm64"
build_slice aarch64-ios build/obj-device
echo "==> simulator arm64 + x86_64"
build_slice aarch64-ios-simulator build/obj-sim-arm64
build_slice x86_64-ios-simulator build/obj-sim-x86

python3 tools/mkdarwin_ar.py build/libZKGuard.a build/obj-device/*.o
python3 tools/mkdarwin_ar.py build/_sim-arm64.a build/obj-sim-arm64/*.o
python3 tools/mkdarwin_ar.py build/_sim-x86.a build/obj-sim-x86/*.o

python3 - <<'PY'
import struct
def fat(items, out):
    blobs = [(open(p, "rb").read(), ct, cs) for p, ct, cs in items]
    off = 8 + 20 * len(blobs); offs = []
    for d, _, _ in blobs:
        o = (off + 4095) // 4096 * 4096; offs.append(o); off = o + len(d)
    b = bytearray(struct.pack(">II", 0xcafebabe, len(blobs)))
    for (d, ct, cs), o in zip(blobs, offs):
        b += struct.pack(">IIIII", ct, cs, o, len(d), 12)
    for (d, _, _), o in zip(blobs, offs):
        b += b"\0" * (o - len(b)); b += d
    open(out, "wb").write(bytes(b))
fat([("build/_sim-arm64.a", 0x0100000c, 0), ("build/_sim-x86.a", 0x01000007, 3)], "build/libZKGuard-sim.a")
PY
rm -f build/_sim-arm64.a build/_sim-x86.a
rm -rf build/obj-device build/obj-sim-arm64 build/obj-sim-x86

echo "==> Xong"
ls -la build/*.a
echo
echo "Nhớ đổi cfg.app_version mỗi lần phát hành (self-hash baseline lưu theo version)."
