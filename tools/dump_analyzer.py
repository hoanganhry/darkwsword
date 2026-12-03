#!/usr/bin/env python3
"""
DarkSword dump analyzer
-----------------------
Chuyen dump.cs (Il2CppDumper) thanh schema JSON de core doc luc runtime:
  - danh sach class + field offset (co the loc theo namespace/ten)
  - bang "targets": cac field gameplay can cho ESP/Aimbot, sinh tu dump

Cach dung:
  python3 dump_analyzer.py <dump.cs> -o schema.json
  python3 dump_analyzer.py <dump.cs> -o schema.json --ns COW COW.GamePlay
  python3 dump_analyzer.py <dump.cs> --find Player --show
"""
import argparse
import json
import re
import sys

CLASS_RE = re.compile(
    r'^(?P<access>public|internal|private|protected)?\s*'
    r'(?P<mods>(?:sealed |abstract |static |readonly )*)'
    r'(?P<kind>class|struct|enum)\s+'
    r'(?P<name>[A-Za-z0-9_<>`,\.]+)'
    r'(?:\s*:\s*(?P<bases>[^{]+))?'
)
NS_RE = re.compile(r'^// Namespace: (.*)$')
FIELD_RE = re.compile(
    r'^\t(?P<access>public|internal|private|protected)\s+(?:static\s+|readonly\s+|const\s+|volatile\s+)*'
    r'(?P<type>[A-Za-z0-9_<>`\[\],\. ]+?)\s+(?P<name>[A-Za-z0-9_<>`\.]+)\s*;(?:\s*//\s*(?P<off>0x[0-9A-Fa-f]+))?'
)
METHOD_RE = re.compile(r'^\t(?P<access>public|internal|private|protected)\s.*?\s(?P<name>[A-Za-z0-9_<>`\.]+)\([^)]*\)\s*\{')

# ---------------------------------------------------------------- targets
# Field gameplay can cho ESP / Aimbot. Offset lay truc tiep tu dump.
# "offset": None  -> phai calibrate runtime (field bi obfuscate, chua xac dinh duoc)
TARGETS = [
    # --- entity goc ---
    ("entity.base", "AttackableEntity", None, "class goc cua moi thuc the bi danh"),
    ("entity.is_dead", "AttackableEntity", "CGJLEBOGBNP",
     "backing field cua property get_IsDead() -> bool"),
    # --- AI pawn ---
    ("pawn.transform", "NetworkAIPawn", "FILAHBMFALB", "Transform goc cua AI pawn"),
    ("pawn.name", "NetworkAIPawn", "AIName", "ten AI"),
    # --- player ---
    ("player.transform_object", "Player", "m_TransformObject", "GameObject chua transform player"),
    ("player.main_camera_transform", "Player", "MainCameraTransform", "Transform camera chinh (3P)"),
    ("player.team_map_mark", "Player", "TeamMapMark", "Vector3 diem danh dau team tren map"),
    # --- camera ---
    ("camera.main", "Camera", None, "Unity Camera component cua camera chinh"),
    # --- unity core ---
    ("unity.transform", "Transform", None, "Unity Transform (native)"),
    ("unity.gameobject", "GameObject", None, "Unity GameObject (native)"),
]


def parse(path, ns_filter=None):
    classes = {}
    order = []
    cur = None
    ns = ""
    with open(path, encoding="utf-8", errors="ignore") as fh:
        for lineno, line in enumerate(fh, 1):
            m = NS_RE.match(line)
            if m:
                ns = m.group(1).strip()
                continue
            m = CLASS_RE.match(line)
            if m and m.group("kind") in ("class", "struct"):
                full = (ns + "." + m.group("name")) if ns else m.group("name")
                cur = {
                    "name": m.group("name"),
                    "full": full,
                    "namespace": ns,
                    "kind": m.group("kind"),
                    "access": m.group("access") or "",
                    "bases": [b.strip() for b in (m.group("bases") or "").split(",") if b.strip()],
                    "line": lineno,
                    "fields": [],
                }
                keep = True
                if ns_filter:
                    keep = any(ns == f or ns.startswith(f + ".") for f in ns_filter)
                if keep:
                    classes[full] = cur
                    order.append(full)
                else:
                    cur["_skip"] = True
                continue
            if line.startswith("\t// Fields"):
                continue
            if cur is not None and line.startswith("\t"):
                fm = FIELD_RE.match(line)
                if fm and not cur.get("_skip"):
                    cur["fields"].append({
                        "name": fm.group("name"),
                        "type": fm.group("type").strip(),
                        "offset": fm.group("off"),
                        "access": fm.group("access"),
                        "static": "static" in line,
                    })
                continue
            if line.startswith("}"):
                cur = None
    return classes, order


def build_targets(classes):
    out = []
    for key, cls, field, note in TARGETS:
        rec = {"key": key, "class": cls, "field": field, "note": note, "offset": None, "type": None}
        # tim theo ten class (co the nam trong nhieu namespace)
        for full, c in classes.items():
            if c["name"] != cls:
                continue
            rec.setdefault("class_full", []).append(full)
            rec.setdefault("bases", c["bases"])
            if field:
                for f in c["fields"]:
                    if f["name"] == field:
                        rec["offset"] = f["offset"]
                        rec["type"] = f["type"]
                        break
            if rec["offset"]:
                break
        if isinstance(rec.get("class_full"), list):
            rec["class_full"] = sorted(set(rec["class_full"]))
            if len(rec["class_full"]) == 1:
                rec["class_full"] = rec["class_full"][0]
        out.append(rec)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dump")
    ap.add_argument("-o", "--out", default="schema.json")
    ap.add_argument("--ns", nargs="*", default=None, help="chi giu cac namespace nay")
    ap.add_argument("--find", default=None, help="tim class theo ten")
    ap.add_argument("--show", action="store_true", help="in field cua class tim duoc")
    ap.add_argument("--min-fields", type=int, default=0)
    a = ap.parse_args()

    classes, order = parse(a.dump, a.ns)

    if a.find:
        needle = a.find.lower()
        hits = [c for c in classes.values() if needle in c["full"].lower()]
        for c in hits[:40]:
            print(f'{c["full"]}  (line {c["line"]}, bases={c["bases"]})')
            if a.show:
                for f in c["fields"]:
                    print(f'    +{f["offset"] or "?":>7}  {f["type"]} {f["name"]}')
        print(f"-- {len(hits)} class khop")
        return

    classes = {k: v for k, v in classes.items() if len(v["fields"]) >= a.min_fields}
    schema = {
        "meta": {
            "source": a.dump.split("/")[-1],
            "class_count": len(classes),
            "generator": "darksword/dump_analyzer.py",
            "note": "offset la offset field trong object (IL2CPP), dung truc tiep khi doc memory",
        },
        "targets": build_targets(classes),
        "classes": {k: {"namespace": v["namespace"], "bases": v["bases"], "line": v["line"],
                        "fields": v["fields"]} for k, v in classes.items()},
    }
    with open(a.out, "w", encoding="utf-8") as fh:
        json.dump(schema, fh, ensure_ascii=False, separators=(",", ":"))
    print(f"OK -> {a.out}  ({len(classes)} class)")


if __name__ == "__main__":
    main()
