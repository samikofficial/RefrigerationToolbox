#!/usr/bin/env python3
"""
Read-only verification matrix generator for Refrigeration Toolbox (`AGENTS.md` §2.9).
Inspects `sources/manifest.json`, `data/verified/`, `equipment_catalog_v1.sqlite`, and `Tests/`,
and writes a factual status report to `docs/engineering-verification-status.md`.
"""

import hashlib
import json
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA_VERIFIED = ROOT / "data" / "verified"
SOURCES_MANIFEST = ROOT / "sources" / "manifest.json"
SQLITE_PATH = DATA_VERIFIED / "equipment_catalog_v1.sqlite"
CATALOG_MANIFEST = DATA_VERIFIED / "catalog_manifest_v1.json"
TESTS_DIR = ROOT / "Tests"
OUT_MD = ROOT / "docs" / "engineering-verification-status.md"

V1_REFRIGERANTS = [
    ("R404A", "A1", "zeotropic", "R404A.mix"),
    ("R134a", "A1", "pure", "R134a"),
    ("R507", "A1", "azeotropic", "R507A.mix"),
    ("R448A", "A1", "zeotropic", "R448A.mix"),
    ("R449A", "A1", "zeotropic", "R449A.mix"),
    ("R32", "A2L", "pure", "R32"),
    ("R410A", "A1", "quasiAzeotropic", "R410A.mix"),
    ("R290", "A3", "pure", "R290"),
    ("R717", "B2L", "pure", "R717"),
]

