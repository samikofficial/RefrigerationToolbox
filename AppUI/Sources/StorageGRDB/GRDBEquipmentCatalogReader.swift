#if canImport(GRDB)
import CoreUnits
import EquipmentDatabase
import Foundation
import GRDB

/// Read-only `GRDB.swift` SQLite reader for `equipment_catalog_v1.sqlite`
/// (compressors, electrical ratings, R410A rating grid, CoolProp secondary fluids, and 4 RF/ASHRAE normative tables).
public actor GRDBEquipmentCatalogReader {
    private let dbQueue: DatabaseQueue

    public init(sqliteURL: URL) throws {
        var config = Configuration()
        config.readonly = true
        self.dbQueue = try DatabaseQueue(path: sqliteURL.path, configuration: config)
    }

    public func tableRowCounts() async throws -> [String: Int] {
        try await dbQueue.read { db in
            let tables = [
                "data_sources",
                "compressors",
                "compressor_electrical",
                "rating_grid_points",
                "secondary_fluid_properties",
                "rf_pue7_copper_cables",
                "rf_climate_stations",
                "food_thermal_properties",
                "rmrs_marine_limits"
            ]
            var counts: [String: Int] = [:]
            for table in tables {
                counts[table] = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \(table)") ?? 0
            }
            return counts
        }
    }

    public func fetchClimateStations() async throws -> [RFClimateStationRecord] {
        try await dbQueue.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM rf_climate_stations ORDER BY city_en ASC").map { row in
                RFClimateStationRecord(
                    cityRU: row["city_ru"],
                    cityEN: row["city_en"],
                    tExt098: try Temperature.celsius(row["t_ext_0_98_c"]),
                    tHottestMonthMeanMax: try Temperature.celsius(row["t_hottest_month_mean_max_c"]),
                    sourceCitation: row["source_id"]
                )
            }
        }
    }

    public func fetchFoodThermalProperties() async throws -> [FoodThermalPropertyRecord] {
        try await dbQueue.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM food_thermal_properties ORDER BY name_en ASC").map { row in
                FoodThermalPropertyRecord(
                    productId: row["product_id"],
                    nameEN: row["name_en"],
                    nameRU: row["name_ru"],
                    waterFraction: try Percentage(percent: (row["water_fraction"] as Double) * 100.0),
                    cryoscopicTemp: try Temperature.celsius(row["cryoscopic_temp_c"]),
                    cpAboveFreezing: try SpecificHeatCapacity(value: row["cp_above_freezing_kj_kgk"], unit: .kilojoulePerKgK),
                    cpBelowFreezing: try SpecificHeatCapacity(value: row["cp_below_freezing_kj_kgk"], unit: .kilojoulePerKgK),
                    latentHeat: try Enthalpy.kJPerKg(row["latent_heat_kj_kg"]),
                    sourceCitation: row["source_id"]
                )
            }
        }
    }

    public func fetchPUE7CopperCables() async throws -> [PUE7CopperCableEntry] {
        try await dbQueue.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM rf_pue7_copper_cables ORDER BY cross_section_mm2 ASC").map { row in
                PUE7CopperCableEntry(
                    crossSection: try Area(value: row["cross_section_mm2"], unit: .squareMillimeter),
                    cores: row["cores"],
                    insulation: row["insulation"],
                    installation: row["installation"],
                    maxContinuousCurrent: try ElectricCurrent(value: row["max_continuous_current_a"], unit: .ampere),
                    sourceCitation: row["source_id"]
                )
            }
        }
    }

    public func fetchRMRSMarineLimits() async throws -> RMRSMarineLimitsDataset? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT * FROM rmrs_marine_limits LIMIT 1") else {
                return nil
            }
            let header = NormativeDatasetHeader(
                schemaVersion: "1.0",
                datasetId: row["profile_id"],
                sourceId: row["source_id"],
                verificationStatus: row["verification_status"],
                generatedAt: ""
            )
            return RMRSMarineLimitsDataset(
                header: header,
                rollStatic: try Angle.degrees(row["roll_static_deg"]),
                rollDynamic: try Angle.degrees(row["roll_dynamic_deg"]),
                trimStatic: try Angle.degrees(row["trim_static_deg"]),
                trimDynamic: try Angle.degrees(row["trim_dynamic_deg"]),
                seawaterStandardTemp: try Temperature.celsius(row["seawater_standard_c"]),
                seawaterTropicalTemp: try Temperature.celsius(row["seawater_tropical_c"]),
                minStandbyCompressors: row["min_standby_compressors"],
                minStandbySeawaterPumps: row["min_standby_seawater_pumps"],
                minStandbyBrinePumps: row["min_standby_brine_pumps"],
                sourceCitation: row["source_id"]
            )
        }
    }

    public func verifyIntegrity() async throws -> Bool {
        try await dbQueue.read { db in
            let ic = try String.fetchOne(db, sql: "PRAGMA integrity_check")
            return ic == "ok"
        }
    }
}
#endif
