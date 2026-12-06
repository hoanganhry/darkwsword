#!/usr/bin/env python3
# mkdarwin_ar.py — đóng gói .o (Mach-O) thành static library chuẩn Darwin.
#
# Dùng khi build trên Linux (zig cc): ar/ranlib của GNU không ghi được bảng
# __.SYMDEF mà ld64/lld đọc được, nên script này tự dựng archive:
#
#   !<arch>\n
#   __.SYMDEF   <- bảng ký hiệu: u32 size(ranlib) + (u32 strx,u32 off)*  + u32 strsize + strtab
#   <member>.o  <- header BSD "#1/len" + tên (pad \0 tới bội số 4) + dữ liệu, pad 2 byte
#
# Trên macOS không cần script này: dùng ar + ranlib của Xcode.
#
# Dùng: python3 tools/mkdarwin_ar.py <out.a> <a.o> [b.o ...]

import struct
import sys

N_STAB = 0xE0
N_TYPE = 0x0E
N_EXT = 0x01
N_SECT = 0x0E
N_ABS = 0x02
LC_SYMTAB = 0x02


def parse_symbols(path):
    """Danh sách symbol external/đã định nghĩa trong file .o."""
    d = open(path, "rb").read()
    if struct.unpack("<I", d[:4])[0] != 0xFEEDFACF:
        raise ValueError(f"{path}: không phải Mach-O 64-bit")
    ncmds = struct.unpack("<I", d[16:20])[0]
    p = 32
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack("<II", d[p:p + 8])
        if cmd == LC_SYMTAB:
            symoff, nsyms, stroff, strsize = struct.unpack("<IIII", d[p + 8:p + 24])
            strtab = d[stroff:stroff + strsize]
            out = []
            for i in range(nsyms):
                q = symoff + i * 16
                n_strx = struct.unpack("<I", d[q:q + 4])[0]
                n_type = d[q + 4]
                if n_type & N_STAB or not (n_type & N_EXT):
                    continue
                if (n_type & N_TYPE) not in (N_SECT, N_ABS):
                    continue
                end = strtab.find(b"\0", n_strx)
                if end < 0:
                    continue
                name = strtab[n_strx:end]
                if name:
                    out.append(name)
            return out
        p += cmdsize
    return []


def pad4(b):
    return b + b"\0" * ((4 - len(b) % 4) % 4)


def member(name, data, mode=0o100644):
    raw = pad4(name.encode())
    hdr = ("%-16s%-12d%-6d%-6d%-8o%-10d`\n"
           % ("#1/%d" % len(raw), 0, 0, 0, mode, len(raw) + len(data))).encode()
    body = raw + data
    if len(body) % 2:
        body += b"\n"
    return hdr + body


def build(out_path, objs):
    members = []
    owner = {}
    for path in objs:
        name = path.split("/")[-1]
        data = open(path, "rb").read()
        idx = len(members)
        members.append((name, data))
        for s in parse_symbols(path):
            owner.setdefault(s, idx)

    names = sorted(owner.keys())
    strtab = bytearray()
    strx = {}
    for s in names:
        strx[s] = len(strtab)
        strtab += s + b"\0"

    def symdef_len(offsets):
        return len(member("__.SYMDEF", b"\0" * (4 + 8 * len(names) + 4 + len(strtab))))

    # Bảng ký hiệu dài cố định -> tính được offset của member đầu tiên.
    probe_off = [0] * len(names)
    base = 8 + symdef_len(probe_off)

    offsets = []
    p = base
    for name, data in members:
        offsets.append(p)
        p += len(member(name, data))

    entries = b"".join(struct.pack("<II", strx[s], offsets[owner[s]]) for s in names)
    symdef = (struct.pack("<I", 8 * len(names)) + entries +
              struct.pack("<I", len(strtab)) + bytes(strtab))

    out = bytearray(b"!<arch>\n")
    out += member("__.SYMDEF", symdef, mode=0)
    assert len(out) == base, (len(out), base)
    for name, data in members:
        assert len(out) == offsets[members.index((name, data))]
        out += member(name, data)

    open(out_path, "wb").write(bytes(out))
    return len(names), len(members), len(out)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    n_sym, n_obj, size = build(sys.argv[1], sys.argv[2:])
    print(f"{sys.argv[1]}: {n_obj} object, {n_sym} symbol, {size} byte")
