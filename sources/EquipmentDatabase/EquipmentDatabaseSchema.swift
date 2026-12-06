import Foundation

/// Canonical SQLite DDL schema for the read-only `equipment_catalog.sqlite` database.
/// Matches `architecture/00-system-architecture.md` §5.1 and `AGENTS.md` §2.1, §2.5, §2.6.
public enum EquipmentDatabaseSchema {
    public static let schemaVersion: Int = 1

    public static let ddl: String = """
    PRAGMA foreign_keys = ON;

    -- 1. Data sources provenance registry (AGENTS.md §2.6)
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

    -- 2. Compressor catalog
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

    -- 3. 10-coefficient EN 12900 / AHRI 540 polynomials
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

    -- 4. Compressor operating envelopes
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

    -- 5. Operating envelope zones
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

    -- 6. Polygon vertices in (T_evap_C, T_cond_C)
    CREATE TABLE envelope_vertices (
        zone_id                   TEXT NOT NULL REFERENCES envelope_zones(zone_id) ON DELETE CASCADE,
        vertex_order              INTEGER NOT NULL,
        t_evap_c                  REAL NOT NULL,
        t_cond_c                  REAL NOT NULL,
        PRIMARY KEY (zone_id, vertex_order)
    );
    """
}
