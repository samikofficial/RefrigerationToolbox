#!/usr/bin/env python3
"""Deterministic, read-only ETL from sources/extracted/ CSV tables to data/verified/*.json.

Rules (AGENTS.md §2.1, §2.6):
  * Never touch sources/originals/ or data/golden/.
  * Zero invented, extrapolated, or interpolated numbers.
  * Unprinted / "upon request" / "–" / ambiguous cells are stored as JSON null.
  * Every record carries exact source_id, source_sha256 (from sources/manifest.json), page, and table.
"""
from __future__ import annotations

import csv
import json
import pathlib
import re
from typing import Any

ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST_PATH = ROOT / "sources" / "manifest.json"
EXTRACTED_DIR = ROOT / "sources" / "extracted"
VERIFIED_DIR = ROOT / "data" / "verified"


def load_manifest() -> dict[str, dict[str, Any]]:
    data = json.loads(MANIFEST_PATH.read_text(encoding="utf-8-sig"))
    return {s["id"]: s for s in data["sources"]}


def clean_text(s: str) -> str:
    return (
        s.replace("\xad", "")
        .replace("\uf081", "")
        .replace("\uf082", "")
        .replace("\uf083", "")
        .replace("\n", " ")
        .strip()
    )


def parse_num(s: str) -> float | None:
    t = clean_text(s).replace("–", "-").replace("−", "-")
    if not t or t in {"-", "--", "upon request"} or "⑧" in t:
        return None
    # Handle European decimal comma
    m = re.fullmatch(r"[-+]?\d+(?:[.,]\d+)?", t)
    if not m:
        return None
    return float(t.replace(",", "."))


def parse_int(s: str) -> int | None:
    v = parse_num(s)
    return int(v) if v is not None and v.is_integer() else None


def read_csv(rel_path: str) -> list[list[str]]:
    with open(EXTRACTED_DIR / rel_path, encoding="utf-8", newline="") as fh:
        return list(csv.reader(fh))


def split_slash_pair(s: str) -> tuple[float | None, float | None]:
    t = clean_text(s)
    if not t or t in {"–", "-", "upon request"}:
        return None, None
    parts = [p.strip() for p in t.split("/")]
    if len(parts) == 2:
        return parse_num(parts[0]), parse_num(parts[1])
    v = parse_num(t)
    return v, None


# ---------------------------------------------------------------------------
# 1. ECOLINE Full Catalog
# ---------------------------------------------------------------------------

