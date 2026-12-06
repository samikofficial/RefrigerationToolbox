import json, hashlib, re
from collections import defaultdict

SRC = r"d:\Projects\RefrigerationToolbox\research\rea\raw\open-data\inventory.json"
OUT = r"d:\Projects\RefrigerationToolbox\research\rea\open-data-inventory.md"

rows = json.load(open(SRC, encoding="utf-8"))

def schema_sig(s):
    return hashlib.sha256(json.dumps(s, sort_keys=True).encode()).hexdigest()[:12]

L = []
A = L.append

A("# Open Data Inventory: BITZER Software и Danfoss Coolselector 2 (read-only, NO DECRYPTION)\n")
A("**Дата:** 2026-12-06 · **Исполнитель:** rev-eng · **Статус:** factual discovery, только метаданные и схемы.\n")
A("Скрипт инвентаризации: `research/rea/scripts/open_data_inventory.py`. Сырой полный JSON со всеми `PRAGMA table_info` для каждого из 73 открытых SQLite-файлов: `research/rea/raw/open-data/inventory.json`.\n")
A("**Соблюдённые ограничения:**")
A("* Оригиналы не изменялись и не запускались; `-wal`/`-shm`/`-journal` файлы отсутствуют и не создавались.")
A("* Для `.db`/`.db3`/`.sqlite`/`.sqlite3` читались **только первые 16 байт** заголовка. Всё, что не начинается с `SQLite format 3\\0`, помечено `ENCRYPTED / SKIPPED` — расшифровка, подбор ключей или извлечение паролей **не выполнялись**.")
A("* Открытые SQLite БД открывались только через URI `mode=ro&immutable=1`; выполнялись только `SELECT type,name FROM sqlite_master` и `PRAGMA table_info(...)` — массового чтения строк (`SELECT` из пользовательских таблиц) **не было**.")
A("* Для `.json`/`.config`/`.cfg` зафиксированы только имена ключей/элементов (без значений, чтобы не утекали connection strings / client IDs).\n")

A("## 1. Сводка сканирования (105 файлов)\n")
A("* **BITZER (`D:\\Новая папка\\bitzer`):** 2 `.db` зашифрованы (`PerformanceData.db`, `sqlitedb.db`), 1 `.db` открыт (`td_ACP.db`, 12 таблиц), 4 файла Jet/Access (`stgen.mdb`, `STGEN.MDW`, `SYSTEM.MDW`, `STGEN.ldb` — не SQLite, пропущены), 7 `.config` (XML), 2 `.json`.")
A("* **Coolselector 2 (`%LOCALAPPDATA%\\Danfoss\\Coolselector2`):** 9 `.db3`/`.sqlite3` зашифрованы (`CCPerformanceDB.db3`, `PerformanceDB.db3`, `danfosstxv.sqlite3`, `CCDataTables.db3`, `CREvap.db3`, `EU/US FanData.db3`, `EU/US Microox.db3`), 72 `.db3` открыты (`SQLite format 3\\0`, из них 51 — локализованные копии `ACDataDB_*`, `CCDataDB_*`, `SSDataDB_*`), 2 пустых 0-байтных файла (`ACDataDB_en.db3`, `SSDataDB_en.db3`), 6 `.cfg`.\n")

A("## 2. Зашифрованные и не-SQLite контейнеры (ENCRYPTED / SKIPPED)\n")
A("| ID | Размер (B) | SHA-256 | Первые 16 байт (hex) | Статус |")
A("| :-- | --: | :-- | :-- | :-- |")
for r in rows:
    if not r["status"].startswith("PLAINTEXT"):
        A(f"| `{r['id']}` | {r['size']} | `{r['sha256']}` | `{r.get('header16_hex','')}` | {r['status']} |")

A("\n## 3. Открытые (plaintext) SQLite базы данных (73 файла)\n")
A("| ID | Размер (B) | SHA-256 | Таблиц/view | Сигнатура схемы |")
A("| :-- | --: | :-- | --: | :-- |")
pl = [r for r in rows if r["status"] == "PLAINTEXT SQLite"]
for r in pl:
    A(f"| `{r['id']}` | {r['size']} | `{r['sha256']}` | {len(r['schema'])} | `{schema_sig(r['schema'])}` |")

A("\n## 4. Схемы открытых SQLite БД (таблицы и колонки; `*` = PK)\n")
A("Для локализованных семейств (`ACDataDB.db3` + 17 непустых локализаций `ACDataDB_*.db3` = 18 файлов; аналогично `CCDataDB` = 18 и `SSDataDB` = 18) ниже показана базовая версия; наборы таблиц в языковых копиях совпадают (75, 37 и 54 таблицы соответственно), полные `PRAGMA table_info` для каждого файла — в `research/rea/raw/open-data/inventory.json`.\n")

