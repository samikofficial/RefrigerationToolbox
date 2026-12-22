#!/usr/bin/env python3
"""
Zero-dependency CLI to import verified manufacturer compressor CSV tables
(Dorin / Copeland / Frascold / BITZER) into canonical data/verified/*.json format.

Strict AGENTS.md invariants:
  - Requires explicit --manufacturer, --source-id, --source-sha256 (64-hex).
  - Blank numeric cells become explicit JSON `null` (zero invented defaults).
  - Rejects NaN / Infinity / malformed numbers.
  - Marks records outside the closed 9-refrigerant v1 list with `v1_refrigerant_scope: false`.
"""

import argparse
import csv
import json
import math
import re
import sys
from pathlib import Path

ALLOWED_MANUFACTURERS = {"Dorin", "Copeland", "Frascold", "BITZER"}
V1_REFRIGERANTS = {"R404A", "R134a", "R507", "R448A", "R449A", "R32", "R410A", "R290", "R717"}
HEX64_RE = re.compile(r"^[0-9a-fA-F]{64}$")

NUMERIC_FIELDS = (
    "displacement_50hz_m3_h",
    "displacement_60hz_m3_h",
    "oil_charge_dm3",
    "weight_kg",
    "max_operating_current_a",
    "locked_rotor_current_a",
    "max_lp_bar_g",
    "max_hp_bar_g",
)


def parse_optional_float(raw: str | None, field: str, row_num: int) -> float | None:
    if raw is None:
        return None
    s = raw.strip()
    if s == "" or s.lower() in {"-", "n/a", "null", "none"}:
        return None
    # Normalize European decimal comma only when unambiguous
    normalized = s.replace(",", ".") if s.count(",") == 1 and "." not in s else s
    try:
        val = float(normalized)
    except ValueError as exc:
        raise ValueError(f"Row {row_num}: invalid numeric value {s!r} for '{field}'") from exc
    if not math.isfinite(val):
        raise ValueError(f"Row {row_num}: non-finite value {s!r} for '{field}'")
    return val


def parse_optional_int(raw: str | None, field: str, row_num: int) -> int | None:
    if raw is None:
        return None
    s = raw.strip()
    if s == "" or s.lower() in {"-", "n/a", "null", "none"}:
        return None
    try:
        val = int(s)
    except ValueError as exc:
        raise ValueError(f"Row {row_num}: invalid integer value {s!r} for '{field}'") from exc
    return val


def import_csv_to_records(
    csv_path: Path,
    manufacturer: str,
    source_id: str,
    source_sha256: str,
) -> dict:
    if manufacturer not in ALLOWED_MANUFACTURERS:
        raise ValueError(f"Unsupported manufacturer {manufacturer!r}; allowed: {sorted(ALLOWED_MANUFACTURERS)}")
    if not source_id.strip():
        raise ValueError("--source-id must be non-empty")
    if not HEX64_RE.match(source_sha256):
        raise ValueError(f"--source-sha256 must be exactly 64 hex chars, got {source_sha256!r}")

    records: list[dict] = []
    with csv_path.open("r", encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)
        if not reader.fieldnames or "model" not in reader.fieldnames:
            raise ValueError("CSV must include at least a 'model' header column")

        for row_num, row in enumerate(reader, start=2):
            model = (row.get("model") or "").strip()
            if not model:
                raise ValueError(f"Row {row_num}: blank 'model' cell (forward-fill is prohibited)")

            series = (row.get("series") or manufacturer).strip()
            refrigerant_raw = (row.get("refrigerant") or "").strip()
            if refrigerant_raw:
                tokens = [t.strip() for t in re.split(r"[,;/]", refrigerant_raw) if t.strip()]
                in_v1 = all(t in V1_REFRIGERANTS for t in tokens)
            else:
                in_v1 = True

            rec: dict = {
                "manufacturer": manufacturer,
                "series": series,
                "model": model,
                "v1_refrigerant_scope": in_v1,
                "refrigerant_raw": refrigerant_raw or None,
                "motor_version": (row.get("motor_version") or "standard").strip(),
                "oil_type": (row.get("oil_type") or "").strip() or None,
                "max_operating_current_a_raw": (row.get("max_operating_current_a_raw") or "").strip() or None,
                "page": parse_optional_int(row.get("page"), "page", row_num),
                "source_id": source_id,
                "source_sha256": source_sha256.lower(),
            }
            for field in NUMERIC_FIELDS:
                rec[field] = parse_optional_float(row.get(field), field, row_num)
            records.append(rec)

    return {
        "schemaVersion": "1.0",
        "status": "pending_pdf_verification",
        "manufacturer": manufacturer,
        "source_id": source_id,
        "source_sha256": source_sha256.lower(),
        "total_records": len(records),
        "records": records,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Import verified manufacturer compressor CSV into canonical JSON.")
    parser.add_argument("--csv", required=True, help="Input CSV file path")
    parser.add_argument("--out", required=True, help="Output JSON file path")
    parser.add_argument("--manufacturer", required=True, choices=sorted(ALLOWED_MANUFACTURERS))
    parser.add_argument("--source-id", required=True, help="Source identifier registered in sources/manifest.json")
    parser.add_argument("--source-sha256", required=True, help="64-hex SHA-256 of the source PDF")
    args = parser.parse_args(argv)

    payload = import_csv_to_records(
        csv_path=Path(args.csv),
        manufacturer=args.manufacturer,
        source_id=args.source_id,
        source_sha256=args.source_sha256,
    )
    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False, allow_nan=False) + "\n", encoding="utf-8")
    print(f"Imported {payload['total_records']} {args.manufacturer} record(s) -> {out_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
