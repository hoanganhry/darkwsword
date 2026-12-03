#!/usr/bin/env python3
"""
macho_inject.py - inject LC_LOAD_DYLIB into Mach-O binaries (thin + fat).

Pure python, no dependencies. Used to turn a jailbreak dylib into a normal
app: the dylib is loaded when the host app starts, so the ESP overlay lives
inside the game process (same UIWindow as the game, no SpringBoard hook).

Why in-place: we only rewrite the load-command area in the header padding,
so file offsets (and therefore fat slice offsets) never change.

Usage:
    python3 macho_inject.py --binary Payload/Game.app/Game \
        --dylib @executable_path/Frameworks/DarkSword.dylib
    python3 macho_inject.py --binary Game --list      # show current dylibs
"""

import argparse
import struct
import sys

MH_MAGIC_64 = 0xFEEDFACF
MH_CIGAM_64 = 0xCFFAEDFE
FAT_MAGIC = 0xCAFEBABE
FAT_MAGIC_64 = 0xCAFEBABF

LC_SEGMENT_64 = 0x19
LC_LOAD_DYLIB = 0x0C
LC_ID_DYLIB = 0x0D
LC_CODE_SIGNATURE = 0x1D
LC_LOAD_WEAK_DYLIB = 0x18  # 0x80000018 with the high bit masked off

MACH_HEADER_64_SIZE = 32
DYLIB_CMD_SIZE = 24  # cmd + cmdsize + name offset + ts + cur + compat


class MachOError(Exception):
    pass


def _align8(n):
    return (n + 7) & ~7


def _uleb(data, off, end):
    """Read a ULEB128 value (used by the arm64e chained-fixups format)."""
    result = 0
    shift = 0
    while off < end:
        b = data[off]
        off += 1
        result |= (b & 0x7F) << shift
        if not (b & 0x80):
            return result, off
        shift += 7
    return result, off


class Slice:
    """One thin Mach-O image inside a (possibly fat) file."""

    def __init__(self, data, base, size):
        self.base = base
        self.size = size
        self.data = data  # whole file bytes, we address via base

    # -- header ------------------------------------------------------------
    def header(self):
        magic = struct.unpack_from("<I", self.data, self.base)[0]
        if magic != MH_MAGIC_64:
            raise MachOError(
                "not a 64-bit little-endian Mach-O (magic=0x%08x)" % magic
            )
        (_, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags,
         _res) = struct.unpack_from("<IiiIIIII", self.data, self.base)
        return {
            "cputype": cputype,
            "cpusubtype": cpusubtype & 0xFFFFFFFF,
            "filetype": filetype,
            "ncmds": ncmds,
            "sizeofcmds": sizeofcmds,
            "flags": flags,
        }

    def commands(self):
        h = self.header()
        off = self.base + MACH_HEADER_64_SIZE
        end = off + h["sizeofcmds"]
        if end > self.base + self.size:
            raise MachOError("sizeofcmds runs past end of slice")
        out = []
        for _ in range(h["ncmds"]):
            if off + 8 > end:
                raise MachOError("truncated load command")
            cmd, cmdsize = struct.unpack_from("<II", self.data, off)
            if cmdsize < 8 or off + cmdsize > end:
                raise MachOError("bad cmdsize %d at 0x%x" % (cmdsize, off))
            out.append({"off": off, "cmd": cmd & 0x7FFFFFFF,
                        "raw_cmd": cmd, "cmdsize": cmdsize})
            off += cmdsize
        return out

    def dylib_name(self, cmd_off):
        nstr = struct.unpack_from("<I", self.data, cmd_off + 8)[0]
        start = cmd_off + nstr
        end = self.data.find(b"\0", start)
        if end < 0:
            raise MachOError("unterminated dylib path")
        return self.data[start:end].decode("utf-8", "replace")

    def dylibs(self):
        names = []
        for c in self.commands():
            if c["cmd"] in (LC_LOAD_DYLIB, LC_LOAD_WEAK_DYLIB):
                names.append(self.dylib_name(c["off"]))
        return names

    # -- space accounting --------------------------------------------------
    def header_limit(self):
        """
        Lowest file offset that we must not overwrite. The load commands live
        between offset 32 and the first byte of real content (first section
        data / first segment payload).
        """
        limit = self.size
        for c in self.commands():
            if c["cmd"] != LC_SEGMENT_64:
                continue
            off = c["off"]
            fileoff = struct.unpack_from("<Q", self.data, off + 40)[0]
            nsects = struct.unpack_from("<I", self.data, off + 64)[0]
            if fileoff > 0 and fileoff < limit:
                limit = fileoff
            sect = off + 72
            for _ in range(nsects):
                if sect + 80 > c["off"] + c["cmdsize"]:
                    raise MachOError("section table of %d exceeds cmdsize" % nsects)
                s_off = struct.unpack_from("<I", self.data, sect + 48)[0]
                if s_off > 0 and s_off < limit:
                    limit = s_off
                sect += 80
        return limit

    def has_chained_fixups(self):
        # LC_DYLD_CHAINED_FIXUPS == 0x80000034; header slack is fine with it,
        # we only report it because some signers need to know.
        for c in self.commands():
            if c["raw_cmd"] == 0x80000034:
                return True
        return False


