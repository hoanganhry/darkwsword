#!/usr/bin/env python3
"""dump.cs offset helper (Il2CppDumper output).

Usage:
  python3 tools/dump_offsets.py dump.cs --class Player
  python3 tools/dump_offsets.py dump.cs --class Player --range 0x600 0x760
  python3 tools/dump_offsets.py dump.cs --grep SceneLoaded
  python3 tools/dump_offsets.py dump.cs --grep-startfire          # by type name
  python3 tools/dump_offsets.py dump.cs --verify tools/offsets_map_vn.json

--verify walks the map file and prints, per GameOffsets field, the class/field it
should resolve to plus +/- spot-check values, so a new season can be re-checked fast.
"""
import argparse, json, re, sys

_CLS = re.compile(
    r'^(?:public |private |internal |protected |sealed |static |abstract |partial |readonly )*'
    r'(class|struct|interface|enum)\s+([\w\.<>`]+)')
# "<type> <name>; // 0xNN"
_FIELD = re.compile(
    r'^\s*(?:public |private |internal |protected |static |readonly |const |volatile |event )*'
    r'(.+?)\s+([\w\.\<\>\[\]]+);\s*//\s*(0x[0-9A-Fa-f]+|\d+)\s*$')


def parse(path, want=None):
    """Return {class: [(offset, name, type)]} — filter by class name set if given."""
    data, cur = {}, None
    keep_all = want is None
    with open(path, encoding='utf-8', errors='ignore') as f:
        for line in f:
            if not line[:1].isspace():
                m = _CLS.match(line)
                if m:
                    cur = m.group(2)
                    if keep_all or cur in want:
                        data.setdefault(cur, [])
                    else:
                        cur = None
                elif line.startswith('}'):
                    cur = None
                continue
            if cur is None:
                continue
            m = _FIELD.match(line.rstrip('\n'))
            if not m:
                continue
            off = m.group(3)
            off = int(off, 16) if off.lower().startswith('0x') else int(off)
            data[cur].append((off, m.group(2), m.group(1).strip()))
    return data


def show(cls, fields, lo=None, hi=None, pat=None):
    print('== %s (%d fields)' % (cls, len(fields)))
    for off, name, typ in sorted(fields):
        if lo is not None and not (lo <= off <= hi):
            continue
        if pat and pat.lower() not in name.lower():
            continue
        print('  +0x%03X  %-34s %s' % (off, name, typ))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('dump')
    ap.add_argument('--class', dest='cls')
    ap.add_argument('--range', nargs=2)
    ap.add_argument('--grep')
    ap.add_argument('--grep-type')
    ap.add_argument('--verify')
    a = ap.parse_args()

    if a.verify:
        mp = json.load(open(a.verify))
        names = {v['class'] for v in mp.values() if isinstance(v, dict) and 'class' in v}
        data = parse(a.dump, names)
        miss = 0
        for k, v in mp.items():
            if not isinstance(v, dict) or 'class' not in v:
                continue
            fields = {n: (o, t) for o, n, t in data.get(v['class'], [])}
            if v['field'] in fields:
                o, t = fields[v['field']]
                flag = 'OK ' if ('0x%X' % o).lower() == v.get('expect', '').lower() else 'CHANGED'
                print('%-34s %-30s %-40s +0x%X  %s' % (k, v['class'], v['field'], o, flag))
            else:
                miss += 1
                print('%-34s %-30s %-40s MISSING' % (k, v['class'], v['field']))
        sys.exit(1 if miss else 0)

    if a.grep:
        data = parse(a.dump)
        for cls, fs in data.items():
            for off, name, typ in sorted(fs):
                if a.grep.lower() in name.lower() and (not a.cls or cls == a.cls):
                    print('%-34s +0x%X  %s  (%s)' % (cls, off, name, typ))
        return

    if a.grep_type:
        data = parse(a.dump)
        for cls, fs in data.items():
            for off, name, typ in sorted(fs):
                if a.grep_type.lower() in typ.lower():
                    print('%-34s +0x%X  %-32s (%s)' % (cls, off, name, typ))
        return

    if not a.cls:
        ap.error('need --class / --grep / --grep-type / --verify')
    data = parse(a.dump, {a.cls})
    lo = hi = None
    if a.range:
        lo, hi = int(a.range[0], 0), int(a.range[1], 0)
    show(a.cls, data.get(a.cls, []), lo, hi)


if __name__ == '__main__':
    main()
