#!/usr/bin/env bash
# Build app DarkSword thanh .ipa (chay tren macOS hoac Linux co Theos)
#
#   ./tools/build_app_ipa.sh
#   -> build/DarkSword.ipa
#
# Can: THEOS (macOS/Linux), Xcode command line tools / clang + iOS SDK.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export THEOS="${THEOS:-$HOME/theos}"

if [ ! -d "$THEOS" ]; then
  cat <<EOF
Chua co Theos. Cai tren macOS:
  bash -c "\$(curl -fsSL https://raw.githubusercontent.com/theos/theos/master/bin/install-theos)"
Hoac dat bien moi truong THEOS=/duong/dan/theos
EOF
  exit 1
fi

mkdir -p "$ROOT/build"
cd "$ROOT/app"

echo "[1/3] theos build app..."
make clean >/dev/null 2>&1 || true
make package FINALPACKAGE=1

echo "[2/3] tim .app..."
APP="$(find "$ROOT/app/.theos/_" -maxdepth 3 -name 'DarkSword.app' -type d | head -n 1 || true)"
if [ -z "$APP" ]; then
  APP="$(find "$ROOT/app" -maxdepth 5 -name 'DarkSword.app' -type d -newer "$ROOT/app/main.m" | head -n 1 || true)"
fi
if [ -z "$APP" ]; then
  echo "Khong thay DarkSword.app - xem loi build o tren."
  exit 1
fi
echo "      $APP"

echo "[3/3] dong goi .ipa..."
python3 "$ROOT/tools/build_ipa.py" pack --app "$APP" --out "$ROOT/build/DarkSword.ipa"

cat <<EOF

XONG: $ROOT/build/DarkSword.ipa

Cai len may (chon 1):
  - TrollStore: mo .ipa bang TrollStore (giu duoc entitlement task_for_pid-allow)
  - Sideloadly / AltStore: keo .ipa vao, ky bang Apple ID cua ban
  - Jailbreak: copy .app vao /var/jb/Applications/ roi uicache

Luu y: app can quyen doc memory process khac. Neu chay tren may khong
jailbreak va khong co TrollStore, phan attach se bao "khong lay duoc task port"
-> dung cach 1 trong docs/BUILD_APP.md (inject dylib vao IPA cua game).
EOF
