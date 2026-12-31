#!/usr/bin/env python3
"""
Offline deterministic ETL for Refrigeration Toolbox verified BITZER catalog.
Reads ONLY data/verified/ and sources/manifest.json; never modifies sources/originals/ or data/golden/.
Generates:
  - data/verified/equipment_catalog_v1.sqlite
  - data/verified/catalog_manifest_v1.json
"""

import hashlib
import json
import os
import re
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA_VERIFIED = ROOT / "data" / "verified"
SOURCES_MANIFEST = ROOT / "sources" / "manifest.json"
SQLITE_OUT = DATA_VERIFIED / "equipment_catalog_v1.sqlite"
MANIFEST_OUT = DATA_VERIFIED / "catalog_manifest_v1.json"

V1_REFRIGERANTS = {"R404A", "R134a", "R507", "R448A", "R449A", "R32", "R410A", "R290", "R717"}


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def map_compressor_type(series: str) -> str:
    if series in {"ECOLINE_HFC_HFO", "ECOLINE_H_HEAT_PUMP", "ECOLINE_PRO_HYDROCARBONS", "ECOLINE_R410A"}:
        return "reciprocating_semihermetic"
    if series == "TWO_STAGE_RECIPROCATING":
        return "two_stage_reciprocating"
    if series == "NH3_OPEN_WA":
        return "reciprocating_open"
    if series in {"HS", "HS_R448A_LT", "CSH", "CSW", "CSVH_CSVW"}:
        return "screw_semihermetic"
    raise ValueError(f"Unsupported series for v1 compressor_type mapping: {series}")


def map_motor_version(raw) -> str:
    if raw in (1, "1", "M1"):
        return "M1"
    if raw in (2, "2", "M2"):
        return "M2"
    if raw in (3, "3", "M3"):
        return "M3"
    return "standard"


def parse_dual_current_400v(raw_str: str | None) -> tuple[float | None, float | None]:
    """Parses '4.9 / 2.8' (230V / 400V) or single float string -> (i_230v, i_400v)."""
    if not raw_str:
        return None, None
    s = str(raw_str).strip()
    if "/" in s:
        parts = [p.strip() for p in s.split("/") if p.strip()]
        if len(parts) == 2:
            try:
                return float(parts[0]), float(parts[1])
            except ValueError:
                return None, None
    try:
        val = float(s)
        return None, val
    except ValueError:
        return None, None


