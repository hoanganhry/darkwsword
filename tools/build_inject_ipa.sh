#!/usr/bin/env bash
# Build dylib (Theos) roi inject thang vao .ipa cua game
# -> ra 1 app modded co san ESP/aim, cai nhu app binh thuong.
#
#   ./tools/build_inject_ipa.sh /duong/dan/Game.ipa
#   ./tools/build_inject_ipa.sh Game.ipa --bundle-id com.darksword.cow \
#                                      --name "COW DS"
#
# Can: Theos + iOS SDK (macOS hoac Linux). .ipa phai la ban da decrypt
# (dung ban tai tu App Store thi binary bi ma hoa, khong doc memory duoc).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export THEOS="${THEOS:-$HOME/theos}"

IPA="${1:-}"
shift || true
if [ -z "$IPA" ] || [ ! -f "$IPA" ]; then
  echo "Dung: $0 <Game.ipa> [--bundle-id xxx] [--name 'Ten']"
  exit 1
fi
if [ ! -d "$THEOS" ]; then
  echo "Chua co Theos (dat THEOS=/duong/dan/theos). Xem docs/BUILD_APP.md"
  exit 1
fi

mkdir -p "$ROOT/build"
cd "$ROOT/ios"

echo "[1/3] build dylib..."
make clean >/dev/null 2>&1 || true
make FINALPACKAGE=1

DYLIB="$(find "$ROOT/ios/.theos" -name 'DarkSword.dylib' -type f | head -n 1 || true)"
if [ -z "$DYLIB" ]; then
  DYLIB="$(find "$ROOT/app/../ios" -name 'DarkSword.dylib' -type f | head -n 1 || true)"
fi
if [ -z "$DYLIB" ]; then
  echo "Khong thay DarkSword.dylib - xem loi build o tren."
  exit 1
fi
echo "      $DYLIB"

OUT="$ROOT/build/$(basename "${IPA%.ipa}")-DarkSword.ipa"
echo "[2/3] inject vao $IPA"
python3 "$ROOT/tools/build_ipa.py" inject --ipa "$IPA" --dylib "$DYLIB" --out "$OUT" "$@"

echo "[3/3] xong"
cat <<EOF

XONG: $OUT

Cai: TrollStore / Sideloadly / AltStore (keo file .ipa vao).
Neu tu ky bang ldid:
  unzip -o "$OUT" -d /tmp/ds && \\
  ldid -S"$ROOT/ios/DarkSword.entitlements" "/tmp/ds/Payload/$(basename "${IPA%.ipa}").app/$(basename "${IPA%.ipa}")"
EOF