MODULES = [
    ("M01", "Single-Stage Vapor Compression Cycle", "CalculationCore/M01CycleCalculator.swift"),
    ("M02", "Cold Room Heat Load (Q1–Q5)", "CalculationCore/M02ColdRoomLoadCalculator.swift"),
    ("M03", "Compressor Selection & Envelope + R410A Grid", "CalculationCore/M03CompressorSelector.swift"),
    ("M04", "Condenser & Evaporator Thermal Sizing", "CalculationCore/M04HeatExchangerCalculator.swift"),
    ("M05", "Expansion Valve & Piping Hydraulics", "CalculationCore/M05ExpansionAndPipingCalculator.swift"),
    ("M06", "Receiver, Vessels & TR TS 032/2013", "CalculationCore/M06VesselsAndOilCalculator.swift"),
    ("M07", "Two-Stage & Economizer Cycles", "CalculationCore/M07TwoStageAndEcoCalculator.swift"),
    ("M08", "Charge, EN 378-1 Safety & Retrofit", "CalculationCore/M08ChargeAndRetrofitCalculator.swift"),
    ("M09", "Annual Energy, COP & Electricity Cost", "CalculationCore/M09EnergyAndCostCalculator.swift"),
    ("M10", "Project Composer & BOM Aggregation", "CalculationCore/M10ProjectComposer.swift"),
    ("M11", "Refrigerant P/T & Field SH/SC Diagnostics", "CalculationCore/M11RefrigerantPTCalculator.swift"),
    ("M12", "Product Cooling/Freezing & Plank Time", "CalculationCore/M12ProductCoolingFreezingCalculator.swift"),
    ("M13", "Electrical, Starting, Cables & Protection", "CalculationCore/M13ElectricalAndAutomationCalculator.swift"),
    ("M14", "Marine Refrigeration (RMRS Rules)", "CalculationCore/M14MarineRefrigerationCalculator.swift"),
    ("M15", "Chillers, Secondary Fluids & SEER/IPLV", "CalculationCore/M15ChillerAndIndustrialCalculator.swift"),
]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    manifest = json.loads(CATALOG_MANIFEST.read_text(encoding="utf-8"))
    sources_manifest = json.loads(SOURCES_MANIFEST.read_text(encoding="utf-8-sig"))

    sqlite_bytes = SQLITE_PATH.stat().st_size
    sqlite_sha = sha256_file(SQLITE_PATH)
    expected_sha = manifest["file"]["sha256"].lower()
    expected_size = int(manifest["file"]["sizeBytes"])
    sha_ok = (sqlite_sha == expected_sha) and (sqlite_bytes == expected_size)

    conn = sqlite3.connect(f"file:{SQLITE_PATH}?mode=ro", uri=True)
    try:
        ic_row = conn.execute("PRAGMA integrity_check").fetchone()
        ic_status = ic_row[0] if ic_row else "unknown"
        fk_errors = conn.execute("PRAGMA foreign_key_check").fetchall()
        table_names = [
            "data_sources",
            "compressors",
            "compressor_electrical",
            "rating_grid_points",
            "secondary_fluid_properties",
            "rf_pue7_copper_cables",
            "rf_climate_stations",
            "food_thermal_properties",
            "rmrs_marine_limits",
        ]
        table_counts = {t: conn.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0] for t in table_names}
        ds_rows = conn.execute(
            "SELECT source_id, verification_status, substr(sha256, 1, 12) FROM data_sources ORDER BY source_id"
        ).fetchall()
    finally:
        conn.close()

    test_files = sorted(str(p.relative_to(ROOT)).replace("\\", "/") for p in TESTS_DIR.rglob("*Tests.swift"))

    # Inspect verified JSON datasets
    thermo_tbl = json.loads((DATA_VERIFIED / "thermo_saturation_tables_v1.json").read_text(encoding="utf-8"))
    thermo_pts = sum(r["point_count"] for r in thermo_tbl["refrigerants"])
    cycle_ref = json.loads((DATA_VERIFIED / "thermo_cycle_reference_cases.json").read_text(encoding="utf-8"))
    sec_fluids = json.loads((DATA_VERIFIED / "secondary_fluids_coolprop_v1.json").read_text(encoding="utf-8"))

    lines = [
        "# Engineering Verification & Readiness Matrix (`AGENTS.md` §2.9)",
        "",
        "> Auto-generated read-only by `scripts/generate_verification_report.py`.",
        "> **Important (`AGENTS.md` §2.9):** AI cross-review is NOT proof of engineering correctness.",
        "> Formal `APPROVED` status requires independent numerical reference data, passing Golden & Boundary tests, and verified primary source citations.",
        "",
        "## 1. SQLite Catalog Integrity Snapshot",
        "",
        f"- **Database:** `data/verified/equipment_catalog_v1.sqlite` (`{sqlite_bytes:,}` bytes)",
        f"- **SHA-256:** `{sqlite_sha}`",
        f"- **Manifest Match:** `{'PASS' if sha_ok else 'FAIL'}` (`channel`: `{manifest['channel']}`, `signingKeyId`: `{manifest['signingKeyId']}`)",
        f"- **`PRAGMA integrity_check`:** `{ic_status}`",
        f"- **`PRAGMA foreign_key_check`:** `{len(fk_errors)} errors`",
        f"- **PDF Originals Hashed (`sources/manifest.json`):** `{len(sources_manifest.get('sources', []))}`",
        f"- **Swift Test Files (`Tests/`):** `{len(test_files)}`",
        "",
        "| SQLite Table | Row Count |",
        "|---|---|",
    ]
    for t in table_names:
        lines.append(f"| `{t}` | {table_counts[t]} |")

    lines += [
        "",
        "## 2. Dataset Verification Tiers",
        "",
        "| Source / Dataset | Tier | Status / SHA-256 (prefix) |",
        "|---|---|---|",
        f"| `thermo_saturation_tables_v1.json` (CoolProp `{thermo_tbl['coolprop_version']}` HEOS, `{thermo_pts}` pts) | `verified_coolprop_heos` | `{thermo_tbl['status']}` |",
        f"| `thermo_cycle_reference_cases.json` (`{cycle_ref['total_cases']}` HEOS cycle cases) | `verified_coolprop_heos` | `{cycle_ref['status']}` |",
        f"| `secondary_fluids_coolprop_v1.json` (CoolProp `{sec_fluids['coolprop_version']}` INCOMP, `{sec_fluids['total_points']}` pts) | `verified_coolprop_heos` | `{sec_fluids['status']}` |",
    ]
    for sid, vstat, sha12 in ds_rows:
        tier = "verified_pdf_hashed" if sid.startswith("bitzer-") else ("verified_coolprop_heos" if sid.startswith("coolprop-") else "pending_pdf_verification")
        lines.append(f"| `{sid}` | `{tier}` | `{vstat}` (`{sha12}…`) |")

    lines += [
        "",
        "## 3. Closed v1 Refrigerants (9/9)",
        "",
        "| Refrigerant | ASHRAE Safety | Glide Class | CoolProp HEOS Name | Approval Status |",
        "|---|---|---|---|---|",
    ]
    for code, safety, glide, cp_name in V1_REFRIGERANTS:
        lines.append(f"| `{code}` | `{safety}` | `{glide}` | `{cp_name}` | `CANDIDATE` (Plan B tabulated; native `libCoolProp` pending on iOS) |")

    lines += [
        "",
        "## 4. Module Readiness Matrix (`M01`–`M15`)",
        "",
        "| Module | Name | Implementation | Approval Status |",
        "|---|---|---|---|",
    ]
    for mid, name, path in MODULES:
        lines.append(f"| `{mid}` | {name} | `sources/{path}` | `CANDIDATE` (awaiting official manufacturer Golden datasets & native HEOS) |")

    lines += [
        "",
        "## 5. Remaining Gates for Formal `APPROVED` & App Store Release",
        "",
        "1. **Native `CoolProp.xcframework` on iOS:** Run `scripts/build_coolprop_xcframework.sh` on macOS and link into the iOS target to replace Plan B constant-`cp` vapor superheat approximation.",
        "2. **macOS / Xcode 16 Build & XCTest:** Verify `.github/workflows/ios-appui-macos-ci.yml` (`xcodegen generate`, `xcodebuild build`, `xcodebuild test`) with `GRDB.swift` and `CryptoKit`.",
        "3. **Official Primary PDFs for Normative Tables:** Archive official PDFs (`СП 131.13330.2020`, `ПУЭ-7`, `ГОСТ 22483-2012`, `ASHRAE Table 3`, `РМРС`) in `sources/originals/` with SHA-256 hashes to upgrade `pending_pdf_verification` -> `verified_pdf_hashed`.",
        "4. **Multi-Brand Manufacturer Golden Datasets:** Add `Dorin`, `Copeland`, and `Frascold` catalogs, full EN 12900 / AHRI 540 10-coefficient polynomials, and numeric operating-envelope polygons (`research/rea/dorin-copeland-frascold-sources.md`).",
        "5. **Production Ed25519 Release Signing:** Switch `catalog_manifest_v1.json` from `channel: \"dev\"` (`offline-dev-pending-signing`) to `channel: \"release\"` using `tools/catalog-etl/sign_manifest.py` and pinned public keys in `CryptoKitCatalogVerifier`.",
        "",
        "## 6. Discovered Swift Test Suites",
        "",
    ]
    for tf in test_files:
        lines.append(f"- `{tf}`")

    OUT_MD.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Wrote {OUT_MD.relative_to(ROOT)} (sha_ok={sha_ok}, ic={ic_status}, fk_errors={len(fk_errors)}, test_files={len(test_files)})")
    return 0 if (sha_ok and ic_status == "ok" and not fk_errors) else 1


if __name__ == "__main__":
    sys.exit(main())