def create_schema(conn: sqlite3.Connection) -> None:
    conn.executescript(
        """
        PRAGMA foreign_keys = ON;

        CREATE TABLE data_sources (
            source_id           TEXT PRIMARY KEY NOT NULL,
            title               TEXT NOT NULL,
            publisher           TEXT NOT NULL,
            document_code       TEXT NOT NULL,
            version             TEXT NOT NULL,
            published_date      TEXT,
            retrieved_date      TEXT NOT NULL,
            sha256              TEXT NOT NULL CHECK (length(sha256) = 64),
            verification_status TEXT NOT NULL CHECK (verification_status IN ('verified', 'pending_verification', 'deprecated')),
            notes               TEXT
        );

        CREATE TABLE compressors (
            compressor_id             TEXT PRIMARY KEY NOT NULL,
            manufacturer              TEXT NOT NULL CHECK (manufacturer IN ('BITZER', 'Dorin', 'Copeland', 'Frascold')),
            series                    TEXT NOT NULL,
            model                     TEXT NOT NULL,
            compressor_type           TEXT NOT NULL CHECK (compressor_type IN (
                                          'reciprocating_semihermetic', 'reciprocating_open',
                                          'two_stage_reciprocating', 'screw_semihermetic',
                                          'screw_open', 'scroll'
                                      )),
            motor_version             TEXT NOT NULL CHECK (motor_version IN ('M1', 'M2', 'M3', 'standard')),
            displacement_m3_h_50hz    REAL CHECK (displacement_m3_h_50hz IS NULL OR displacement_m3_h_50hz > 0),
            displacement_m3_h_60hz    REAL CHECK (displacement_m3_h_60hz IS NULL OR displacement_m3_h_60hz > 0),
            cylinder_count            INTEGER,
            bore_mm                   REAL,
            stroke_mm                 REAL,
            max_lp_bar_g              REAL,
            max_hp_bar_g              REAL,
            oil_type                  TEXT,
            oil_charge_dm3            REAL,
            weight_kg                 REAL,
            nominal_voltage_v         INTEGER,
            max_operating_current_a   REAL,
            suction_connection_mm     REAL,
            discharge_connection_mm   REAL,
            capacity_control_json     TEXT,
            source_id                 TEXT NOT NULL REFERENCES data_sources(source_id),
            UNIQUE (manufacturer, model, motor_version)
        );

        CREATE TABLE en12900_polynomials (
            polynomial_id             TEXT PRIMARY KEY NOT NULL,
            compressor_id             TEXT NOT NULL REFERENCES compressors(compressor_id) ON DELETE CASCADE,
            refrigerant_code          TEXT NOT NULL CHECK (refrigerant_code IN (
                                          'R404A', 'R134a', 'R507', 'R448A', 'R449A', 'R32', 'R410A', 'R290', 'R717'
                                      )),
            nominal_frequency_hz      INTEGER NOT NULL CHECK (nominal_frequency_hz > 0),
            operating_mode            TEXT NOT NULL DEFAULT 'standard' CHECK (operating_mode IN (
                                          'standard', 'economizer', 'subcooler', 'part_load', 'vfd_curve'
                                      )),
            rating_standard           TEXT NOT NULL CHECK (rating_standard IN ('EN12900', 'AHRI540', 'Manufacturer')),
            rating_condition_code     TEXT NOT NULL,
            ref_temp_type             TEXT NOT NULL CHECK (ref_temp_type IN ('dew_point', 'bubble_point', 'midpoint')),
            poly_temp_unit            TEXT NOT NULL CHECK (poly_temp_unit IN ('C', 'F')),
            poly_output_unit          TEXT NOT NULL CHECK (poly_output_unit IN ('W', 'kW', 'BTU_h', 'A', 'kg_h', 'lb_h')),
            rating_suction_gas_temp_c REAL,
            rating_superheat_k        REAL,
            rating_subcooling_k       REAL NOT NULL,
            metric_type               TEXT NOT NULL CHECK (metric_type IN (
                                          'cooling_capacity', 'power_input', 'current', 'mass_flow'
                                      )),
            c1 REAL NOT NULL, c2 REAL NOT NULL, c3 REAL NOT NULL, c4 REAL NOT NULL, c5 REAL NOT NULL,
            c6 REAL NOT NULL, c7 REAL NOT NULL, c8 REAL NOT NULL, c9 REAL NOT NULL, c10 REAL NOT NULL,
            poly_t_evap_min_c         REAL NOT NULL,
            poly_t_evap_max_c         REAL NOT NULL,
            poly_t_cond_min_c         REAL NOT NULL,
            poly_t_cond_max_c         REAL NOT NULL,
            source_id                 TEXT NOT NULL REFERENCES data_sources(source_id),
            CHECK (
                (rating_suction_gas_temp_c IS NOT NULL AND rating_superheat_k IS NULL)
                OR (rating_suction_gas_temp_c IS NULL AND rating_superheat_k IS NOT NULL)
            ),
            CHECK (poly_t_evap_min_c < poly_t_evap_max_c AND poly_t_cond_min_c < poly_t_cond_max_c),
            UNIQUE (
                compressor_id, refrigerant_code, nominal_frequency_hz,
                operating_mode, rating_standard, rating_condition_code, metric_type
            )
        );

        CREATE TABLE operating_envelopes (
            envelope_id               TEXT PRIMARY KEY NOT NULL,
            compressor_id             TEXT NOT NULL REFERENCES compressors(compressor_id) ON DELETE CASCADE,
            refrigerant_code          TEXT NOT NULL CHECK (refrigerant_code IN (
                                          'R404A', 'R134a', 'R507', 'R448A', 'R449A', 'R32', 'R410A', 'R290', 'R717'
                                      )),
            nominal_frequency_hz      INTEGER NOT NULL CHECK (nominal_frequency_hz > 0),
            operating_mode            TEXT NOT NULL DEFAULT 'standard' CHECK (operating_mode IN (
                                          'standard', 'economizer', 'subcooler', 'part_load', 'vfd_curve'
                                      )),
            ref_temp_type             TEXT NOT NULL CHECK (ref_temp_type IN ('dew_point', 'bubble_point', 'midpoint')),
            min_suction_superheat_k   REAL NOT NULL CHECK (min_suction_superheat_k >= 0),
            max_suction_gas_temp_c    REAL,
            max_discharge_temp_c      REAL,
            min_pressure_diff_bar     REAL CHECK (min_pressure_diff_bar IS NULL OR min_pressure_diff_bar >= 0),
            max_pressure_diff_bar     REAL CHECK (max_pressure_diff_bar IS NULL OR max_pressure_diff_bar > 0),
            min_pressure_ratio        REAL CHECK (min_pressure_ratio IS NULL OR min_pressure_ratio >= 1.0),
            max_pressure_ratio        REAL CHECK (max_pressure_ratio IS NULL OR max_pressure_ratio > 1.0),
            source_id                 TEXT NOT NULL REFERENCES data_sources(source_id),
            UNIQUE (compressor_id, refrigerant_code, nominal_frequency_hz, operating_mode)
        );

        CREATE TABLE envelope_zones (
            zone_id                   TEXT PRIMARY KEY NOT NULL,
            envelope_id               TEXT NOT NULL REFERENCES operating_envelopes(envelope_id) ON DELETE CASCADE,
            zone_kind                 TEXT NOT NULL CHECK (zone_kind IN (
                                          'unrestricted',
                                          'additional_cooling_required',
                                          'minimum_superheat_required',
                                          'additional_cooling_and_min_superheat',
                                          'discharge_temp_protection',
                                          'limited_capacity_control'
                                      )),
            required_cooling_method   TEXT,
            min_required_superheat_k  REAL CHECK (min_required_superheat_k IS NULL OR min_required_superheat_k >= 0),
            min_superheat_strict_gt   INTEGER NOT NULL DEFAULT 0 CHECK (min_superheat_strict_gt IN (0, 1)),
            note                      TEXT
        );

        CREATE TABLE envelope_vertices (
            zone_id                   TEXT NOT NULL REFERENCES envelope_zones(zone_id) ON DELETE CASCADE,
            vertex_order              INTEGER NOT NULL,
            t_evap_c                  REAL NOT NULL,
            t_cond_c                  REAL NOT NULL,
            PRIMARY KEY (zone_id, vertex_order)
        );

        -- Extension tables per architecture/03-storage-reports-and-catalog-spec.md §5.2
        CREATE TABLE compressor_electrical (
            electrical_id             TEXT PRIMARY KEY NOT NULL,
            compressor_id             TEXT NOT NULL REFERENCES compressors(compressor_id) ON DELETE CASCADE,
            voltage_v                 INTEGER NOT NULL CHECK (voltage_v > 0),
            frequency_hz              INTEGER NOT NULL CHECK (frequency_hz > 0),
            start_type                TEXT NOT NULL,
            max_operating_current_a   REAL CHECK (max_operating_current_a IS NULL OR max_operating_current_a > 0),
            locked_rotor_current_a    REAL CHECK (locked_rotor_current_a IS NULL OR locked_rotor_current_a > 0),
            motor_version             TEXT NOT NULL,
            source_id                 TEXT NOT NULL REFERENCES data_sources(source_id)
        );

        CREATE TABLE rating_grid_points (
            point_id                  TEXT PRIMARY KEY NOT NULL,
            model                     TEXT NOT NULL,
            refrigerant_code          TEXT NOT NULL CHECK (refrigerant_code IN (
                                          'R404A', 'R134a', 'R507', 'R448A', 'R449A', 'R32', 'R410A', 'R290', 'R717'
                                      )),
            frequency_hz              INTEGER NOT NULL CHECK (frequency_hz > 0),
            suction_gas_temp_c        REAL NOT NULL,
            subcooling_k              REAL NOT NULL,
            to_c                      REAL NOT NULL,
            tc_c                      REAL NOT NULL,
            cooling_capacity_w        REAL NOT NULL CHECK (cooling_capacity_w > 0),
            power_input_kw            REAL NOT NULL CHECK (power_input_kw > 0),
            source_id                 TEXT NOT NULL REFERENCES data_sources(source_id),
            page                      INTEGER,
            table_ref                 TEXT
        );

        CREATE TABLE secondary_fluid_properties (
            point_id                    TEXT PRIMARY KEY NOT NULL,
            fluid_kind                  TEXT NOT NULL CHECK (fluid_kind IN ('water', 'meg', 'mpg')),
            coolprop_fluid_string       TEXT NOT NULL,
            concentration_mass_fraction REAL NOT NULL CHECK (concentration_mass_fraction >= 0.0 AND concentration_mass_fraction <= 1.0),
            reference_pressure_pa       REAL NOT NULL CHECK (reference_pressure_pa > 0),
            t_freeze_k                  REAL NOT NULL CHECK (t_freeze_k > 0),
            t_min_valid_k               REAL NOT NULL CHECK (t_min_valid_k > 0),
            t_max_valid_k               REAL NOT NULL CHECK (t_max_valid_k > t_min_valid_k),
            t_k                         REAL NOT NULL CHECK (t_k > 0),
            density_kg_m3               REAL NOT NULL CHECK (density_kg_m3 > 0),
            cp_j_kgk                    REAL NOT NULL CHECK (cp_j_kgk > 0),
            viscosity_pa_s              REAL NOT NULL CHECK (viscosity_pa_s > 0),
            conductivity_w_mk           REAL NOT NULL CHECK (conductivity_w_mk > 0),
            source_id                   TEXT NOT NULL REFERENCES data_sources(source_id)
        );

        CREATE TABLE rf_pue7_copper_cables (
            cable_id                  TEXT PRIMARY KEY NOT NULL,
            cross_section_mm2         REAL NOT NULL CHECK (cross_section_mm2 > 0),
            cores                     INTEGER NOT NULL CHECK (cores > 0),
            insulation                TEXT NOT NULL,
            installation              TEXT NOT NULL,
            max_continuous_current_a  REAL NOT NULL CHECK (max_continuous_current_a > 0),
            resistivity_20c_ohm_mm2_m REAL NOT NULL CHECK (resistivity_20c_ohm_mm2_m > 0),
            verification_status       TEXT NOT NULL,
            source_id                 TEXT NOT NULL REFERENCES data_sources(source_id)
        );

        CREATE TABLE rf_climate_stations (
            station_id                   TEXT PRIMARY KEY NOT NULL,
            city_ru                      TEXT NOT NULL,
            city_en                      TEXT NOT NULL,
            t_ext_0_98_c                 REAL NOT NULL,
            t_hottest_month_mean_max_c   REAL NOT NULL,
            verification_status          TEXT NOT NULL,
            source_id                    TEXT NOT NULL REFERENCES data_sources(source_id)
        );

        CREATE TABLE food_thermal_properties (
            product_id                TEXT PRIMARY KEY NOT NULL,
            name_en                   TEXT NOT NULL,
            name_ru                   TEXT NOT NULL,
            water_fraction            REAL NOT NULL CHECK (water_fraction >= 0.0 AND water_fraction <= 1.0),
            cryoscopic_temp_c         REAL NOT NULL,
            cp_above_freezing_kj_kgk  REAL NOT NULL CHECK (cp_above_freezing_kj_kgk > 0),
            cp_below_freezing_kj_kgk  REAL NOT NULL CHECK (cp_below_freezing_kj_kgk > 0),
            latent_heat_kj_kg         REAL NOT NULL CHECK (latent_heat_kj_kg >= 0),
            verification_status       TEXT NOT NULL,
            source_id                 TEXT NOT NULL REFERENCES data_sources(source_id)
        );

        CREATE TABLE rmrs_marine_limits (
            profile_id                TEXT PRIMARY KEY NOT NULL,
            roll_static_deg           REAL NOT NULL CHECK (roll_static_deg > 0),
            roll_dynamic_deg          REAL NOT NULL CHECK (roll_dynamic_deg > 0),
            trim_static_deg           REAL NOT NULL CHECK (trim_static_deg > 0),
            trim_dynamic_deg          REAL NOT NULL CHECK (trim_dynamic_deg > 0),
            seawater_standard_c       REAL NOT NULL,
            seawater_tropical_c       REAL NOT NULL,
            min_standby_compressors   INTEGER NOT NULL CHECK (min_standby_compressors >= 0),
            min_standby_seawater_pumps INTEGER NOT NULL CHECK (min_standby_seawater_pumps >= 0),
            min_standby_brine_pumps   INTEGER NOT NULL CHECK (min_standby_brine_pumps >= 0),
            verification_status       TEXT NOT NULL,
            source_id                 TEXT NOT NULL REFERENCES data_sources(source_id)
        );

        CREATE TABLE heat_exchangers (
            hx_id                     TEXT PRIMARY KEY NOT NULL,
            manufacturer              TEXT NOT NULL CHECK (manufacturer IN ('Guntner', 'Thermofin')),
            hx_type                   TEXT NOT NULL CHECK (hx_type IN ('air_cooler', 'condenser')),
            series                    TEXT NOT NULL,
            model                     TEXT NOT NULL,
            refrigerant_code          TEXT NOT NULL CHECK (refrigerant_code IN (
                                          'R404A', 'R134a', 'R507', 'R448A', 'R449A', 'R32', 'R410A', 'R290', 'R717'
                                      )),
            rating_standard           TEXT NOT NULL CHECK (rating_standard IN ('EN328', 'EN327', 'Manufacturer')),
            rating_condition_code     TEXT NOT NULL,
            nominal_capacity_kw       REAL NOT NULL CHECK (nominal_capacity_kw > 0),
            delta_t_k                 REAL NOT NULL CHECK (delta_t_k > 0),
            fin_spacing_mm            REAL CHECK (fin_spacing_mm IS NULL OR fin_spacing_mm > 0),
            airflow_m3_h              REAL CHECK (airflow_m3_h IS NULL OR airflow_m3_h > 0),
            air_throw_m               REAL CHECK (air_throw_m IS NULL OR air_throw_m > 0),
            surface_area_m2           REAL CHECK (surface_area_m2 IS NULL OR surface_area_m2 > 0),
            fan_count                 INTEGER CHECK (fan_count IS NULL OR fan_count > 0),
            fan_power_w               REAL CHECK (fan_power_w IS NULL OR fan_power_w >= 0),
            weight_kg                 REAL CHECK (weight_kg IS NULL OR weight_kg > 0),
            source_id                 TEXT NOT NULL REFERENCES data_sources(source_id),
            page                      INTEGER,
            table_ref                 TEXT,
            UNIQUE (manufacturer, model, rating_condition_code, refrigerant_code)
        );
        """
    )


