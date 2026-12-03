#!/usr/bin/env python3
"""
Self-test for macho_inject.py + build_ipa.py.

Builds synthetic arm64 Mach-O images (thin + fat), injects a dylib, re-parses
the result and checks every structural invariant. Then builds a fake .ipa and
runs the whole inject pipeline through build_ipa.py.

Run: python3 tools/tests/test_inject.py
"""

import os
import plistlib
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
sys.path.insert(0, TOOLS)

from macho_inject import MachOFile, MachOError, MH_MAGIC_64, LC_LOAD_DYLIB  # noqa: E402

PAGE = 0x4000
FIRST_CONTENT = 0x4000  # where section data starts in our synthetic binary

PASS = 0
FAIL = 0


def check(name, cond, extra=""):
    global PASS, FAIL
    if cond:
        PASS += 1
        print("  PASS  %s" % name)
    else:
        FAIL += 1
        print("  FAIL  %s %s" % (name, extra))


def build_seg(name, vmaddr, vmsize, fileoff, filesize, sections, prot=5):
    """LC_SEGMENT_64 with optional sections. Returns bytes."""
    nameb = name.encode()[:16].ljust(16, b"\0")
    body = nameb
    body += struct.pack("<QQQQIIII", vmaddr, vmsize, fileoff, filesize, prot, prot, len(sections), 0)
    for sname, addr, size, off, align in sections:
        sect = sname.encode()[:16].ljust(16, b"\0")
        sect += struct.pack("<16sQQIIIIIIII", b"__TEXT".ljust(16, b"\0"),
                            addr, size, off, align, 0, 0, 0x80000400, 0, 0, 0)
        body += sect
        del sect
    cmdsize = 8 + len(body)
    return struct.pack("<II", 0x19, cmdsize) + body, cmdsize


def build_thin(size=0x8000, padding=0x400):
    """
    arm64 executable with __PAGEZERO / __TEXT / __LINKEDIT and 'padding' bytes
    of free header space (the room LC_LOAD_DYLIB needs).
    """
    pagezero_body = b"__PAGEZERO".ljust(16, b"\0") + struct.pack(
        "<QQQQIIII", 0, 0x100000000, 0, 0, 0, 5, 0, 0)
    pagezero = struct.pack("<II", 0x19, 8 + len(pagezero_body)) + pagezero_body

    text, text_sz = build_seg(
        "__TEXT", 0x100000000, 0x8000, 0, 0x8000,
        [("__text", 0x100004000, 0x40, 0x4000, 4),
         ("__cstring", 0x100005000, 0x20, 0x5000, 0),
         ("__unwind_info", 0x100006000, 0x10, 0x6000, 0)])

    linkedit, le_sz = build_seg(
        "__LINKEDIT", 0x100008000, 0x4000, 0x8000, 0x1000, [], prot=1)

    dylinker_body = struct.pack("<I", 12) + b"/usr/lib/dyld\0"
    dylinker_body = dylinker_body.ljust((len(dylinker_body) + 7) & ~7, b"\0")
    dylinker = struct.pack("<II", 0xE, 8 + len(dylinker_body)) + dylinker_body

    cmds = [pagezero, text, linkedit, dylinker]
    sizeofcmds = sum(len(c) for c in cmds)
    ncmds = len(cmds)

    hdr = struct.pack("<IiiIIIII", MH_MAGIC_64, 0x0100000C, 0, 2,
                      ncmds, sizeofcmds, 0x00200085, 0)
    data = bytearray(hdr + b"".join(cmds))
    # fill header slack with a recognisable pattern so we can detect overruns
    end_cmds = len(data)
    assert end_cmds < FIRST_CONTENT, "test fixture is broken"
    data += bytes([0xAA]) * (padding - (end_cmds - len(hdr) - sizeofcmds))
    data += b"\0" * (FIRST_CONTENT - len(data))
    data += b"\x90" * (size - len(data))
    return bytes(data)


def build_fat(*images):
    """FAT_MAGIC big-endian with 1 or 2 slices, each page aligned."""
    n = len(images)
    hdr_size = 8 + 20 * n
    off = (hdr_size + PAGE - 1) // PAGE * PAGE
    entries = []
    blob = b""
    for img in images:
        entries.append((off, len(img)))
        pad = off - hdr_size - len(blob)
        blob += b"\0" * pad + img
        off += len(img)
        off = (off + PAGE - 1) // PAGE * PAGE
    out = struct.pack(">II", 0xCAFEBABE, n)
    for (o, s) in entries:
        out += struct.pack(">iiIII", 0x0100000C, 0, o, s, 14)
    out += b"\0" * (hdr_size - len(out))
    return out + blob


