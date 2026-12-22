# Official RF Standards Sources Checklist (Promotion to `verified_pdf_hashed`)

**Date:** 2026-12-22
**Author:** `@rev-eng`
**Purpose:** Exact official RF standard codes, editions, and public portals for obtaining official PDF documents to drop into `sources/originals/`, hash into `sources/manifest.json`, and promote our `pending_pdf_verification` datasets to `verified_pdf_hashed`.
**Strict Rule:** Zero invented standard numbers or URLs; never bypass paywalls or access controls. Only archive legally obtained official PDFs.

---

## 1. Standards Backing Existing `data/verified/` Datasets

| Dataset in `data/verified/` | Standard Code & Title | Key Sections / Tables | Official Public Portal(s) |
| :--- | :--- | :--- | :--- |
| `rf_pue7_copper_cables_v1.json` | **ПУЭ-7** (Правила устройства электроустановок, 7-е издание) | Глава 1.3, Табл. 1.3.6 (медные 3-жильные кабели с ПВХ изоляцией в воздухе, `1.5..120 мм²`), п. 1.3.11–1.3.12 | `https://docs.cntd.ru/` |
| `rf_pue7_copper_cables_v1.json` | **ГОСТ 22483-2012** (МЭК 60228:2004) «Жилы токопроводящие для кабелей, проводов и шнуров» | Удельное сопротивление меди при `20 °C` (`0.017241 Ом·мм²/м`) | `https://protect.gost.ru/`, `https://docs.cntd.ru/` |
| `rf_sp131_climate_stations_v1.json` | **СП 131.13330.2020** «Строительная климатология» (СНиП 23-01-99*) | Раздел 4, Таблица 4.1 (графы 4 и 5 — теплый период года; с учетом Изм. №2) | `https://docs.cntd.ru/` |
| `rmrs_marine_limits_v1.json` | **Правила классификации и постройки морских судов РМРС** — Часть VII «Механические установки» и Часть XII «Холодильные установки» | Часть VII Табл. 2.3.1-1 (крен/дифферент, температура забортной воды); Часть XII (резервирование) | `https://rs-class.org/` |

## 2. Additional Core RF Refrigeration Standards for Future Promotion

| Module(s) | Standard Code & Title | Scope | Official Public Portal(s) |
| :--- | :--- | :--- | :--- |
| `M02`, `M12` | **СП 109.13330.2012** «Холодильники» (СНиП 2.11.02-87) | Объемно-планировочные решения, теплоизоляция и расчетные режимы холодильников | `https://docs.cntd.ru/` |
| `M01`, `M06`, `M10`, `M14` | **ГОСТ EN 378-1 / 378-2 / 378-3 / 378-4** «Системы холодильные и тепловые насосы. Требования безопасности и охраны окружающей среды» | Классификация безопасности хладагентов (A1/A2L/A3/B2L), лимиты заправки, расчетное давление, машинные отделения | `https://protect.gost.ru/`, `https://docs.cntd.ru/` |

---

## 3. Promotion Procedure (`pending_pdf_verification` → `verified_pdf_hashed`)

1. Download the official PDF from the portal above and save it under `sources/originals/` (never overwrite existing files).
2. Compute its SHA-256 and register the entry in `sources/manifest.json`.
3. Cross-check every numeric row in `data/verified/*.json` against the hashed PDF using the local `.venv-docs` `doc-extract` pipeline.
4. Update `"verification_status"` from `"pending_pdf_verification"` to `"verified_pdf_hashed"` and record `"source_sha256"`, rebuild `data/verified/equipment_catalog_v1.sqlite` via `tools/catalog-etl/build_catalog.py`, and run `tools/catalog-etl/validate_schemas.py`.