class MachOFile:
    def __init__(self, path):
        self.path = path
        with open(path, "rb") as f:
            self.data = bytearray(f.read())
        if len(self.data) < 8:
            raise MachOError("file too small to be Mach-O")
        magic_be = struct.unpack_from(">I", self.data, 0)[0]
        self.slices = []
        if magic_be in (FAT_MAGIC, FAT_MAGIC_64):
            self.thin = False
            nfat = struct.unpack_from(">I", self.data, 4)[0]
            if nfat > 64:
                raise MachOError("absurd fat arch count %d" % nfat)
            ent = 8
            for _ in range(nfat):
                if magic_be == FAT_MAGIC:
                    _ct, _cs, offset, size, _align = struct.unpack_from(
                        ">iiIII", self.data, ent)
                    ent += 20
                else:
                    _ct, _cs, offset, size, _align, _res = struct.unpack_from(
                        ">iiQQII", self.data, ent)
                    ent += 32
                self.slices.append(Slice(self.data, offset, size))
        else:
            self.thin = True
            self.slices.append(Slice(self.data, 0, len(self.data)))

    def dylibs(self):
        return [n for s in self.slices for n in s.dylibs()]

    def inject(self, dylib_path, force_weak=False):
        """Add LC_LOAD_DYLIB to every slice. Returns list of per-slice info."""
        if any(n == dylib_path for n in self.dylibs()):
            return [{"skipped": "already present"} for _ in self.slices]

        name_bytes = dylib_path.encode("utf-8") + b"\0"
        str_off = DYLIB_CMD_SIZE
        cmdsize = _align8(DYLIB_CMD_SIZE + len(name_bytes))
        results = []
        for sl in self.slices:
            h = sl.header()
            limit = sl.header_limit()
            new_end = MACH_HEADER_64_SIZE + h["sizeofcmds"] + cmdsize
            if new_end > limit:
                raise MachOError(
                    "no space for a new load command: need 0x%x bytes of header "
                    "slack, have 0x%x (sizeofcmds=0x%x, first content at 0x%x). "
                    "Re-link the binary with -headerpad_max_install_names or use "
                    "a host binary that has padding."
                    % (new_end, limit, h["sizeofcmds"], limit)
                )
            pos = sl.base + MACH_HEADER_64_SIZE + h["sizeofcmds"]
            raw_cmd = LC_LOAD_DYLIB | (0x80000000 if force_weak else 0)
            struct.pack_into("<IIIIII", self.data, pos,
                             raw_cmd, cmdsize, str_off, 2, 0x10000, 0x10000)
            self.data[pos + DYLIB_CMD_SIZE:pos + DYLIB_CMD_SIZE + len(name_bytes)] = name_bytes
            # zero the padding of the command
            pad_start = pos + DYLIB_CMD_SIZE + len(name_bytes)
            for i in range(pad_start, pos + cmdsize):
                self.data[i] = 0
            # bump counters in the slice header
            struct.pack_into("<I", self.data, sl.base + 16, h["ncmds"] + 1)
            struct.pack_into("<I", self.data, sl.base + 20, h["sizeofcmds"] + cmdsize)
            results.append({"cmdsize": cmdsize, "slack_left": limit - new_end})
        return results

    def save(self, path=None):
        with open(path or self.path, "wb") as f:
            f.write(self.data)


def main(argv=None):
    ap = argparse.ArgumentParser(description="inject LC_LOAD_DYLIB into a Mach-O")
    ap.add_argument("--binary", required=True)
    ap.add_argument("--dylib", help="install path, e.g. @executable_path/Frameworks/X.dylib")
    ap.add_argument("--weak", action="store_true", help="use LC_LOAD_WEAK_DYLIB")
    ap.add_argument("--list", action="store_true", help="print current dylibs and exit")
    ap.add_argument("--out", help="output path (default: patch in place)")
    a = ap.parse_args(argv)

    try:
        m = MachOFile(a.binary)
        if a.list:
            for n in m.dylibs():
                print(n)
            return 0
        if not a.dylib:
            ap.error("--dylib is required unless --list is used")
        res = m.inject(a.dylib, a.weak)
        m.save(a.out)
        print("OK  %s -> %d slice(s), %s" % (a.binary, len(m.slices), res))
        return 0
    except MachOError as e:
        print("ERROR: %s" % e, file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