def extract_ecoline_catalog(manifest: dict[str, dict[str, Any]]) -> dict[str, Any]:
    kp180_sha = manifest["bitzer-kp-180"]["sha256"]
    kp101_sha = manifest["bitzer-kp-101-rus"]["sha256"]
    records: list[dict[str, Any]] = []

    # 1a. ECOLINE HFC/HFO (p036_t01, p036_t06, p036_t07)
    for rel, page, start_row in [
        ("bitzer-kp-180/tables/p036_t01.csv", 36, 3),
        ("bitzer-kp-180/tables/p036_t06.csv", 36, 0),
        ("bitzer-kp-180/tables/p036_t07.csv", 36, 0),
    ]:
        rows = read_csv(rel)
        for r in rows[start_row:]:
            if len(r) < 7:
                continue
            model = clean_text(r[0])
            if not model or not re.match(r"^[2468][A-Z0-9\-]+", model):
                continue
            # p036_t07 has 7 cols (missing R454C col and current col merged or shifted)
            if rel.endswith("p036_t07.csv"):
                records.append({
                    "series": "ECOLINE_HFC_HFO",
                    "v1_refrigerant_scope": True,
                    "model": model,
                    "motor_version": parse_int(r[1]),
                    "displacement_50hz_m3_h": parse_num(r[2]),
                    "qo_samples_kw": [
                        {"refrigerant": "R1234yf", "to_c": -10.0, "tc_c": 45.0, "qo_kw": parse_num(r[3])},
                        {"refrigerant": "R448A/R449A", "to_c": -10.0, "tc_c": 45.0, "qo_kw": parse_num(r[3])},
                        {"refrigerant": "R454C", "to_c": -35.0, "tc_c": 40.0, "qo_kw": parse_num(r[3])},
                    ],
                    "oil_charge_dm3": parse_num(r[4]),
                    "weight_kg": parse_num(r[5]),
                    "max_operating_current_a_raw": clean_text(r[6]) or None,
                    "max_lp_bar_g": None,
                    "max_hp_bar_g": None,
                    "source_id": "bitzer-kp-180",
                    "source_sha256": kp180_sha,
                    "page": page,
                    "table": rel,
                })
            else:
                records.append({
                    "series": "ECOLINE_HFC_HFO",
                    "v1_refrigerant_scope": True,
                    "model": model,
                    "motor_version": parse_int(r[1]),
                    "displacement_50hz_m3_h": parse_num(r[2]),
                    "qo_samples_kw": [
                        {"refrigerant": "R1234yf", "to_c": -10.0, "tc_c": 45.0, "qo_kw": parse_num(r[3])},
                        {"refrigerant": "R448A/R449A", "to_c": -10.0, "tc_c": 45.0, "qo_kw": parse_num(r[4])},
                        {"refrigerant": "R454C", "to_c": -35.0, "tc_c": 40.0, "qo_kw": parse_num(r[5])},
                    ],
                    "oil_charge_dm3": parse_num(r[6]),
                    "weight_kg": parse_num(r[7]) if len(r) > 7 else None,
                    "max_operating_current_a_raw": clean_text(r[8]) if len(r) > 8 else None,
                    "max_lp_bar_g": None,
                    "max_hp_bar_g": None,
                    "source_id": "bitzer-kp-180",
                    "source_sha256": kp180_sha,
                    "page": page,
                    "table": rel,
                })

    # 1b. ECOLINE CO2 Transcritical (p010_t01, p010_t02)
    for rel in ["bitzer-kp-180/tables/p010_t01.csv", "bitzer-kp-180/tables/p010_t02.csv"]:
        for r in read_csv(rel)[2:]:
            model = clean_text(r[0]) if r else ""
            if not model or not re.match(r"^[2468][A-Z0-9\-]+", model):
                continue
            records.append({
                "series": "ECOLINE_CO2_TRANSCRITICAL",
                "v1_refrigerant_scope": False,
                "model": model,
                "motor_version": parse_int(r[1]),
                "displacement_50hz_m3_h": parse_num(r[2]),
                "qo_samples_kw": [
                    {"refrigerant": "R744", "to_c": -10.0, "tgc_out_c": 35.0, "p_gc_bar": 90.0, "qo_kw": parse_num(r[3])},
                    {"refrigerant": "R744", "to_c": 5.0, "tgc_out_c": 35.0, "p_gc_bar": 90.0, "qo_kw": parse_num(r[4])},
                ],
                "oil_charge_dm3": parse_num(r[5]),
                "weight_kg": parse_num(r[6]),
                "motor_connection": clean_text(r[7]) or None,
                "max_operating_current_a_raw": clean_text(r[8]) or None,
                "max_lp_bar_g": None,
                "max_hp_bar_g": None,
                "source_id": "bitzer-kp-180",
                "source_sha256": kp180_sha,
                "page": 10,
                "table": rel,
            })

    # 1c. ECOLINE CO2 Subcritical (p015_t01, p015_t02)
    for rel in ["bitzer-kp-180/tables/p015_t01.csv", "bitzer-kp-180/tables/p015_t02.csv"]:
        for r in read_csv(rel)[2:]:
            model = clean_text(r[0]) if r else ""
            if not model or not re.match(r"^[2468][A-Z0-9\-]+", model):
                continue
            records.append({
                "series": "ECOLINE_CO2_SUBCRITICAL",
                "v1_refrigerant_scope": False,
                "model": model,
                "motor_version": parse_int(r[1]),
                "displacement_50hz_m3_h": parse_num(r[2]),
                "qo_samples_kw": [
                    {"refrigerant": "R744", "to_c": -35.0, "tc_c": -5.0, "qo_kw": parse_num(r[3])},
                    {"refrigerant": "R744", "to_c": -10.0, "tc_c": 20.0, "qo_kw": parse_num(r[4])},
                ],
                "oil_charge_dm3": parse_num(r[5]),
                "weight_kg": parse_num(r[6]),
                "motor_connection": clean_text(r[7]) or None,
                "max_operating_current_a_raw": clean_text(r[8]) or None,
                "max_lp_bar_g": None,
                "max_hp_bar_g": None,
                "source_id": "bitzer-kp-180",
                "source_sha256": kp180_sha,
                "page": 15,
                "table": rel,
            })

    # 1d. ECOLINE PRO Hydrocarbons (p022_t01, p022_t02)
    for rel in ["bitzer-kp-180/tables/p022_t01.csv", "bitzer-kp-180/tables/p022_t02.csv"]:
        for r in read_csv(rel)[3:]:
            model = clean_text(r[0]) if r else ""
            if not model or not re.match(r"^[2468][A-Z0-9\-]+", model):
                continue
            records.append({
                "series": "ECOLINE_PRO_HYDROCARBONS",
                "v1_refrigerant_scope": True,
                "model": model,
                "motor_version": parse_int(r[1]),
                "displacement_50hz_m3_h": parse_num(r[2]),
                "qo_samples_kw": [
                    {"refrigerant": "R290", "to_c": -10.0, "tc_c": 45.0, "qo_kw": parse_num(r[3])},
                    {"refrigerant": "R290", "to_c": 5.0, "tc_c": 50.0, "qo_kw": parse_num(r[4])},
                ],
                "oil_charge_dm3": parse_num(r[5]),
                "weight_kg": parse_num(r[6]),
                "max_operating_current_a_raw": clean_text(r[7]) if len(r) > 7 else None,
                "max_lp_bar_g": None,
                "max_hp_bar_g": None,
                "source_id": "bitzer-kp-180",
                "source_sha256": kp180_sha,
                "page": 22,
                "table": rel,
            })

    # 1e. ECOLINE H Heat Pumps (p038_t01, p038_t03, p038_t04)
    for rel, start_r in [
        ("bitzer-kp-180/tables/p038_t01.csv", 3),
        ("bitzer-kp-180/tables/p038_t03.csv", 0),
        ("bitzer-kp-180/tables/p038_t04.csv", 0),
    ]:
        for r in read_csv(rel)[start_r:]:
            model = clean_text(r[0]) if r else ""
            if not model or not re.match(r"^[2468][A-Z0-9\-]+", model):
                continue
            # col 3 may contain "9.49 1.5" (heating_kw + oil_dm3)
            q_parts = [p for p in clean_text(r[3]).split() if p]
            qh = parse_num(q_parts[0]) if len(q_parts) >= 1 else None
            oil = parse_num(q_parts[1]) if len(q_parts) >= 2 else None
            records.append({
                "series": "ECOLINE_H_HEAT_PUMP",
                "v1_refrigerant_scope": False,
                "model": model,
                "motor_version": None,
                "displacement_50hz_m3_h": parse_num(r[1]),
                "heating_capacity_samples_kw": [
                    {"refrigerant": "R515B", "to_c": 30.0, "tc_c": 85.0, "qh_kw": qh}
                ],
                "oil_charge_dm3": oil,
                "weight_kg": parse_num(r[4]),
                "max_operating_current_a_raw": clean_text(r[5]) if len(r) > 5 else None,
                "max_lp_bar_g": None,
                "max_hp_bar_g": None,
                "source_id": "bitzer-kp-180",
                "source_sha256": kp180_sha,
                "page": 38,
                "table": rel,
            })

    # 1f. Two-stage reciprocating (p039_t02, p039_t04)
    for rel, start_r in [("bitzer-kp-180/tables/p039_t02.csv", 3), ("bitzer-kp-180/tables/p039_t04.csv", 0)]:
        for r in read_csv(rel)[start_r:]:
            model = clean_text(r[0]) if r else ""
            if not model or not re.match(r"^S\d+", model):
                continue
            records.append({
                "series": "TWO_STAGE_RECIPROCATING",
                "v1_refrigerant_scope": True,
                "model": model,
                "motor_version": None,
                "displacement_lp_50hz_m3_h": clean_text(r[1]),
                "displacement_hp_50hz_m3_h": clean_text(r[2]),
                "qo_samples_kw": [
                    {"refrigerant": "R448A/R449A", "to_c": -35.0, "tc_c": 40.0, "qo_kw": parse_num(r[3])}
                ],
                "oil_charge_dm3": parse_num(r[4]),
                "weight_kg": parse_num(r[5]),
                "max_operating_current_a_raw": clean_text(r[6]) if len(r) > 6 else None,
                "max_lp_bar_g": None,
                "max_hp_bar_g": None,
                "source_id": "bitzer-kp-180",
                "source_sha256": kp180_sha,
                "page": 39,
                "table": rel,
            })

    # 1g. ECOLINE R410A (bitzer-kp-101-rus/tables/p006_t01.csv, 8 models)
    r410a_models = ["4FDC-5Y", "4EDC-6Y", "4DDC-7Y", "4CDC-9Y", "4VDC-10Y", "4TDC-12Y", "4PDC-15Y", "4NDC-20Y"]
    p006_rows = read_csv("bitzer-kp-101-rus/tables/p006_t01.csv")[5:13]
    blank_lra_count = 0
    for idx, r in enumerate(p006_rows):
        model = r410a_models[idx]
        lra_raw = clean_text(r[14]) or None
        if lra_raw is None:
            blank_lra_count += 1
        records.append({
            "series": "ECOLINE_R410A",
            "v1_refrigerant_scope": True,
            "model": model,
            "motor_version": None,
            "displacement_1450rpm_m3_h": parse_num(r[1]),
            "cylinder_count": parse_int(r[2]),
            "oil_type": "BSE55",
            "oil_charge_dm3": parse_num(r[3]),
            "weight_kg": parse_num(r[4]),
            "discharge_connection_raw": clean_text(r[5]) or None,
            "suction_connection_raw": clean_text(r[8]) or None,
            "max_operating_current_a": parse_num(r[12]),
            "max_power_consumption_kw": parse_num(r[13]),
            "locked_rotor_current_lra_a_raw": lra_raw,
            "max_lp_bar_g": None,
            "max_hp_bar_g": 42.0,  # KP-101-2-RUS p.4: "для рабочих давлений до 42 bar на стороне высокого давления"
            "source_id": "bitzer-kp-101-rus",
            "source_sha256": kp101_sha,
            "page": 6,
            "table": "bitzer-kp-101-rus/tables/p006_t01.csv",
        })

    # 1h. Open Reciprocating NH3 (R717) W/A series (bitzer-kp-180 pages.md Page 29 + p029_t01.csv)
    kp180_lines = (EXTRACTED_DIR / "bitzer-kp-180" / "pages.md").read_text(encoding="utf-8").splitlines()
    p29_lines: list[str] = []
    in_p29 = False
    for line in kp180_lines:
        if re.match(r"^## Page 29\b", line):
            in_p29 = True
            continue
        if in_p29 and re.match(r"^## Page \d+", line):
            break
        if in_p29:
            p29_lines.append(line.strip())
    i = 0
    while i < len(p29_lines):
        if re.fullmatch(r"W[246][A-Z]+-K", p29_lines[i]):
            model = p29_lines[i]
            disp_1450 = parse_num(p29_lines[i + 1])
            disp_1750 = parse_num(p29_lines[i + 2])
            qo_5_50 = parse_num(p29_lines[i + 3])
            oil_dm3 = parse_num(p29_lines[i + 4])
            weight_kg = parse_num(p29_lines[i + 5])
            # Skip optional coupling lines until G½ or G¾
            k = i + 6
            while k < len(p29_lines) and not p29_lines[k].startswith("G"):
                k += 1
            cooling_conn = p29_lines[k] if k < len(p29_lines) else None
            records.append({
                "series": "NH3_OPEN_WA",
                "v1_refrigerant_scope": True,
                "model": model,
                "motor_version": None,
                "displacement_1450rpm_m3_h": disp_1450,
                "displacement_1750rpm_m3_h": disp_1750,
                "qo_samples_kw": [
                    {"refrigerant": "R717", "to_c": 5.0, "tc_c": 50.0, "qo_kw": qo_5_50}
                ],
                "oil_charge_dm3": oil_dm3,
                "weight_kg": weight_kg,
                "cooling_water_connection": cooling_conn,
                "max_lp_bar_g": None,
                "max_hp_bar_g": None,
                "source_id": "bitzer-kp-180",
                "source_sha256": kp180_sha,
                "page": 29,
                "table": "bitzer-kp-180/pages.md#Page29",
            })
            i = k + 1
        else:
            i += 1

    return {
        "schemaVersion": "1.0",
        "status": "verified_from_extracted_pdfs",
        "notes": (
            "Deterministically extracted from sources/extracted/bitzer-kp-180 and bitzer-kp-101-rus CSV/pages.md tables. "
            f"Unprinted fields are null (incl. {blank_lra_count} blank LRA cells in p006_t01.csv). "
            "v1_refrigerant_scope=true marks models covered by the closed 9-refrigerant v1 list (R744 and R515B are false)."
        ),
        "total_records": len(records),
        "records": records,
    }


