#!/usr/bin/env python
"""Read-only inventory of plaintext data containers (NO decryption, NO bulk row reads).

Policy (research/rea, task #19):
  * read first 16 bytes only to classify; non-"SQLite format 3" files are recorded as SKIPPED
  * plaintext SQLite: open with file:...?mode=ro&immutable=1 (no journal/wal created) and read ONLY
    sqlite_master names and PRAGMA table_info; never SELECT from user tables
  * json/xml/cfg/config: record structure (key / element / attribute NAMES) only; values are NOT recorded
    (config files can contain connection strings / keys)
"""
import hashlib, json, os, sqlite3, sys, re
import xml.etree.ElementTree as ET

ROOTS = {"BZ": r"D:\Новая папка\bitzer", "CS2": r"C:\Users\tursu\AppData\Local\Danfoss\Coolselector2"}
DB_EXT = {".db", ".db3", ".sqlite", ".sqlite3"}
JET_EXT = {".mdb", ".mdw", ".ldb"}
TXT_EXT = {".json", ".xml", ".csv", ".cfg", ".config"}
OUT = r"d:\Projects\RefrigerationToolbox\research\rea\raw\open-data\inventory.json"

def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest().upper()

def header16(p):
    with open(p, "rb") as f:
        return f.read(16)

def json_keys(o, prefix="", depth=0, out=None):
    out = [] if out is None else out
    if isinstance(o, dict):
        for k, v in o.items():
            out.append(prefix + k)
            if depth < 3:
                json_keys(v, prefix + k + ".", depth + 1, out)
    elif isinstance(o, list) and o and depth < 3:
        json_keys(o[0], prefix + "[].", depth + 1, out)
    return out

def xml_struct(path):
    root = ET.parse(path).getroot()
    names, attrs = [], set()
    def walk(e, d, pre):
        tag = re.sub(r"^\{.*\}", "", e.tag)
        names.append(pre + tag)
        for a in e.attrib:
            attrs.add(f"{tag}@{a}")
        if d < 4:
            for c in e:
                walk(c, d + 1, pre + tag + "/")
    walk(root, 0, "")
    return sorted(set(names)), sorted(attrs)

def sqlite_schema(p):
    uri = "file:" + p.replace("\\", "/").replace("?", "%3f").replace("#", "%23") + "?mode=ro&immutable=1"
    con = sqlite3.connect(uri, uri=True)
    try:
        cur = con.cursor()
        objs = cur.execute("SELECT type,name FROM sqlite_master WHERE type IN ('table','view') ORDER BY name").fetchall()
        res = {}
        for t, n in objs:
            cols = cur.execute('PRAGMA table_info("%s")' % n.replace('"', '""')).fetchall()
            res[n] = {"type": t, "columns": [{"name": c[1], "type": c[2], "pk": bool(c[5])} for c in cols]}
        return res
    finally:
        con.close()

rows = []
for tag, root in ROOTS.items():
    for dp, dn, fn in os.walk(root):
        for f in fn:
            ext = os.path.splitext(f)[1].lower()
            if ext not in DB_EXT | JET_EXT | TXT_EXT:
                continue
            p = os.path.join(dp, f)
            rel = tag + ":" + p[len(root):]
            size = os.path.getsize(p)
            r = {"id": rel, "path": p, "size": size, "ext": ext}
            if size == 0:
                r.update(status="EMPTY (0 bytes)", sha256=sha256(p))
                rows.append(r); continue
            hd = header16(p)
            r["header16_hex"] = hd.hex()
            r["sha256"] = sha256(p)
            if ext in DB_EXT:
                if hd == b"SQLite format 3\x00":
                    r["status"] = "PLAINTEXT SQLite"
                    try:
                        r["schema"] = sqlite_schema(p)
                    except Exception as e:
                        r["status"] = "PLAINTEXT header, schema read FAILED: " + type(e).__name__ + ": " + str(e)[:120]
                else:
                    r["status"] = "ENCRYPTED / SKIPPED (header is not 'SQLite format 3')"
            elif ext in JET_EXT:
                r["status"] = "JET/ACCESS or lock file - NOT SQLite, SKIPPED (not opened)" if hd[4:15] == b"Standard Jet" or ext == ".ldb" else "NON-SQLITE container, SKIPPED"
            else:
                try:
                    if ext == ".json":
                        with open(p, "r", encoding="utf-8-sig") as fh:
                            r["structure_keys"] = json_keys(json.load(fh))
                        r["status"] = "PLAINTEXT JSON (key names only)"
                    elif ext in (".xml", ".config"):
                        n, a = xml_struct(p)
                        r["structure_elements"], r["structure_attributes"] = n, a
                        r["status"] = "PLAINTEXT XML (element/attribute names only)"
                    elif ext == ".csv":
                        with open(p, "r", encoding="utf-8-sig", errors="replace") as fh:
                            r["csv_header"] = fh.readline().strip()[:300]
                        r["status"] = "PLAINTEXT CSV (header line only)"
                    else:  # .cfg
                        raw = open(p, "rb").read()
                        txt = raw.decode("utf-16", errors="replace") if (raw[:2] in (b"\xff\xfe", b"\xfe\xff") or b"\x00" in raw[:64]) else raw.decode("utf-8-sig", errors="replace")
                        lines = txt.splitlines()
                        r["cfg_line_count"] = len(lines)
                        r["cfg_keys"] = [l.split("=", 1)[0].strip() for l in lines if "=" in l]
                        r["status"] = "PLAINTEXT cfg (key names only)"
                except Exception as e:
                    r["status"] = "text parse FAILED: " + type(e).__name__ + ": " + str(e)[:100]
            rows.append(r)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
rows.sort(key=lambda x: x["id"])
with open(OUT, "w", encoding="utf-8") as fh:
    json.dump(rows, fh, ensure_ascii=False, indent=1)
from collections import Counter
print(Counter(r["status"].split(" (")[0].split(":")[0] for r in rows))
print(len(rows), "files ->", OUT)