def t_thin(tmp):
    print("[1] thin arm64")
    p = os.path.join(tmp, "thin")
    with open(p, "wb") as f:
        f.write(build_thin())
    orig = open(p, "rb").read()

    m = MachOFile(p)
    check("magic parsed", m.thin and m.slices[0].header()["ncmds"] == 4)
    check("no dylib yet", m.dylibs() == [])
    h0 = m.slices[0].header()
    limit = m.slices[0].header_limit()
    check("header limit = first content 0x%x" % limit, limit == FIRST_CONTENT, limit)

    res = m.inject("@executable_path/Frameworks/DarkSword.dylib")
    m.save()
    size_before, size_after = len(orig), os.path.getsize(p)
    check("file size unchanged (in-place)", size_before == size_after,
          (size_before, size_after))

    m2 = MachOFile(p)
    h1 = m2.slices[0].header()
    cmdsize = res[0]["cmdsize"]
    check("ncmds +1", h1["ncmds"] == h0["ncmds"] + 1, (h0["ncmds"], h1["ncmds"]))
    check("sizeofcmds grew by cmdsize",
          h1["sizeofcmds"] == h0["sizeofcmds"] + cmdsize,
          (h0["sizeofcmds"], h1["sizeofcmds"], cmdsize))
    check("dylib readable back",
          m2.dylibs() == ["@executable_path/Frameworks/DarkSword.dylib"], m2.dylibs())
    last = m2.slices[0].commands()[-1]
    check("last cmd is LC_LOAD_DYLIB", last["cmd"] == LC_LOAD_DYLIB, last["cmd"])
    check("cmdsize 8-aligned", last["cmdsize"] % 8 == 0)

    # nothing outside the load-command area may change
    patched = open(p, "rb").read()
    lc_start = 32 + h0["sizeofcmds"]
    lc_end = 32 + h1["sizeofcmds"]
    # header counters (ncmds/sizeofcmds at 16/20) are supposed to change
    check("cmds area before new cmd untouched",
          patched[24:lc_start] == orig[24:lc_start])
    check("bytes after new cmd untouched", patched[lc_end:] == orig[lc_end:])

    # idempotent
    m3 = MachOFile(p)
    m3.inject("@executable_path/Frameworks/DarkSword.dylib")
    m3.save()
    check("inject twice is a no-op", MachOFile(p).dylibs() == m2.dylibs())


def t_no_space(tmp):
    print("[2] no header space")
    p = os.path.join(tmp, "tight")
    thin = bytearray(build_thin())
    with open(p, "wb") as f:
        f.write(bytes(thin))
    try:
        MachOFile(p).inject("@executable_path/Frameworks/X.dylib")
        check("inject works with room", True)
    except MachOError as e:
        check("inject works with room", False, str(e))

    # now a fixture with literally no slack: first section data sits right
    # behind the load commands
    tiny = bytearray(build_thin())
    ncmds = struct.unpack_from("<I", tiny, 16)[0]
    sizeofcmds = struct.unpack_from("<I", tiny, 20)[0]
    need = 32 + sizeofcmds + 8 + 40  # one 40-byte dylib command would not fit
    off = 32
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", tiny, off)
        if cmd == 0x19 and tiny[off + 8:off + 14] == b"__TEXT":
            struct.pack_into("<Q", tiny, off + 40, 0)      # segment fileoff -> 0
            struct.pack_into("<I", tiny, off + 72 + 48, need)  # first section offset
            break
        off += cmdsize
    p2 = os.path.join(tmp, "noslack")
    with open(p2, "wb") as f:
        f.write(bytes(tiny))
    try:
        MachOFile(p2).inject("@executable_path/Frameworks/X.dylib")
        check("raises when no slack", False, "no exception")
    except MachOError as e:
        check("raises when no slack", "no space" in str(e), str(e))


def t_fat(tmp):
    print("[3] fat binary (2 slices)")
    p = os.path.join(tmp, "fat")
    img = build_thin()
    with open(p, "wb") as f:
        f.write(build_fat(img, img))
    m = MachOFile(p)
    check("2 slices", len(m.slices) == 2, len(m.slices))
    res = m.inject("@executable_path/Frameworks/DarkSword.dylib")
    m.save()
    m2 = MachOFile(p)
    check("both slices patched", all("@executable_path/Frameworks/DarkSword.dylib" in s.dylibs()
                                     for s in m2.slices))
    check("per-slice results", len(res) == 2)


def make_fake_ipa(path, app_name="Game.app", exe="Game", thin=True):
    tmpd = tempfile.mkdtemp()
    app = os.path.join(tmpd, "Payload", app_name)
    os.makedirs(os.path.join(app, "Frameworks"), exist_ok=True)
    info = {
        "CFBundleExecutable": exe,
        "CFBundleIdentifier": "com.cow.game",
        "CFBundleName": "COW",
        "CFBundleShortVersionString": "1.0",
        "CFBundleVersion": "1",
        "MinimumOSVersion": "15.0",
        "UIDeviceFamily": [1, 2],
    }
    with open(os.path.join(app, "Info.plist"), "wb") as f:
        plistlib.dump(info, f, fmt=plistlib.FMT_BINARY)
    bin_data = build_thin() if thin else build_fat(build_thin(), build_thin())
    with open(os.path.join(app, exe), "wb") as f:
        f.write(bin_data)
    os.chmod(os.path.join(app, exe), 0o755)
    os.makedirs(os.path.join(app, "_CodeSignature"), exist_ok=True)
    with open(os.path.join(app, "_CodeSignature", "CodeResources"), "w") as f:
        f.write("<plist/>")
    with open(os.path.join(app, "embedded.mobileprovision"), "w") as f:
        f.write("prov")
    with open(os.path.join(app, "Assets.car"), "wb") as f:
        f.write(b"\x00" * 128)

    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as zf:
        for dirpath, _dn, fns in os.walk(os.path.join(tmpd, "Payload")):
            for fn in fns:
                full = os.path.join(dirpath, fn)
                arc = os.path.relpath(full, tmpd).replace(os.sep, "/")
                zf.write(full, arc)
    shutil.rmtree(tmpd)