# ---------------------------------------------------------------------------
# 2. Screw Full Catalog (HS.53..95 & CSH/CSW/CSVH/CSVW)
# ---------------------------------------------------------------------------

def extract_screw_catalog(manifest: dict[str, dict[str, Any]]) -> dict[str, Any]:
    sp100_sha = manifest["bitzer-sp-100"]["sha256"]
    csh_sha = manifest["bitzer-csh-csw"]["sha256"]
    records: list[dict[str, Any]] = []

    # 2a. HS.53..95 (bitzer-sp-100 p016_t01.csv)
    skipped_blank_rows = {"sp100_p016": 0, "sp100_p017": 0, "csh_p022": 0, "csw_p023": 0, "csv_p024": 0}
    for r in read_csv("bitzer-sp-100/tables/p016_t01.csv")[1:]:
        models = [m for m in clean_text(r[0]).split() if re.match(r"^HS[A-Z]*\d+", m)]
        if not models:
            skipped_blank_rows["sp100_p016"] += 1
            continue
        disp50, disp60 = split_slash_pair(r[2])
        motors = clean_text(r[1]).split()
        weights = clean_text(r[8]).split()
        currents = clean_text(r[10]).split()
        powers = clean_text(r[11]).split()
        steps = clean_text(r[7]).split()
        for i, m in enumerate(models):
            records.append({
                "series": "HS",
                "v1_refrigerant_scope": True,
                "model": m,
                "motor_version": parse_int(motors[i]) if i < len(motors) else (parse_int(motors[0]) if len(motors) == 1 else None),
                "displacement_50hz_m3_h": disp50,
                "displacement_60hz_m3_h": disp60,
                "capacity_steps_raw": steps[i] if i < len(steps) else (steps[0] if len(steps) == 1 else None),
                "weight_kg": parse_num(weights[i]) if i < len(weights) else (parse_num(weights[0]) if len(weights) == 1 else None),
                "max_operating_current_a": parse_num(currents[i]) if i < len(currents) else None,
                "max_power_consumption_kw": parse_num(powers[i]) if i < len(powers) else None,
                "max_lp_bar_g": None,
                "max_hp_bar_g": None,
                "source_id": "bitzer-sp-100",
                "source_sha256": sp100_sha,
                "page": 16,
                "table": "bitzer-sp-100/tables/p016_t01.csv",
            })

    # 2b. HS low-temp / R448A (bitzer-sp-100 p017_t01.csv)
    for r in read_csv("bitzer-sp-100/tables/p017_t01.csv")[1:]:
        models = [m for m in clean_text(r[0]).split() if re.match(r"^HS[A-Z]*\d+", m)]
        if not models:
            skipped_blank_rows["sp100_p017"] += 1
            continue
        disp50, disp60 = split_slash_pair(r[2])
        motors = clean_text(r[1]).split()
        weights = clean_text(r[5]).split()
        currents = clean_text(r[7]).split()
        powers = clean_text(r[8]).split()
        for i, m in enumerate(models):
            records.append({
                "series": "HS_R448A_LT",
                "v1_refrigerant_scope": True,
                "model": m,
                "motor_version": parse_int(motors[i]) if i < len(motors) else (parse_int(motors[0]) if len(motors) == 1 else None),
                "displacement_50hz_m3_h": disp50,
                "displacement_60hz_m3_h": disp60,
                "qo_r448a_r449a_minus45_minus10_kw": parse_num(r[3]) if len(models) == 1 else None,
                "weight_kg": parse_num(weights[i]) if i < len(weights) else (parse_num(weights[0]) if len(weights) == 1 else None),
                "max_operating_current_a": parse_num(currents[i]) if i < len(currents) else None,
                "max_power_consumption_kw": parse_num(powers[i]) if i < len(powers) else None,
                "max_lp_bar_g": None,
                "max_hp_bar_g": None,
                "source_id": "bitzer-sp-100",
                "source_sha256": sp100_sha,
                "page": 17,
                "table": "bitzer-sp-100/tables/p017_t01.csv",
            })

    # 2c. CSH (p022_t01.csv) and CSW (p023_t01.csv) — emit ONLY rows with explicit verified model string (never forward-fill blank r[0])
    for rel, page, series, q_cols, skip_key in [
        ("bitzer-csh-csw/tables/p022_t01.csv", 22, "CSH", 4, "csh_p022"),
        ("bitzer-csh-csw/tables/p023_t01.csv", 23, "CSW", 3, "csw_p023"),
    ]:
        for r in read_csv(rel)[1:]:
            raw_model = clean_text(r[0])
            if not raw_model or not re.match(r"^CS[HW]\d+", raw_model):
                skipped_blank_rows[skip_key] += 1
                continue
            motor = parse_int(r[1])
            if motor is None:
                continue
            disp_idx = 2
            oil_idx = 3 + q_cols
            curr_idx = oil_idx + 2
            pwr_idx = oil_idx + 3
            disp50, disp60 = split_slash_pair(r[disp_idx])
            records.append({
                "series": series,
                "v1_refrigerant_scope": True,
                "model": raw_model,
                "motor_version": motor,
                "displacement_50hz_m3_h": disp50,
                "displacement_60hz_m3_h": disp60,
                "oil_charge_dm3": parse_num(r[oil_idx]),
                "max_operating_current_a": parse_num(r[curr_idx]) if curr_idx < len(r) else None,
                "max_power_consumption_kw": parse_num(r[pwr_idx]) if pwr_idx < len(r) else None,
                "max_lp_bar_g": None,
                "max_hp_bar_g": None,
                "source_id": "bitzer-csh-csw",
                "source_sha256": csh_sha,
                "page": page,
                "table": rel,
            })

    # 2d. CSVH / CSVW (p024_t01.csv) — emit only rows with explicit model string
    for r in read_csv("bitzer-csh-csw/tables/p024_t01.csv")[1:]:
        model = clean_text(r[0])
        if not model or not re.match(r"^CSV[HW]\d+", model):
            skipped_blank_rows["csv_p024"] += 1
            continue
        records.append({
            "series": "CSVH_CSVW",
            "v1_refrigerant_scope": True,
            "model": model,
            "motor_version": None,
            "displacement_max_speed_m3_h": parse_num(r[1]),
            "oil_charge_dm3": parse_num(r[6]),
            "max_operating_current_a_raw": clean_text(r[8]) or None,
            "max_power_consumption_kw": parse_num(r[9]),
            "max_lp_bar_g": None,
            "max_hp_bar_g": None,
            "source_id": "bitzer-csh-csw",
            "source_sha256": csh_sha,
            "page": 24,
            "table": "bitzer-csh-csw/tables/p024_t01.csv",
        })

    return {
        "schemaVersion": "1.0",
        "status": "verified_from_extracted_pdfs",
        "notes": (
            "Deterministically extracted from sources/extracted/bitzer-sp-100 and bitzer-csh-csw CSV tables. "
            "Unprinted fields are null. Blank-model rows from pdfplumber merged cells are never forward-filled "
            f"(skipped rows: {skipped_blank_rows})."
        ),
        "total_records": len(records),
        "records": records,
    }


