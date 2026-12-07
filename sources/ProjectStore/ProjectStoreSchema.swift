import Foundation

/// Canonical SQLite DDL schema for the user `projects.sqlite` store (`03-storage-reports-and-catalog-spec.md` §3.3).
public enum ProjectStoreSchema {
    public static let schemaVersion: Int = 1
    public static let applicationIdHex: UInt32 = 0x5254_5053 // ASCII 'RTPS'

    public static let v1InitialDDL: String = """
    PRAGMA foreign_keys = ON;

    -- 1. User plant projects
    CREATE TABLE projects (
        project_id          TEXT PRIMARY KEY NOT NULL,
        name                TEXT NOT NULL CHECK (length(trim(name)) > 0),
        site_name           TEXT,
        customer_name       TEXT,
        notes               TEXT,
        normative_profile   TEXT NOT NULL DEFAULT 'RU' CHECK (normative_profile IN ('RU')),
        created_at          TEXT NOT NULL,
        updated_at          TEXT NOT NULL,
        is_archived         INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
        revision            INTEGER NOT NULL DEFAULT 1 CHECK (revision >= 1)
    );

    -- 2. Module slots inside a project
    CREATE TABLE project_slots (
        slot_id             TEXT PRIMARY KEY NOT NULL,
        project_id          TEXT NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
        module_id           TEXT NOT NULL CHECK (module_id IN (
                                'M01','M02','M03','M04','M05','M06','M07','M08','M09','M10',
                                'M11','M12','M13','M14','M15'
                            )),
        instance_label      TEXT NOT NULL DEFAULT 'default'
                            CHECK (length(trim(instance_label)) > 0),
        created_at          TEXT NOT NULL,
        UNIQUE (project_id, module_id, instance_label),
        UNIQUE (project_id, slot_id)
    );

    -- 3. Immutable append-only calculation runs
    CREATE TABLE calculation_runs (
        run_id                  TEXT PRIMARY KEY NOT NULL,
        slot_id                 TEXT REFERENCES project_slots(slot_id) ON DELETE CASCADE,
        module_id               TEXT NOT NULL CHECK (module_id IN (
                                    'M01','M02','M03','M04','M05','M06','M07','M08','M09','M10',
                                    'M11','M12','M13','M14','M15'
                                )),
        mode                    TEXT NOT NULL CHECK (mode IN ('fast', 'detailed')),
        status                  TEXT NOT NULL CHECK (status IN ('valid', 'warning', 'blocked')),
        input_payload_version   INTEGER NOT NULL CHECK (input_payload_version >= 1),
        output_payload_version  INTEGER NOT NULL CHECK (output_payload_version >= 1),
        input_json              BLOB NOT NULL,
        input_sha256            TEXT NOT NULL CHECK (length(input_sha256) = 64),
        result_json             BLOB NOT NULL,
        result_digest           TEXT NOT NULL CHECK (length(result_digest) = 64),
        result_digest_policy    TEXT NOT NULL DEFAULT 'v1',
        core_version            TEXT NOT NULL,
        app_version             TEXT NOT NULL,
        app_build               TEXT NOT NULL,
        thermo_backend          TEXT NOT NULL,
        catalog_version         TEXT,
        catalog_sha256          TEXT CHECK (catalog_sha256 IS NULL OR length(catalog_sha256) = 64),
        computed_at             TEXT NOT NULL,
        superseded_by_run_id    TEXT REFERENCES calculation_runs(run_id) ON DELETE SET NULL,
        is_current              INTEGER NOT NULL DEFAULT 1 CHECK (is_current IN (0, 1)),
        CHECK ((catalog_version IS NULL) = (catalog_sha256 IS NULL))
    );
    CREATE UNIQUE INDEX ux_runs_one_current_per_slot
        ON calculation_runs(slot_id) WHERE is_current = 1 AND slot_id IS NOT NULL;
    CREATE INDEX ix_runs_module ON calculation_runs(module_id, computed_at);

    -- 4. Project slot graph edges (composite FKs prevent cross-project links)
    CREATE TABLE slot_links (
        project_id          TEXT NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
        upstream_slot_id    TEXT NOT NULL,
        upstream_port       TEXT NOT NULL,
        downstream_slot_id  TEXT NOT NULL,
        downstream_port     TEXT NOT NULL,
        created_at          TEXT NOT NULL,
        PRIMARY KEY (downstream_slot_id, downstream_port),
        CHECK (upstream_slot_id <> downstream_slot_id),
        FOREIGN KEY (project_id, upstream_slot_id)
            REFERENCES project_slots(project_id, slot_id) ON DELETE CASCADE,
        FOREIGN KEY (project_id, downstream_slot_id)
            REFERENCES project_slots(project_id, slot_id) ON DELETE CASCADE
    );

    -- 5. Lineage of exact typed upstream port values consumed by a run
    CREATE TABLE run_lineage (
        run_id                  TEXT NOT NULL REFERENCES calculation_runs(run_id) ON DELETE CASCADE,
        downstream_port         TEXT NOT NULL,
        upstream_run_id         TEXT NOT NULL REFERENCES calculation_runs(run_id) ON DELETE CASCADE,
        upstream_port           TEXT NOT NULL,
        upstream_result_digest  TEXT NOT NULL CHECK (length(upstream_result_digest) = 64),
        port_value_json         BLOB NOT NULL,
        PRIMARY KEY (run_id, downstream_port)
    );

    -- 6. Catalog manifests pinned at calculation time
    CREATE TABLE catalog_snapshots (
        catalog_sha256      TEXT PRIMARY KEY NOT NULL CHECK (length(catalog_sha256) = 64),
        catalog_version     TEXT NOT NULL,
        schema_version      INTEGER NOT NULL,
        channel             TEXT NOT NULL CHECK (channel IN ('bundled', 'release', 'beta', 'dev')),
        manifest_json       BLOB NOT NULL,
        first_used_at       TEXT NOT NULL
    );

    -- 7. Exported engineering report audit log
    CREATE TABLE report_exports (
        export_id           TEXT PRIMARY KEY NOT NULL,
        project_id          TEXT REFERENCES projects(project_id) ON DELETE SET NULL,
        report_kind         TEXT NOT NULL CHECK (report_kind IN ('draft', 'final')),
        format              TEXT NOT NULL CHECK (format IN ('json', 'csv', 'html', 'pdf', 'txt')),
        language            TEXT NOT NULL CHECK (language IN ('ru', 'en')),
        document_sha256     TEXT NOT NULL CHECK (length(document_sha256) = 64),
        run_ids_json        BLOB NOT NULL,
        created_at          TEXT NOT NULL
    );

    -- 8. User-supplied equipment data outside read-only verified catalog
    CREATE TABLE user_equipment_records (
        record_id           TEXT PRIMARY KEY NOT NULL,
        equipment_kind      TEXT NOT NULL CHECK (equipment_kind IN ('compressor_polynomial', 'heat_exchanger', 'valve')),
        payload_json        BLOB NOT NULL,
        user_source_note    TEXT NOT NULL CHECK (length(trim(user_source_note)) > 0),
        created_at          TEXT NOT NULL
    );
    """
}
