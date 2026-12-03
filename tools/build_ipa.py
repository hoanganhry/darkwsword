#!/usr/bin/env python3
"""
build_ipa.py - turn a jailbreak dylib into an installable .ipa.

Two modes:

  1) inject - take a decrypted .ipa of the game, drop the dylib into
              Frameworks/ and add LC_LOAD_DYLIB to the main binary.
              -> output: <game>-DarkSword.ipa   (unsigned, sign yourself)

  2) pack   - take a built .app directory and wrap it into a .ipa
              (Payload/App.app) for Sideloadly / TrollStore / AltStore.

Usage:
    # inject dylib into game ipa
    python3 build_ipa.py inject \
        --ipa Game.ipa --dylib DarkSword.dylib \
        --out Game-DarkSword.ipa

    # change bundle id so it installs next to the original game
    python3 build_ipa.py inject --ipa Game.ipa --dylib DarkSword.dylib \
        --bundle-id com.darksword.game --out Game-DarkSword.ipa

    # pack a theos-built app
    python3 build_ipa.py pack --app .theos/_/Applications/DarkSword.app \
        --out DarkSword.ipa

Everything is done with the stdlib; signing is left to the user
(ldid -S<entitlements> / Sideloadly / TrollStore).
"""

import argparse
import os
import plistlib
import shutil
import struct
import sys
import tempfile
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from macho_inject import MachOFile, MachOError  # noqa: E402


def log(msg):
    print("[ipa] %s" % msg)


def extract_zip(zf, dest):
    """extractall() drops unix modes; binaries must stay executable."""
    root = os.path.abspath(dest)
    n = 0
    for info in zf.infolist():
        target = os.path.abspath(os.path.join(dest, info.filename))
        if not (target == root or target.startswith(root + os.sep)):
            log("skip unsafe path %s" % info.filename)
            continue
        if info.is_dir():
            os.makedirs(target, exist_ok=True)
            continue
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with zf.open(info) as src, open(target, "wb") as dst:
            shutil.copyfileobj(src, dst)
        mode = (info.external_attr >> 16) & 0o777
        if mode:
            os.chmod(target, mode)
        n += 1
    return n


def find_app(payload):
    for name in sorted(os.listdir(payload)):
        if name.endswith(".app"):
            p = os.path.join(payload, name)
            if os.path.isdir(p):
                return p
    raise SystemExit("no .app inside Payload/")


def read_plist(app_dir):
    p = os.path.join(app_dir, "Info.plist")
    with open(p, "rb") as f:
        return plistlib.load(f), p


def write_plist(d, path):
    with open(path, "wb") as f:
        plistlib.dump(d, f, fmt=plistlib.FMT_BINARY)


def strip_signatures(root):
    """Remove _CodeSignature bundles + embedded provisioning anywhere in app."""
    removed = []
    for dirpath, dirnames, filenames in os.walk(root, topdown=False):
        for d in list(dirnames):
            if d == "_CodeSignature":
                shutil.rmtree(os.path.join(dirpath, d), ignore_errors=True)
                removed.append(os.path.join(dirpath, d))
        for f in filenames:
            if f == "embedded.mobileprovision":
                os.remove(os.path.join(dirpath, f))
                removed.append(os.path.join(dirpath, f))
    return removed