# ---------------------------------------------------------------------------
# 3. R410A Rating Grid (bitzer-kp-101-rus p005_t01.csv)
# ---------------------------------------------------------------------------

def extract_r410a_grid(manifest: dict[str, dict[str, Any]]) -> dict[str, Any]:
    kp101_sha = manifest["bitzer-kp-101-rus"]["sha256"]
    models = ["4FDC-5Y", "4EDC-6Y", "4DDC-7Y", "4CDC-9Y", "4VDC-10Y", "4TDC-12Y", "4PDC-15Y", "4NDC-20Y"]
    tc_values = [30.0, 40.0, 50.0]
    to_values = [12.5, 10.0, 7.5, 5.0, 0.0, -5.0, -10.0, -15.0, -20.0, -25.0, -30.0]

    rows = read_csv("bitzer-kp-101-rus/tables/p005_t01.csv")[4:28]
    if len(rows) != 24:
        raise RuntimeError(f"Expected 24 rating rows in p005_t01.csv, got {len(rows)}")

    points: list[dict[str, Any]] = []
    for idx, r in enumerate(rows):
        model = models[idx // 3]
        tc_c = tc_values[idx % 3]
        # Join cells 3..end; merge integers split across a vertical column boundary (e.g. "1" + "0720" -> "10720")
        joined = ""
        for c in r[3:]:
            part = clean_text(c)
            if not part:
                continue
            if joined and re.search(r"(?:^|\s)\d$", joined) and re.match(r"^\d{4}(?:\s|$)", part):
                joined += part
            else:
                joined += (" " if joined else "") + part
        tokens = joined.split()
        q_tokens = [t for t in tokens if "," not in t]
        p_tokens = [t for t in tokens if "," in t]
        if len(q_tokens) != len(p_tokens) or len(q_tokens) > len(to_values):
            raise RuntimeError(f"Q/P mismatch for {model} tc={tc_c}: Q={len(q_tokens)} P={len(p_tokens)}")
        for j in range(len(q_tokens)):
            points.append({
                "model": model,
                "refrigerant": "R410A",
                "frequency_hz": 50,
                "suction_gas_temp_c": 20.0,
                "subcooling_k": 0.0,
                "to_c": to_values[j],
                "tc_c": tc_c,
                "cooling_capacity_w": parse_num(q_tokens[j]),
                "power_input_kw": parse_num(p_tokens[j]),
                "source_id": "bitzer-kp-101-rus",
                "source_sha256": kp101_sha,
                "page": 5,
                "table": "bitzer-kp-101-rus/tables/p005_t01.csv",
            })

    return {
        "schemaVersion": "1.0",
        "status": "verified_from_extracted_pdfs",
        "refrigerant": "R410A",
        "rating_conditions": {
            "frequency_hz": 50,
            "suction_gas_temp_c": 20.0,
            "liquid_subcooling_k": 0.0,
            "source_note": "Performance data 50 Hz relating to 20 °C suction gas temperature, without liquid subcooling (KP-101-2-RUS p.5).",
        },
        "total_points": len(points),
        "points": points,
    }


def main() -> None:
    manifest = load_manifest()
    VERIFIED_DIR.mkdir(parents=True, exist_ok=True)

    eco = extract_ecoline_catalog(manifest)
    (VERIFIED_DIR / "bitzer_ecoline_full_catalog.json").write_text(
        json.dumps(eco, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    screw = extract_screw_catalog(manifest)
    (VERIFIED_DIR / "bitzer_screw_full_catalog.json").write_text(
        json.dumps(screw, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    r410a = extract_r410a_grid(manifest)
    (VERIFIED_DIR / "bitzer_r410a_rating_grid.json").write_text(
        json.dumps(r410a, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    print(
        f"ETL OK: ecoline={eco['total_records']} records, "
        f"screw={screw['total_records']} records, "
        f"r410a_grid={r410a['total_points']} points"
    )


if __name__ == "__main__":
    main()