loc_pat = re.compile(r"^(ACDataDB|CCDataDB|SSDataDB)_[a-z]{2}\.db3$")
seen_sigs = set()
for r in pl:
    fname = r["id"].replace("\\", "/").split("/")[-1]
    if loc_pat.match(fname):
        continue
    sg = schema_sig(r["schema"])
    if sg in seen_sigs:
        continue
    seen_sigs.add(sg)
    A(f"### `{r['id']}` (sig `{sg}`, таблиц: {len(r['schema'])})\n")
    for t, v in r["schema"].items():
        cols = ", ".join(c["name"] + ("*" if c["pk"] else "") + (":" + c["type"] if c["type"] else "") for c in v["columns"])
        A(f"- `{t}`{' (view)' if v['type']=='view' else ''}: {cols}")
    A("")

A("## 5. Открытые текстовые конфиги (`.config`, `.json`, `.cfg` — только категории и имена ключей)\n")
cat_notes = {
    "BZ:\\backend\\appsettings.json": "Настройки ASP.NET Core бэкенда: логирование, AzureAD, ApplicationInsights, StorageContainers (TauriUpdater, UserProjects), ConnectionStrings (RedisCache, BlobStorage), Environments (ApiBaseUrl).",
    "BZ:\\backend\\appsettings.Development.json": "Настройки логирования для Development.",
    "BZ:\\backend\\web.config": "Конфигурация хостинга IIS/AspNetCore.",
    "BZ:\\backend\\app.config": "Секция connectionStrings.",
    "BZ:\\backend\\BITZER_API.dll.config": "Секция connectionStrings.",
    "BZ:\\backend\\BitzerTypes.dll.config": "Настройки приложения (`Bitzer.Properties.Settings`), EntityFramework и привязки сборок (`assemblyBinding`).",
    "BZ:\\backend\\Calculation.dll.config": "Привязки сборок .NET (`assemblyBinding`).",
    "BZ:\\backend\\TechnicalDataBuilder.dll.config": "EntityFramework и `DbProviderFactories` (SQLite).",
    "BZ:\\backend\\App_Data\\BitzerLibs\\TechnicalDataBuilder.dll.config": "Копия конфига `TechnicalDataBuilder.dll.config` (EntityFramework + SQLite).",
}
for r in rows:
    if r["status"].startswith("PLAINTEXT") and r["status"] != "PLAINTEXT SQLite":
        keys = [k for k in (r.get("structure_keys") or r.get("structure_elements") or r.get("cfg_keys") or []) if k]
        note = cat_notes.get(r["id"], "Параметры модуля OptymaCooler / GCODLL (маркет/релиз/флаги лимитов).")
        A(f"- **`{r['id']}`** ({r['size']} B, SHA-256 `{r['sha256']}`): {note} Ключи/теги: `{', '.join(keys)}`")

A("\n## 6. Инженерные выводы и Unknowns\n")
A("1. **Расчётные характеристики компрессоров и производительность (PerformanceData.db, sqlitedb.db, CCPerformanceDB.db3, PerformanceDB.db3, danfosstxv.sqlite3, FanData.db3, Microox.db3) — ЗАШИФРОВАНЫ** и в рамках политики проекта не открывались.")
A("2. **Открытые SQLite-каталоги Coolselector 2** (`ACDataDB.db3` — авторегуляторы/арматура, `CCDataDB.db3` — коммерческие компрессоры/конденсаторные агрегаты, `ELDataDB.db3` — электроника/контроллеры, `SSDataDB.db3` — датчики/переключатели) содержат номенклатуру, кодовые номера, типоразмеры, присоединения и метаданные каталога. Точное наличие/отсутствие в них таблиц рабочих конвертов без `SELECT` не устанавливалось.")
A("3. **BITZER `td_ACP.db`** — единственный открытый SQLite-файл BITZER (12 таблиц: `td_ACP`, `td_ACPFrame`, `td_Compressor`, `td_Motor`, `td_Inverter`, `td_Softstarter`, `td_OilCooler`, `td_OilSeparator`, `td_PowerFrequency`, `motor2Inverter`, `motor2SoftStarter`, `tableTemplate`).")
A("4. **Статус:** данные каталогов не являются `APPROVED` базой для расчётного ядра без независимой верификации по официальным каталогам/стандартам (`AGENTS.md` §2.6, §2.9).")

with open(OUT, "w", encoding="utf-8") as fh:
    fh.write("\n".join(L) + "\n")

import os
print("Wrote", OUT, "bytes:", os.path.getsize(OUT), "lines:", len(L))