def main() -> int:
    manifest_data = json.loads(SOURCES_MANIFEST.read_text(encoding="utf-8-sig"))
    ecoline_data = json.loads((DATA_VERIFIED / "bitzer_ecoline_full_catalog.json").read_text(encoding="utf-8"))
    screw_data = json.loads((DATA_VERIFIED / "bitzer_screw_full_catalog.json").read_text(encoding="utf-8"))
    r410a_data = json.loads((DATA_VERIFIED / "bitzer_r410a_rating_grid.json").read_text(encoding="utf-8"))
    copeland_path = DATA_VERIFIED / "copeland_stream_verified_v1.json"
    copeland_data = json.loads(copeland_path.read_text(encoding="utf-8")) if copeland_path.exists() else None
    dorin_path = DATA_VERIFIED / "dorin_h_series_verified_v1.json"
    dorin_data = json.loads(dorin_path.read_text(encoding="utf-8")) if dorin_path.exists() else None
    frascold_path = DATA_VERIFIED / "frascold_recip_verified_v1.json"
    frascold_data = json.loads(frascold_path.read_text(encoding="utf-8")) if frascold_path.exists() else None
    sec_fluids_path = DATA_VERIFIED / "secondary_fluids_coolprop_v1.json"
    sec_fluids_data = json.loads(sec_fluids_path.read_text(encoding="utf-8"))
    sec_fluids_sha = sha256_file(sec_fluids_path)
    sec_source_id = f"coolprop-{sec_fluids_data['coolprop_version']}-incomp"

    pue_path = DATA_VERIFIED / "rf_pue7_copper_cables_v1.json"
    pue_data = json.loads(pue_path.read_text(encoding="utf-8"))
    pue_sha = sha256_file(pue_path)

    sp131_path = DATA_VERIFIED / "rf_sp131_climate_stations_v1.json"
    sp131_data = json.loads(sp131_path.read_text(encoding="utf-8"))
    sp131_sha = sha256_file(sp131_path)

    food_path = DATA_VERIFIED / "food_thermal_properties_v1.json"
    food_data = json.loads(food_path.read_text(encoding="utf-8"))
    food_sha = sha256_file(food_path)

    rmrs_path = DATA_VERIFIED / "rmrs_marine_limits_v1.json"
    rmrs_data = json.loads(rmrs_path.read_text(encoding="utf-8"))
    rmrs_sha = sha256_file(rmrs_path)

    ecoline_v1 = [r for r in ecoline_data["records"] if r.get("v1_refrigerant_scope") is True]
    screw_v1 = [r for r in screw_data["records"] if r.get("v1_refrigerant_scope") is True]
    r410a_points = r410a_data["points"]

    if SQLITE_OUT.exists():
        SQLITE_OUT.unlink()

    conn = sqlite3.connect(str(SQLITE_OUT))
    try:
        create_schema(conn)

        # 1. Insert data_sources
        catalog_sources = []
        for s in manifest_data["sources"]:
            sid = s["id"]
            sha = s["sha256"].lower()
            if len(sha) != 64:
                raise ValueError(f"Invalid SHA-256 for source {sid}")
            conn.execute(
                """
                INSERT INTO data_sources (
                    source_id, title, publisher, document_code, version,
                    published_date, retrieved_date, sha256, verification_status, notes
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    sid,
                    s["title"],
                    (
                        "Copeland" if sid.startswith("copeland")
                        else "Officine Mario Dorin S.p.A." if sid.startswith("dorin")
                        else "Frascold S.p.A." if sid.startswith("frascold")
                        else "Güntner GmbH & Co. KG" if sid.startswith("guntner")
                        else "thermofin GmbH" if sid.startswith("thermofin")
                        else "BITZER Kühlmaschinenbau GmbH"
                    ),
                    s["version"],
                    s["version"],
                    None,
                    s["addedAt"],
                    sha,
                    "verified",
                    s.get("notes"),
                ),
            )
            catalog_sources.append(
                {
                    "sourceId": sid,
                    "sha256": sha,
                    "verificationStatus": "verified",
                    "licenseStatus": "manufacturer_public_catalog",
                }
            )

        # 1b. Register CoolProp INCOMP secondary-fluid source
        conn.execute(
            """
            INSERT INTO data_sources (
                source_id, title, publisher, document_code, version,
                published_date, retrieved_date, sha256, verification_status, notes
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                sec_source_id,
                "CoolProp INCOMP Secondary Fluid Tables (Water, MEG, MPG)",
                "CoolProp Project",
                f"CoolProp-{sec_fluids_data['coolprop_version']}-INCOMP",
                sec_fluids_data["coolprop_version"],
                None,
                "2026-12-22",
                sec_fluids_sha,
                "verified",
                "Generated via scripts/generate_secondary_fluids.py in Docker python:3.12-slim.",
            ),
        )
        catalog_sources.append(
            {
                "sourceId": sec_source_id,
                "sha256": sec_fluids_sha,
                "verificationStatus": "verified",
                "licenseStatus": "open_source_mit",
            }
        )

        # 1c. Register 4 RF/ASHRAE normative reference sources (pending_verification until official PDFs hashed)
        normative_sources = [
            (pue_data["source_id"], "RF PUE-7 Table 1.3.6 & GOST 22483-2012", "Minenergo RF / Rosstandart", "PUE-7-T1.3.6", pue_sha),
            (sp131_data["source_id"], "SP 131.13330.2020 Table 4.1 Climate Stations", "Minstroy RF", "SP-131.13330.2020", sp131_sha),
            (food_data["source_id"], "ASHRAE Refrigeration Thermal Properties of Foods Table 3", "ASHRAE / VNIKhI", "ASHRAE-FOOD-T3", food_sha),
            (rmrs_data["source_id"], "RMRS Rules Part VII & Part XII Marine Limits", "RMRS", "RMRS-VII-XII", rmrs_sha),
        ]
        for nsid, ntitle, npub, ndoc, nsha in normative_sources:
            conn.execute(
                """
                INSERT INTO data_sources (
                    source_id, title, publisher, document_code, version,
                    published_date, retrieved_date, sha256, verification_status, notes
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (nsid, ntitle, npub, ndoc, "v1", None, "2026-12-22", nsha, "pending_verification", "pending_pdf_verification"),
            )
            catalog_sources.append(
                {
                    "sourceId": nsid,
                    "sha256": nsha,
                    "verificationStatus": "pending_verification",
                    "licenseStatus": "public_normative_reference",
                }
            )

        # 2. Insert compressors + compressor_electrical
        seen_keys: set[tuple[str, str, str]] = set()
        comp_count = 0
        elec_count = 0

        for idx, rec in enumerate(ecoline_v1 + screw_v1):
            model = rec["model"]
            series = rec["series"]
            motor_ver = map_motor_version(rec.get("motor_version"))
            comp_type = map_compressor_type(series)
            key = ("BITZER", model, motor_ver)
            if key in seen_keys:
                # Same physical compressor appears in both HS (p.16) and HS_R448A_LT (p.17) tables
                continue
            seen_keys.add(key)

            comp_id = f"bitzer_{series.lower()}_{re.sub(r'[^a-zA-Z0-9]+', '_', model).strip('_').lower()}_{motor_ver.lower()}"
            disp_50 = rec.get("displacement_50hz_m3_h")
            disp_60 = rec.get("displacement_60hz_m3_h")
            if disp_50 is not None and disp_50 <= 0:
                disp_50 = None
            if disp_60 is not None and disp_60 <= 0:
                disp_60 = None

            i_230, i_400 = parse_dual_current_400v(rec.get("max_operating_current_a_raw"))
            if i_400 is None and rec.get("max_operating_current_a") is not None:
                i_400 = float(rec["max_operating_current_a"])

            cap_ctrl = None
            if rec.get("capacity_steps_raw"):
                cap_ctrl = json.dumps({"capacity_steps_raw": rec["capacity_steps_raw"]}, ensure_ascii=False)

            conn.execute(
                """
                INSERT INTO compressors (
                    compressor_id, manufacturer, series, model, compressor_type, motor_version,
                    displacement_m3_h_50hz, displacement_m3_h_60hz, cylinder_count, bore_mm, stroke_mm,
                    max_lp_bar_g, max_hp_bar_g, oil_type, oil_charge_dm3, weight_kg,
                    nominal_voltage_v, max_operating_current_a, suction_connection_mm,
                    discharge_connection_mm, capacity_control_json, source_id
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    comp_id,
                    "BITZER",
                    series,
                    model,
                    comp_type,
                    motor_ver,
                    disp_50,
                    disp_60,
                    None,
                    None,
                    None,
                    rec.get("max_lp_bar_g"),
                    rec.get("max_hp_bar_g"),
                    None,
                    rec.get("oil_charge_dm3"),
                    rec.get("weight_kg"),
                    400 if i_400 is not None else None,
                    i_400,
                    None,
                    None,
                    cap_ctrl,
                    rec["source_id"],
                ),
            )
            comp_count += 1

            lra_val = rec.get("locked_rotor_current_a")
            if i_400 is not None or lra_val is not None:
                conn.execute(
                    """
                    INSERT INTO compressor_electrical (
                        electrical_id, compressor_id, voltage_v, frequency_hz, start_type,
                        max_operating_current_a, locked_rotor_current_a, motor_version, source_id
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        f"{comp_id}_400v_50hz",
                        comp_id,
                        400,
                        50,
                        "DOL_or_PW",
                        i_400,
                        float(lra_val) if lra_val is not None else None,
                        motor_ver,
                        rec["source_id"],
                    ),
                )
                elec_count += 1
            if i_230 is not None:
                conn.execute(
                    """
                    INSERT INTO compressor_electrical (
                        electrical_id, compressor_id, voltage_v, frequency_hz, start_type,
                        max_operating_current_a, locked_rotor_current_a, motor_version, source_id
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        f"{comp_id}_230v_50hz",
                        comp_id,
                        230,
                        50,
                        "DOL_or_PW",
                        i_230,
                        None,
                        motor_ver,
                        rec["source_id"],
                    ),
                )
                elec_count += 1

        # 3. Insert R410A rating_grid_points
        grid_count = 0
        for idx, pt in enumerate(r410a_points):
            ref = pt["refrigerant"]
            if ref not in V1_REFRIGERANTS:
                raise ValueError(f"Out-of-scope refrigerant in rating grid: {ref}")
            pt_id = f"r410a_{pt['model']}_tc{int(pt['tc_c'])}_to{pt['to_c']}_{idx}"
            conn.execute(
                """
                INSERT INTO rating_grid_points (
                    point_id, model, refrigerant_code, frequency_hz,
                    suction_gas_temp_c, subcooling_k, to_c, tc_c,
                    cooling_capacity_w, power_input_kw, source_id, page, table_ref
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    pt_id,
                    pt["model"],
                    ref,
                    int(pt["frequency_hz"]),
                    float(pt["suction_gas_temp_c"]),
                    float(pt["subcooling_k"]),
                    float(pt["to_c"]),
                    float(pt["tc_c"]),
                    float(pt["cooling_capacity_w"]),
                    float(pt["power_input_kw"]),
                    pt["source_id"],
                    pt.get("page"),
                    pt.get("table"),
                ),
            )
            grid_count += 1

        # 4. Insert CoolProp INCOMP secondary_fluid_properties (105 verified rows)
        sec_fluid_count = 0
        for fluid in sec_fluids_data["fluids"]:
            f_kind = fluid["fluid_kind"]
            f_str = fluid["coolprop_fluid_string"]
            conc = float(fluid["concentration_mass_fraction"])
            p_ref = float(fluid["reference_pressure_Pa"])
            t_fr = float(fluid["t_freeze_K"])
            t_min = float(fluid["t_min_valid_K"])
            t_max = float(fluid["t_max_valid_K"])
            for idx, pt in enumerate(fluid["points"]):
                pt_id = f"{f_kind}_{int(round(conc * 100))}pct_{idx}"
                conn.execute(
                    """
                    INSERT INTO secondary_fluid_properties (
                        point_id, fluid_kind, coolprop_fluid_string, concentration_mass_fraction,
                        reference_pressure_pa, t_freeze_k, t_min_valid_k, t_max_valid_k,
                        t_k, density_kg_m3, cp_j_kgk, viscosity_pa_s, conductivity_w_mk, source_id
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        pt_id,
                        f_kind,
                        f_str,
                        conc,
                        p_ref,
                        t_fr,
                        t_min,
                        t_max,
                        float(pt["T_K"]),
                        float(pt["density_kg_m3"]),
                        float(pt["cp_J_kgK"]),
                        float(pt["viscosity_Pa_s"]),
                        float(pt["conductivity_W_mK"]),
                        sec_source_id,
                    ),
                )
                sec_fluid_count += 1

        # 5. Insert RF PUE-7 copper cables (12 rows)
        pue_count = 0
        pue_rho = float(pue_data["conductor_material"]["resistivity_20C_ohm_mm2_per_m"])
        for idx, c in enumerate(pue_data["cables"]):
            conn.execute(
                """
                INSERT INTO rf_pue7_copper_cables (
                    cable_id, cross_section_mm2, cores, insulation, installation,
                    max_continuous_current_a, resistivity_20c_ohm_mm2_m, verification_status, source_id
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    f"pue7_cu_3c_{c['cross_section_mm2']}_{idx}",
                    float(c["cross_section_mm2"]),
                    int(c["cores"]),
                    c["insulation"],
                    c["installation"],
                    float(c["max_continuous_current_A"]),
                    pue_rho,
                    pue_data["verification_status"],
                    pue_data["source_id"],
                ),
            )
            pue_count += 1

        # 6. Insert RF SP 131.13330.2020 climate stations (10 rows)
        station_count = 0
        for s in sp131_data["stations"]:
            st_id = re.sub(r"[^a-z0-9]+", "_", s["city_en"].lower()).strip("_")
            conn.execute(
                """
                INSERT INTO rf_climate_stations (
                    station_id, city_ru, city_en, t_ext_0_98_c, t_hottest_month_mean_max_c,
                    verification_status, source_id
                ) VALUES (?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    st_id,
                    s["city_ru"],
                    s["city_en"],
                    float(s["t_ext_0_98_C"]),
                    float(s["t_hottest_month_mean_max_C"]),
                    sp131_data["verification_status"],
                    sp131_data["source_id"],
                ),
            )
            station_count += 1

        # 7. Insert ASHRAE food thermal properties (8 rows)
        food_count = 0
        for p in food_data["products"]:
            conn.execute(
                """
                INSERT INTO food_thermal_properties (
                    product_id, name_en, name_ru, water_fraction, cryoscopic_temp_c,
                    cp_above_freezing_kj_kgk, cp_below_freezing_kj_kgk, latent_heat_kj_kg,
                    verification_status, source_id
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    p["product_id"],
                    p["name_en"],
                    p["name_ru"],
                    float(p["water_fraction"]),
                    float(p["cryoscopic_temp_C"]),
                    float(p["cp_above_freezing_kJ_kgK"]),
                    float(p["cp_below_freezing_kJ_kgK"]),
                    float(p["latent_heat_kJ_kg"]),
                    food_data["verification_status"],
                    food_data["source_id"],
                ),
            )
            food_count += 1

        # 8. Insert RMRS marine limits (1 row)
        inc = rmrs_data["inclination_limits_deg"]
        sw = rmrs_data["seawater_design_temperatures_C"]
        red = rmrs_data["redundancy_rules"]
        conn.execute(
            """
            INSERT INTO rmrs_marine_limits (
                profile_id, roll_static_deg, roll_dynamic_deg, trim_static_deg, trim_dynamic_deg,
                seawater_standard_c, seawater_tropical_c, min_standby_compressors,
                min_standby_seawater_pumps, min_standby_brine_pumps, verification_status, source_id
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                "rmrs_default_v1",
                float(inc["roll_static_deg"]),
                float(inc["roll_dynamic_deg"]),
                float(inc["trim_static_deg"]),
                float(inc["trim_dynamic_deg"]),
                float(sw["standard_unrestricted_service_C"]),
                float(sw["tropical_service_C"]),
                int(red["min_standby_compressors"]),
                int(red["min_standby_seawater_pumps"]),
                int(red["min_standby_brine_pumps"]),
                rmrs_data["verification_status"],
                rmrs_data["source_id"],
            ),
        )
        rmrs_count = 1

        # 9. Insert verified Copeland Stream compressors & rating grid points
        copeland_v1_count = 0
        if copeland_data is not None:
            for c in copeland_data["compressors"]:
                conn.execute(
                    """
                    INSERT INTO compressors (
                        compressor_id, manufacturer, series, model, compressor_type, motor_version,
                        displacement_m3_h_50hz, cylinder_count, bore_mm, stroke_mm,
                        max_lp_bar_g, max_hp_bar_g, oil_type, oil_charge_dm3, weight_kg,
                        nominal_voltage_v, max_operating_current_a, capacity_control_json, source_id
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        c["compressor_id"],
                        c["manufacturer"],
                        c["series"],
                        c["model"],
                        c["compressor_type"],
                        c["motor_version"],
                        float(c["displacement_m3_h_50hz"]),
                        int(c["cylinder_count"]),
                        float(c["bore_mm"]),
                        float(c["stroke_mm"]),
                        float(c["max_lp_bar_g"]),
                        float(c["max_hp_bar_g"]),
                        c["oil_type"],
                        float(c["oil_charge_dm3"]),
                        float(c["weight_kg"]),
                        int(c["nominal_voltage_v"]),
                        float(c["max_operating_current_a"]),
                        json.dumps(c["capacity_control"]),
                        c["source_id"],
                    ),
                )
                comp_count += 1
                copeland_v1_count += 1
                conn.execute(
                    """
                    INSERT INTO compressor_electrical (
                        electrical_id, compressor_id, voltage_v, frequency_hz, start_type,
                        max_operating_current_a, locked_rotor_current_a, motor_version, source_id
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        f"{c['compressor_id']}_400v_50hz",
                        c["compressor_id"],
                        int(c["nominal_voltage_v"]),
                        50,
                        "YY/Y",
                        float(c["max_operating_current_a"]),
                        float(c["locked_rotor_current_a"]),
                        c["motor_version"],
                        c["source_id"],
                    ),
                )
                elec_count += 1
            for pt in copeland_data["rating_grid_points"]:
                pid = f"copeland_{pt['model']}_{pt['refrigerant_code']}_{int(pt['frequency_hz'])}hz_to{pt['to_c']}_tc{pt['tc_c']}"
                conn.execute(
                    """
                    INSERT INTO rating_grid_points (
                        point_id, model, refrigerant_code, frequency_hz,
                        suction_gas_temp_c, subcooling_k, to_c, tc_c,
                        cooling_capacity_w, power_input_kw, source_id, page, table_ref
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        pid,
                        pt["model"],
                        pt["refrigerant_code"],
                        int(pt["frequency_hz"]),
                        float(pt["suction_gas_temp_c"]),
                        float(pt["subcooling_k"]),
                        float(pt["to_c"]),
                        float(pt["tc_c"]),
                        float(pt["cooling_capacity_w"]),
                        float(pt["power_input_kw"]),
                        pt["source_id"],
                        int(pt["page"]),
                        pt["table_ref"],
                    ),
                )
                grid_count += 1

        # 10. Insert verified Dorin H-series compressors & rating points
        dorin_v1_count = 0
        if dorin_data is not None:
            for c in dorin_data["compressors"]:
                cap_json = json.dumps(c["capacity_control"]) if c.get("capacity_control") is not None else None
                conn.execute(
                    """
                    INSERT INTO compressors (
                        compressor_id, manufacturer, series, model, compressor_type, motor_version,
                        displacement_m3_h_50hz, displacement_m3_h_60hz, cylinder_count, bore_mm, stroke_mm,
                        max_lp_bar_g, max_hp_bar_g, oil_type, oil_charge_dm3, weight_kg,
                        nominal_voltage_v, max_operating_current_a, suction_connection_mm, discharge_connection_mm,
                        capacity_control_json, source_id
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        c["compressor_id"],
                        c["manufacturer"],
                        c["series"],
                        c["model"],
                        c["compressor_type"],
                        c["motor_version"],
                        float(c["displacement_m3_h_50hz"]),
                        float(c["displacement_m3_h_60hz"]) if c.get("displacement_m3_h_60hz") is not None else None,
                        int(c["cylinder_count"]) if c.get("cylinder_count") is not None else None,
                        float(c["bore_mm"]) if c.get("bore_mm") is not None else None,
                        float(c["stroke_mm"]) if c.get("stroke_mm") is not None else None,
                        float(c["max_lp_bar_g"]) if c.get("max_lp_bar_g") is not None else None,
                        float(c["max_hp_bar_g"]) if c.get("max_hp_bar_g") is not None else None,
                        c.get("oil_type"),
                        float(c["oil_charge_dm3"]) if c.get("oil_charge_dm3") is not None else None,
                        float(c["weight_kg"]) if c.get("weight_kg") is not None else None,
                        int(c["nominal_voltage_v"]) if c.get("nominal_voltage_v") is not None else None,
                        float(c["max_operating_current_a"]) if c.get("max_operating_current_a") is not None else None,
                        float(c["suction_connection_mm"]) if c.get("suction_connection_mm") is not None else None,
                        float(c["discharge_connection_mm"]) if c.get("discharge_connection_mm") is not None else None,
                        cap_json,
                        c["source_id"],
                    ),
                )
                comp_count += 1
                dorin_v1_count += 1
                if c.get("max_operating_current_a") is not None and c.get("nominal_voltage_v") is not None:
                    conn.execute(
                        """
                        INSERT INTO compressor_electrical (
                            electrical_id, compressor_id, voltage_v, frequency_hz, start_type,
                            max_operating_current_a, locked_rotor_current_a, motor_version, source_id
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                        (
                            f"{c['compressor_id']}_400v_50hz",
                            c["compressor_id"],
                            int(c["nominal_voltage_v"]),
                            50,
                            "Y",
                            float(c["max_operating_current_a"]),
                            float(c["locked_rotor_current_a"]) if c.get("locked_rotor_current_a") is not None else None,
                            c["motor_version"],
                            c["source_id"],
                        ),
                    )
                    elec_count += 1
            for pt in dorin_data.get("rating_grid_points", []):
                pid = f"dorin_{pt['model']}_{pt['refrigerant_code']}_{int(pt['frequency_hz'])}hz_to{pt['to_c']}_tc{pt['tc_c']}"
                conn.execute(
                    """
                    INSERT INTO rating_grid_points (
                        point_id, model, refrigerant_code, frequency_hz,
                        suction_gas_temp_c, subcooling_k, to_c, tc_c,
                        cooling_capacity_w, power_input_kw, source_id, page, table_ref
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        pid,
                        pt["model"],
                        pt["refrigerant_code"],
                        int(pt["frequency_hz"]),
                        float(pt["suction_gas_temp_c"]),
                        float(pt["subcooling_k"]),
                        float(pt["to_c"]),
                        float(pt["tc_c"]),
                        float(pt["cooling_capacity_w"]),
                        float(pt["power_input_kw"]),
                        pt["source_id"],
                        int(pt["page"]),
                        pt["table_ref"],
                    ),
                )
                grid_count += 1

        # 11. Insert verified Frascold reciprocating compressors
        frascold_v1_count = 0
        if frascold_data is not None:
            for c in frascold_data["compressors"]:
                cap_json = json.dumps(c["capacity_control"]) if c.get("capacity_control") is not None else None
                conn.execute(
                    """
                    INSERT INTO compressors (
                        compressor_id, manufacturer, series, model, compressor_type, motor_version,
                        displacement_m3_h_50hz, displacement_m3_h_60hz, cylinder_count, bore_mm, stroke_mm,
                        max_lp_bar_g, max_hp_bar_g, oil_type, oil_charge_dm3, weight_kg,
                        nominal_voltage_v, max_operating_current_a, suction_connection_mm, discharge_connection_mm,
                        capacity_control_json, source_id
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        c["compressor_id"],
                        c["manufacturer"],
                        c["series"],
                        c["model"],
                        c["compressor_type"],
                        c["motor_version"],
                        float(c["displacement_m3_h_50hz"]),
                        float(c["displacement_m3_h_60hz"]) if c.get("displacement_m3_h_60hz") is not None else None,
                        int(c["cylinder_count"]) if c.get("cylinder_count") is not None else None,
                        float(c["bore_mm"]) if c.get("bore_mm") is not None else None,
                        float(c["stroke_mm"]) if c.get("stroke_mm") is not None else None,
                        float(c["max_lp_bar_g"]) if c.get("max_lp_bar_g") is not None else None,
                        float(c["max_hp_bar_g"]) if c.get("max_hp_bar_g") is not None else None,
                        c.get("oil_type"),
                        float(c["oil_charge_dm3"]) if c.get("oil_charge_dm3") is not None else None,
                        float(c["weight_kg"]) if c.get("weight_kg") is not None else None,
                        int(c["nominal_voltage_v"]) if c.get("nominal_voltage_v") is not None else None,
                        float(c["max_operating_current_a"]) if c.get("max_operating_current_a") is not None else None,
                        float(c["suction_connection_mm"]) if c.get("suction_connection_mm") is not None else None,
                        float(c["discharge_connection_mm"]) if c.get("discharge_connection_mm") is not None else None,
                        cap_json,
                        c["source_id"],
                    ),
                )
                comp_count += 1
                frascold_v1_count += 1
                if c.get("max_operating_current_a") is not None and c.get("nominal_voltage_v") is not None:
                    conn.execute(
                        """
                        INSERT INTO compressor_electrical (
                            electrical_id, compressor_id, voltage_v, frequency_hz, start_type,
                            max_operating_current_a, locked_rotor_current_a, motor_version, source_id
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                        (
                            f"{c['compressor_id']}_400v_50hz",
                            c["compressor_id"],
                            int(c["nominal_voltage_v"]),
                            50,
                            "DOL" if c["model"].startswith("Q4") else "PWS",
                            float(c["max_operating_current_a"]),
                            float(c["locked_rotor_current_a"]) if c.get("locked_rotor_current_a") is not None else None,
                            c["motor_version"],
                            c["source_id"],
                        ),
                    )
                    elec_count += 1

        hx_count = conn.execute("SELECT COUNT(*) FROM heat_exchangers").fetchone()[0]

        conn.commit()

        # Integrity & FK checks
        ic = conn.execute("PRAGMA integrity_check").fetchone()
        if not ic or ic[0] != "ok":
            raise RuntimeError(f"SQLite integrity_check failed: {ic}")
        fk_errors = conn.execute("PRAGMA foreign_key_check").fetchall()
        if fk_errors:
            raise RuntimeError(f"SQLite foreign_key_check failed: {fk_errors}")
    finally:
        conn.close()

    sqlite_sha = sha256_file(SQLITE_OUT)
    sqlite_size = SQLITE_OUT.stat().st_size

    bundle_manifest = {
        "manifestVersion": 1,
        "catalogVersion": "1.0.0",
        "schemaVersion": 1,
        "channel": "dev",
        "minAppVersion": "1.0.0",
        "createdAt": "2026-12-07T00:00:00Z",
        "file": {
            "name": SQLITE_OUT.name,
            "sizeBytes": sqlite_size,
            "sha256": sqlite_sha,
        },
        "contentDigest": sqlite_sha,
        "sources": catalog_sources,
        "recordCounts": {
            "data_sources": len(catalog_sources),
            "ecoline_v1_models": len(ecoline_v1),
            "screw_v1_models": len(screw_v1),
            "copeland_v1_models": copeland_v1_count,
            "dorin_v1_models": dorin_v1_count,
            "frascold_v1_models": frascold_v1_count,
            "compressors_unique": comp_count,
            "compressor_electrical": elec_count,
            "rating_grid_points": grid_count,
            "heat_exchangers": hx_count,
            "secondary_fluid_properties": sec_fluid_count,
            "rf_pue7_copper_cables": pue_count,
            "rf_climate_stations": station_count,
            "food_thermal_properties": food_count,
            "rmrs_marine_limits": rmrs_count,
        },
        "revokedCatalogVersions": [],
        "signingKeyId": "offline-dev-pending-signing",
    }

    MANIFEST_OUT.write_text(json.dumps(bundle_manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Built {SQLITE_OUT.relative_to(ROOT)} ({sqlite_size} bytes, sha256={sqlite_sha})")
    print(f"Counts: ecoline_v1={len(ecoline_v1)}, screw_v1={len(screw_v1)}, total={comp_count}, electrical={elec_count}, r410a_points={grid_count}, secondary_fluid_points={sec_fluid_count}, pue={pue_count}, stations={station_count}, food={food_count}, rmrs={rmrs_count}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