def t_end_to_end(tmp):
    print("[4] full pipeline: fake ipa -> inject -> new ipa")
    ipa = os.path.join(tmp, "COW.ipa")
    make_fake_ipa(ipa)
    dylib = os.path.join(tmp, "DarkSword.dylib")
    with open(dylib, "wb") as f:
        f.write(build_thin())  # stand-in: only bytes matter for packaging

    out = os.path.join(tmp, "COW-DarkSword.ipa")
    r = subprocess.run([sys.executable, os.path.join(TOOLS, "build_ipa.py"),
                        "inject", "--ipa", ipa, "--dylib", dylib,
                        "--out", out, "--bundle-id", "com.darksword.cow",
                        "--display-name", "COW DS"],
                       capture_output=True, text=True)
    check("build_ipa exit 0", r.returncode == 0, r.stdout[-1200:] + r.stderr[-1200:])
    check("output ipa exists", os.path.isfile(out))
    if os.path.isfile(out):
        with zipfile.ZipFile(out) as zf:
            names = zf.namelist()
            check("zip valid", zf.testzip() is None)
            check("dylib in Frameworks/",
                  "Payload/Game.app/Frameworks/DarkSword.dylib" in names, names)
            check("_CodeSignature stripped",
                  not any("_CodeSignature" in n for n in names))
            check("provision stripped",
                  not any("embedded.mobileprovision" in n for n in names))
            zi = zf.getinfo("Payload/Game.app/Game")
            check("binary keeps 0755", (zi.external_attr >> 16) & 0o777 == 0o755,
                  oct((zi.external_attr >> 16) & 0o777))
            with zf.open("Payload/Game.app/Info.plist") as f:
                info = plistlib.load(f)
            check("bundle id changed", info["CFBundleIdentifier"] == "com.darksword.cow",
                  info["CFBundleIdentifier"])
            with zf.open("Payload/Game.app/Game") as f:
                data = f.read()
            open(os.path.join(tmp, "check.bin"), "wb").write(data)
            m = MachOFile(os.path.join(tmp, "check.bin"))
            check("binary really patched",
                  "@executable_path/Frameworks/DarkSword.dylib" in m.dylibs(),
                  m.dylibs())

    print("[5] pack mode: .app -> .ipa")
    appdir = os.path.join(tmp, "DarkSword.app")
    os.makedirs(appdir)
    with open(os.path.join(appdir, "Info.plist"), "wb") as f:
        plistlib.dump({"CFBundleExecutable": "DarkSword",
                       "CFBundleIdentifier": "com.darksword.app"}, f)
    with open(os.path.join(appdir, "DarkSword"), "wb") as f:
        f.write(build_thin())
    os.chmod(os.path.join(appdir, "DarkSword"), 0o755)
    outp = os.path.join(tmp, "DarkSword.ipa")
    r2 = subprocess.run([sys.executable, os.path.join(TOOLS, "build_ipa.py"),
                         "pack", "--app", appdir, "--out", outp],
                        capture_output=True, text=True)
    check("pack exit 0", r2.returncode == 0, r2.stdout + r2.stderr)
    check("packed ipa exists", os.path.isfile(outp))
    if os.path.isfile(outp):
        with zipfile.ZipFile(outp) as zf:
            check("packed payload path",
                  "Payload/DarkSword.app/DarkSword" in zf.namelist(), zf.namelist())


def t_list_cli(tmp):
    print("[6] cli --list")
    p = os.path.join(tmp, "cli")
    with open(p, "wb") as f:
        f.write(build_thin())
    mw = MachOFile(p)
    mw.inject("@rpath/libx.dylib", force_weak=True)
    mw.save()
    r = subprocess.run([sys.executable, os.path.join(TOOLS, "macho_inject.py"),
                        "--binary", p, "--list"], capture_output=True, text=True)
    check("list prints dylib", r.returncode == 0 and "@rpath/libx.dylib" in r.stdout,
          r.stdout + r.stderr)


def main():
    tmp = tempfile.mkdtemp(prefix="ds-test-")
    try:
        t_thin(tmp)
        t_no_space(tmp)
        t_fat(tmp)
        t_end_to_end(tmp)
        t_list_cli(tmp)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    print("\n%d passed, %d failed" % (PASS, FAIL))
    return 0 if FAIL == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
