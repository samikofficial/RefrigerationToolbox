# Multi-Brand Compressor Sources Research: Dorin, Copeland, Frascold

**Date:** 2026-12-22
**Author:** `@rev-eng`
**Scope:** Publicly accessible official documentation, selection software portals, and EN 12900 / AHRI 540 polynomial availability for **Dorin**, **Copeland**, and **Frascold** to plan expansion of `data/verified/equipment_catalog_v1.sqlite` beyond BITZER.
**Strict Rule:** Zero invented specs, zero license/protection bypass, zero scraping. Official PDFs must be downloaded by the user and placed into `sources/originals/` before extraction via `doc-extract`.

---

## 1. Dorin (Officine Mario Dorin S.p.A.)

- **Official Website / Download Area:** https://www.dorin.com/
- **Official Selection Software Portal:** https://selection.dorin.com/ (online selection platform; downloadable desktop software also distributed via Dorin's download area)
- **Relevant Product Series (v1 refrigerants):**
  - **H Series** (semi-hermetic reciprocating compressors for HFC/HFO applications; displacements reported in public catalogs from `4.42` up to `244.78 m³/h`).
- **Standards & EN 12900 Polynomial Availability:**
  - Dorin selection software generates performance data complying with **EN 12900** (cooling capacity `Qo`, power input `Pe`, mass flow, current; standard rating reference: `20 °C` suction gas, `0 K` subcooling).
  - Underlying 10-coefficient polynomials are embedded inside the selection software; **publicly downloadable raw CSV/JSON polynomial packs are NOT published** on the main website (PDF datasheets and rating tables are exported via the selection tool).
- **Recommended PDFs for `sources/originals/`:**
  1. Dorin **H Series** official technical brochure / catalog PDF (displacements, MRA/LRA, oil charge, connections, envelope diagrams).
  2. Exported **EN 12900 rating tables / datasheets** (PDF) from `selection.dorin.com` for target models on v1 refrigerants (`R404A`, `R134a`, `R507`, `R448A`, `R449A`, `R290`).

---

## 2. Copeland (formerly Emerson Climate Technologies)

- **Official Website:** https://www.copeland.com
- **Official Selection Software:**
  - **Copeland Select Online** (web portal, accessible via `copeland.com`)
  - **Select 8** (standalone desktop software)
  - **Copeland Mobile** (iOS / Android app for model lookup, BOM, and rating sheets)
- **Relevant Product Series (v1 refrigerants):**
  - **Stream** semi-hermetic reciprocating compressors (commercial/industrial medium & low temperature).
  - **Copeland Scroll** compressors (e.g., ZB / ZF / ZP series for `R404A`, `R448A`, `R449A`, `R134a`, `R410A`, `R32`).
- **Standards & EN 12900 / AHRI 540 Polynomial Availability:**
  - Performance for cooling capacity `Qo`, power input `P`, mass flow `ṁ`, and current `I` uses standardized **EN 12900 / AHRI 540 10-coefficient polynomials**.
  - **Important advantage:** Inside **Copeland Select Online** / **Select 8**, users can view and export the **AHRI 10-coefficient polynomials** per model and operating condition. (Exact export format/terms must be verified in the user's own Select session — no automated scraping.)
- **Recommended PDFs / Exports for `sources/originals/`:**
  1. Copeland **Stream** semi-hermetic reciprocating product catalog / application guidelines PDF.
  2. Copeland **Scroll** refrigeration/AC product catalog PDF (covering v1 refrigerants).
  3. Official **Select 8 / Select Online** exported datasheets (PDF) including operating envelopes and 10-coefficient polynomial tables for priority models.

---

## 3. Frascold (Frascold S.p.A.)

- **Official Website:** https://www.frascold.it/
- **Official Selection Software:** **FSS3 (Frascold Selection Simulation Software)** — https://www.frascold.it/software
  - Supports semi-hermetic reciprocating and screw compressors, VFD/inverter operation, and economizer cycles.
- **Relevant Product Series (v1 refrigerants):**
  - Semi-hermetic reciprocating compressors.
  - Semi-hermetic screw compressors.
- **Standards & EN 12900 Polynomial Availability:**
  - Published literature adheres to **EN 12900** (50 Hz / 60 Hz rating points for `Qo`, `Pe`, mass flow, current).
  - Underlying **EN 12900 10-coefficient polynomials** are integrated inside the **FSS3** calculation engine; raw polynomial tables are **not publicly distributed** as standalone open CSV/JSON files on the website.
- **Recommended PDFs for `sources/originals/`:**
  1. Frascold **Semi-Hermetic Reciprocating Compressors** technical catalog PDF.
  2. Frascold **Screw Compressors** technical catalog PDF.
  3. Exported **FSS3** performance/envelope PDF sheets for priority models on v1 refrigerants.

---

## 4. Summary Checklist for `sources/originals/` (`doc-extract` Pipeline)

| Brand | Priority PDF / Export to Drop in `sources/originals/` | Standard / Format | Raw 10-Coeff Polynomials Public? |
| :--- | :--- | :--- | :--- |
| **Dorin** | H Series catalog PDF + `selection.dorin.com` datasheets | EN 12900 (PDF) | No (via selection portal) |
| **Copeland** | Stream & Scroll catalog PDFs + Select 8 / Select Online datasheets | EN 12900 / AHRI 540 (PDF / export) | Viewable/exportable per model inside Select |
| **Frascold** | Reciprocating & Screw catalog PDFs + FSS3 datasheets | EN 12900 (PDF) | No (embedded in FSS3) |

**Next Step (User Action):** Drop any of the above official manufacturer PDFs into `sources/originals/`, register their SHA-256 in `sources/manifest.json`, and run the local `doc-extract` pipeline to generate verified JSON tables for `tools/catalog-etl/build_catalog.py`.
