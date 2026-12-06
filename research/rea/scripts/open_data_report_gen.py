import json, re, hashlib
from collections import defaultdict
SRC = r"d:\Projects\RefrigerationToolbox\research\rea\raw\open-data\inventory.json"
OUT = r"d:\Projects\RefrigerationToolbox\research\rea\raw\open-data\_generated.md"
rows = json.load(open(SRC, encoding="utf-8"))
loc = re.compile(r"^(.*)_(cs|da|de|en|es|fi|fr|hu|it|ja|ko|pl|pt|ru|sv|tr|uk|zh)(\.db3)$")
def fam(r):
    m = loc.match(r["id"].replace("\\", "/").split("/")[-1])
    return (m.group(1) + m.group(3)) if m else None
def schema_sig(s):
    return hashlib.sha256(json.dumps(s, sort_keys=True).encode()).hexdigest()[:12]
def fmt_schema(s):
    out = []
    for t, v in s.items():
        cols = ", ".join(c["name"] + ("*" if c["pk"] else "") + (":" + c["type"] if c["type"] else "") for c in v["columns"])
        out.append(f"- `{t}`{' (view)' if v['type']=='view' else ''}: {cols}")
    return "\n".join(out)
L = []
A = L.append
# --- skipped
A("### 3.1 Файлы НЕ в формате plaintext SQLite (ENCRYPTED / SKIPPED / не открывались)\n")
A("| ID | Размер | SHA-256 | Первые 16 байт (hex) | Статус |\n| :-- | --: | :-- | :-- | :-- |")
for r in rows:
    if not r["status"].startswith("PLAINTEXT"):
        A(f"| `{r['id']}` | {r['size']} | `{r['sha256']}` | `{r.get('header16_hex','')}` | {r['status']} |")
# --- plaintext sqlite
A("\n### 3.2 Plaintext SQLite: файлы (header `SQLite format 3\\0`)\n")
A("| ID | Размер | SHA-256 | Таблиц/представлений | Signature схемы |\n| :-- | --: | :-- | --: | :-- |")
pl = [r for r in rows if r["status"] == "PLAINTEXT SQLite"]
for r in pl:
    A(f"| `{r['id']}` | {r['size']} | `{r['sha256']}` | {len(r['schema'])} | `{schema_sig(r['schema'])}` |")
# --- schemas (unique by signature)
A("\n### 3.3 Схемы (таблицы и колонки; `*` = PK; один раз на уникальную signature)\n")
seen = {}
for r in pl:
    sg = schema_sig(r["schema"])
    seen.setdefault(sg, []).append(r["id"])
for sg, ids in seen.items():
    first = next(r for r in pl if r["id"] == ids[0])
    short = ids[0] if len(ids) == 1 else f"{ids[0]} (+{len(ids)-1} идентичных по схеме: " + ", ".join(i.split("\\")[-1] for i in ids[1:6]) + (" …" if len(ids) > 6 else "") + ")"
    A(f"\n#### `{sg}` — {short}\n")
    A(fmt_schema(first["schema"]))
# --- text
A("\n### 3.4 Plaintext XML / JSON / cfg (только имена ключей/элементов, значения не фиксировались)\n")
for r in rows:
    if r["status"].startswith("PLAINTEXT") and r["status"] != "PLAINTEXT SQLite":
        keys = r.get("structure_keys") or r.get("structure_elements") or r.get("cfg_keys") or []
        A(f"- `{r['id']}` · {r['size']} B · `{r['sha256']}` · {r['status']} · ключи: `{', '.join(k for k in keys if k)}`" + (f" · атрибуты: `{', '.join(r['structure_attributes'])}`" if r.get("structure_attributes") else ""))
open(OUT, "w", encoding="utf-8").write("\n".join(L))
print(len(L), "blocks;", len(seen), "unique schemas;", sum(len(v) for v in seen.values()), "files")