def add_tree_to_zip(zf, src_root, arc_prefix=""):
    """Add a directory tree preserving unix permissions (executables matter)."""
    count = 0
    for dirpath, dirnames, filenames in os.walk(src_root):
        dirnames.sort()
        for name in sorted(filenames):
            full = os.path.join(dirpath, name)
            rel = os.path.relpath(full, src_root)
            arc = os.path.join(arc_prefix, rel) if arc_prefix else rel
            arc = arc.replace(os.sep, "/")
            st = os.stat(full)
            zi = zipfile.ZipInfo(arc, date_time=(2024, 1, 1, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = (st.st_mode & 0xFFFF) << 16
            if os.path.islink(full):
                zi.external_attr = (0o120777 & 0xFFFF) << 16
            with open(full, "rb") as f:
                zf.writestr(zi, f.read())
            count += 1
    # explicit directory entries so empty dirs survive
    for dirpath, dirnames, _ in os.walk(src_root):
        for name in sorted(dirnames):
            full = os.path.join(dirpath, name)
            rel = os.path.relpath(full, src_root)
            arc = (os.path.join(arc_prefix, rel) if arc_prefix else rel).replace(os.sep, "/")
            zi = zipfile.ZipInfo(arc + "/", date_time=(2024, 1, 1, 0, 0, 0))
            zi.external_attr = (0o40755 & 0xFFFF) << 16
            zf.writestr(zi, b"")
    return count


def mode_inject(a):
    if not os.path.isfile(a.ipa):
        sys.exit("ipa not found: %s" % a.ipa)
    if not os.path.isfile(a.dylib):
        sys.exit("dylib not found: %s (build it first: cd ios && make package)" % a.dylib)

    tmp = tempfile.mkdtemp(prefix="ds-ipa-")
    try:
        log("extract %s (%.1f MB)" % (a.ipa, os.path.getsize(a.ipa) / 1e6))
        with zipfile.ZipFile(a.ipa) as zf:
            bad = zf.testzip()
            if bad:
                sys.exit("corrupt ipa entry: %s" % bad)
            log("extracted %d entries" % extract_zip(zf, tmp))

        payload = os.path.join(tmp, "Payload")
        if not os.path.isdir(payload):
            sys.exit("not an .ipa: Payload/ missing")
        app_dir = find_app(payload)
        app_name = os.path.basename(app_dir)
        info, info_path = read_plist(app_dir)
        exe = info.get("CFBundleExecutable") or os.path.splitext(app_name)[0]
        binary = os.path.join(app_dir, exe)
        if not os.path.isfile(binary):
            sys.exit("main binary not found: %s" % binary)
        os.chmod(binary, 0o755)
        log("app %s, executable %s (%.1f MB)"
            % (app_name, exe, os.path.getsize(binary) / 1e6))

        # 1. copy dylib into Frameworks/
        fw = os.path.join(app_dir, "Frameworks")
        os.makedirs(fw, exist_ok=True)
        dylib_dst = os.path.join(fw, os.path.basename(a.dylib))
        shutil.copy2(a.dylib, dylib_dst)
        os.chmod(dylib_dst, 0o755)
        log("copied dylib -> Frameworks/%s" % os.path.basename(dylib_dst))

        # 2. inject load command
        install_path = a.install_path or ("@executable_path/Frameworks/%s"
                                          % os.path.basename(dylib_dst))
        try:
            m = MachOFile(binary)
            before = m.dylibs()
            res = m.inject(install_path, a.weak)
            m.save()
        except MachOError as e:
            sys.exit("inject failed: %s\n"
                     "Goi y: game binary nay khong co header padding. Dung ban .ipa "
                     "khac, hoac chen dylib bang Theos/optool tren macOS." % e)
        log("injected %s (%d slice, %s)" % (install_path, len(m.slices), res))
        log("dylibs now: %s" % (m.dylibs(),))
        if not m.dylibs() or m.dylibs() == before:
            sys.exit("injection did not take effect")

        # 3. optional bundle id / name change (cai song song voi game goc)
        if a.bundle_id:
            info["CFBundleIdentifier"] = a.bundle_id
            write_plist(info, info_path)
            log("bundle id -> %s" % a.bundle_id)
        if a.display_name:
            info["CFBundleDisplayName"] = a.display_name
            info["CFBundleName"] = a.display_name
            write_plist(info, info_path)
            log("display name -> %s" % a.display_name)

        # 4. strip stale signatures
        removed = strip_signatures(app_dir)
        log("stripped %d signature path(s)" % len(removed))

        # 5. repack
        out = a.out or (os.path.splitext(a.ipa)[0] + "-DarkSword.ipa")
        log("pack -> %s" % out)
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
            n = add_tree_to_zip(zf, payload, "Payload")
        log("wrote %d files, %.1f MB" % (n, os.path.getsize(out) / 1e6))

        # 6. verify
        with zipfile.ZipFile(out) as zf:
            bad = zf.testzip()
            if bad:
                sys.exit("output zip corrupt at %s" % bad)
            names = zf.namelist()
            if not any(n.endswith("/" + exe) for n in names):
                sys.exit("output ipa is missing the executable")
        m2 = MachOFile(binary)
        ok = install_path in m2.dylibs()
        log("verify: zip ok, dylib linked = %s" % ok)
        if not ok:
            sys.exit("verify failed")

        print()
        print("XONG: %s" % out)
        print("Buoc cuoi (tren may ban):")
        print("  ldid -S<entitlements.plist> Payload/%s/%s   # neu tu sign"
              % (app_name, exe))
        print("  hoac keo file .ipa vao Sideloadly / TrollStore de cai.")
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def mode_pack(a):
    app = a.app
    if not os.path.isdir(app):
        sys.exit("app dir not found: %s" % app)
    info, _ = read_plist(app)
    out = a.out or (info.get("CFBundleName", "App") + ".ipa")
    tmp = tempfile.mkdtemp(prefix="ds-pack-")
    try:
        payload = os.path.join(tmp, "Payload")
        os.makedirs(payload)
        dst = os.path.join(payload, os.path.basename(app))
        shutil.copytree(app, dst, symlinks=True)
        removed = strip_signatures(dst) if a.strip else []
        if removed:
            log("stripped %d signature path(s)" % len(removed))
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
            n = add_tree_to_zip(zf, payload, "Payload")
        log("packed %d files -> %s (%.1f MB)" % (n, out, os.path.getsize(out) / 1e6))
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main(argv=None):
    ap = argparse.ArgumentParser(description="build .ipa from dylib or .app")
    sub = ap.add_subparsers(dest="mode", required=True)

    i = sub.add_parser("inject", help="inject dylib into a decrypted game ipa")
    i.add_argument("--ipa", required=True)
    i.add_argument("--dylib", required=True)
    i.add_argument("--out")
    i.add_argument("--install-path")
    i.add_argument("--bundle-id")
    i.add_argument("--display-name")
    i.add_argument("--weak", action="store_true")
    i.set_defaults(func=mode_inject)

    p = sub.add_parser("pack", help="wrap a .app dir into an .ipa")
    p.add_argument("--app", required=True)
    p.add_argument("--out")
    p.add_argument("--strip", action="store_true", default=True)
    p.set_defaults(func=mode_pack)

    a = ap.parse_args(argv)
    return a.func(a) or 0


if __name__ == "__main__":
    sys.exit(main())
