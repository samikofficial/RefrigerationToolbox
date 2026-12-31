import CoreUnits
import Foundation

// MARK: - Typed Rating Grid Point

public struct VerifiedRatingGridPoint: Sendable, Hashable, Codable {
    public let model: String
    public let refrigerant: CatalogRefrigerant
    public let frequency: Frequency
    public let suctionGasTemp: Temperature
    public let subcooling: TemperatureDelta
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let coolingCapacity: ThermalPower
    public let powerInput: ElectricalPower
    public let sourceId: String
    public let sourceSha256: String
    public let page: Int?
    public let table: String?

    public init(
        model: String,
        refrigerant: CatalogRefrigerant,
        frequency: Frequency,
        suctionGasTemp: Temperature,
        subcooling: TemperatureDelta,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        coolingCapacity: ThermalPower,
        powerInput: ElectricalPower,
        sourceId: String,
        sourceSha256: String,
        page: Int? = nil,
        table: String? = nil
    ) throws {
        guard !model.isEmpty, !sourceId.isEmpty,
              sourceSha256.count == 64, sourceSha256.allSatisfy(\.isHexDigit) else {
            throw EquipmentDatabaseError.invalidRecord("Invalid identifier or SHA-256 in VerifiedRatingGridPoint.")
        }
        self.model = model
        self.refrigerant = refrigerant
        self.frequency = frequency
        self.suctionGasTemp = suctionGasTemp
        self.subcooling = subcooling
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.coolingCapacity = coolingCapacity
        self.powerInput = powerInput
        self.sourceId = sourceId
        self.sourceSha256 = sourceSha256.lowercased()
        self.page = page
        self.table = table
    }
}

public struct VerifiedCatalogLoadSummary<Record: Sendable & Hashable>: Sendable, Hashable {
    public let records: [Record]
    public let outOfScopeExcludedCount: Int

    public init(records: [Record], outOfScopeExcludedCount: Int) {
        self.records = records
        self.outOfScopeExcludedCount = outOfScopeExcludedCount
    }
}

public struct VerifiedBitzerCatalogBundle: Sendable, Hashable {
    public let ecolineV1Compressors: [CompressorRecord]
    public let ecolineOutOfScopeExcluded: Int
    public let screwV1Compressors: [CompressorRecord]
    public let screwOutOfScopeExcluded: Int
    public let r410aRatingGrid: [VerifiedRatingGridPoint]

    public init(
        ecolineV1Compressors: [CompressorRecord],
        ecolineOutOfScopeExcluded: Int,
        screwV1Compressors: [CompressorRecord],
        screwOutOfScopeExcluded: Int,
        r410aRatingGrid: [VerifiedRatingGridPoint]
    ) {
        self.ecolineV1Compressors = ecolineV1Compressors
        self.ecolineOutOfScopeExcluded = ecolineOutOfScopeExcluded
        self.screwV1Compressors = screwV1Compressors
        self.screwOutOfScopeExcluded = screwOutOfScopeExcluded
        self.r410aRatingGrid = r410aRatingGrid
    }
}

// MARK: - Raw JSON Decodable DTOs (Internal)

private struct RawCatalogFile: Decodable {
    let schemaVersion: String
    let status: String
    let records: [RawCompressorDTO]
}

private struct RawCompressorDTO: Decodable {
    let series: String
    let v1_refrigerant_scope: Bool
    let model: String
    let motor_version: MotorVersionOrInt?
    let displacement_50hz_m3_h: Double?
    let displacement_60hz_m3_h: Double?
    let displacement_1450rpm_m3_h: Double?
    let displacement_1750rpm_m3_h: Double?
    let oil_charge_dm3: Double?
    let weight_kg: Double?
    let max_operating_current_a: Double?
    let max_operating_current_a_raw: String?
    let max_lp_bar_g: Double?
    let max_hp_bar_g: Double?
    let source_id: String
    let source_sha256: String
}

private enum MotorVersionOrInt: Decodable {
    case int(Int)
    case string(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let i = try? container.decode(Int.self) {
            self = .int(i)
        } else if let s = try? container.decode(String.self) {
            self = .string(s)
        } else {
            throw DecodingError.typeMismatch(
                MotorVersionOrInt.self,
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Expected Int or String for motor_version")
            )
        }
    }

    var resolved: MotorVersion {
        switch self {
        case .int(1), .string("1"), .string("M1"): return .m1
        case .int(2), .string("2"), .string("M2"): return .m2
        case .int(3), .string("3"), .string("M3"): return .m3
        default: return .standard
        }
    }
}

private struct RawR410AGridFile: Decodable {
    let schemaVersion: String
    let status: String
    let refrigerant: String
    let points: [RawR410APointDTO]
}

private struct RawR410APointDTO: Decodable {
    let model: String
    let refrigerant: String
    let frequency_hz: Int
    let suction_gas_temp_c: Double
    let subcooling_k: Double
    let to_c: Double
    let tc_c: Double
    let cooling_capacity_w: Double
    let power_input_kw: Double
    let source_id: String
    let source_sha256: String
    let page: Int?
    let table: String?
}

private struct RawVerifiedBrandCatalogFile: Decodable {
    let schema_version: String
    let manufacturer: String
    let verification_status: String
    let compressors: [RawBrandCompressorDTO]
}

private struct RawBrandCompressorDTO: Decodable {
    let compressor_id: String
    let manufacturer: String
    let series: String
    let model: String
    let compressor_type: String
    let motor_version: String?
    let displacement_m3_h_50hz: Double?
    let displacement_m3_h_60hz: Double?
    let max_lp_bar_g: Double?
    let max_hp_bar_g: Double?
    let oil_charge_dm3: Double?
    let weight_kg: Double?
    let nominal_voltage_v: Double?
    let max_operating_current_a: Double?
    let source_id: String
}

// MARK: - Loader

/// Deterministic cross-platform (Linux + iOS) loader for verified BITZER catalog JSON files.
/// Strictly filters out non-v1 refrigerants (`v1_refrigerant_scope == false`) and converts all fields to `CoreUnits`.
public struct VerifiedCatalogJSONLoader: Sendable {
    public init() {}

    public func loadCompressors(from jsonData: Data) throws -> VerifiedCatalogLoadSummary<CompressorRecord> {
        let decoded = try JSONDecoder().decode(RawCatalogFile.self, from: jsonData)
        var records: [CompressorRecord] = []
        var excluded = 0

        for raw in decoded.records {
            guard raw.v1_refrigerant_scope else {
                excluded += 1
                continue
            }
            guard raw.source_sha256.count == 64, raw.source_sha256.allSatisfy(\.isHexDigit) else {
                throw EquipmentDatabaseError.invalidRecord("Invalid source_sha256 '\(raw.source_sha256)' for model '\(raw.model)'.")
            }

            let motorVer = raw.motor_version?.resolved ?? .standard
            let compType = try mapCompressorType(series: raw.series)
            let sanitizedModel = raw.model.replacingOccurrences(of: "[^a-zA-Z0-9]+", with: "_", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet(charactersIn: "_"))
                .lowercased()
            let compId = "bitzer_\(raw.series.lowercased())_\(sanitizedModel)_\(motorVer.rawValue.lowercased())"

            let disp50 = try (raw.displacement_50hz_m3_h ?? raw.displacement_1450rpm_m3_h).flatMap { $0 > 0 ? try VolumeFlow.m3PerHour($0) : nil }
            let disp60 = try (raw.displacement_60hz_m3_h ?? raw.displacement_1750rpm_m3_h).flatMap { $0 > 0 ? try VolumeFlow.m3PerHour($0) : nil }
            let oilCharge = try raw.oil_charge_dm3.flatMap { $0 > 0 ? try Volume(value: $0, unit: .cubicDecimeter) : nil }
            let weight = try raw.weight_kg.flatMap { $0 > 0 ? try Mass.kg($0) : nil }
            let maxLP = try raw.max_lp_bar_g.map { try GaugePressure.bar($0, reference: .standardSeaLevel) }
            let maxHP = try raw.max_hp_bar_g.map { try GaugePressure.bar($0, reference: .standardSeaLevel) }

            let current400V = parse400VCurrent(rawValue: raw.max_operating_current_a, rawString: raw.max_operating_current_a_raw)
            let nominalVoltage: Voltage? = current400V != nil ? (try Voltage.volts(400.0)) : nil
            let maxCurrent: ElectricCurrent? = try current400V.flatMap { $0 > 0 ? try ElectricCurrent.amperes($0) : nil }

            let record = try CompressorRecord(
                compressorId: compId,
                manufacturer: .bitzer,
                series: raw.series,
                model: raw.model,
                compressorType: compType,
                motorVersion: motorVer,
                displacement50Hz: disp50,
                displacement60Hz: disp60,
                maxLP: maxLP,
                maxHP: maxHP,
                oilCharge: oilCharge,
                weight: weight,
                nominalVoltage: nominalVoltage,
                maxOperatingCurrent: maxCurrent,
                sourceId: raw.source_id
            )
            records.append(record)
        }

        return VerifiedCatalogLoadSummary(records: records, outOfScopeExcludedCount: excluded)
    }

    public func loadR410ARatingGrid(from jsonData: Data) throws -> [VerifiedRatingGridPoint] {
        let decoded = try JSONDecoder().decode(RawR410AGridFile.self, from: jsonData)
        var result: [VerifiedRatingGridPoint] = []
        result.reserveCapacity(decoded.points.count)

        for pt in decoded.points {
            guard let ref = CatalogRefrigerant(rawValue: pt.refrigerant) else {
                throw EquipmentDatabaseError.invalidRecord("Out-of-scope refrigerant '\(pt.refrigerant)' in R410A rating grid.")
            }
            let point = try VerifiedRatingGridPoint(
                model: pt.model,
                refrigerant: ref,
                frequency: try Frequency.hz(Double(pt.frequency_hz)),
                suctionGasTemp: try Temperature.celsius(pt.suction_gas_temp_c),
                subcooling: try TemperatureDelta.kelvinDelta(pt.subcooling_k),
                evaporatingTemp: try Temperature.celsius(pt.to_c),
                condensingTemp: try Temperature.celsius(pt.tc_c),
                coolingCapacity: try ThermalPower(value: pt.cooling_capacity_w, unit: .watt),
                powerInput: try ElectricalPower(value: pt.power_input_kw, unit: .kilowatt),
                sourceId: pt.source_id,
                sourceSha256: pt.source_sha256,
                page: pt.page,
                table: pt.table
            )
            result.append(point)
        }

        return result
    }

    public func loadVerifiedBrandCatalog(from jsonData: Data) throws -> [CompressorRecord] {
        let decoded = try JSONDecoder().decode(RawVerifiedBrandCatalogFile.self, from: jsonData)
        var records: [CompressorRecord] = []
        records.reserveCapacity(decoded.compressors.count)

        for raw in decoded.compressors {
            guard let manufacturer = Manufacturer(rawValue: raw.manufacturer) else {
                throw EquipmentDatabaseError.invalidRecord("Unsupported manufacturer '\(raw.manufacturer)' for model '\(raw.model)'.")
            }
            guard let compType = CompressorType(rawValue: raw.compressor_type) else {
                throw EquipmentDatabaseError.invalidRecord("Unsupported compressor_type '\(raw.compressor_type)' for model '\(raw.model)'.")
            }
            let motorVer: MotorVersion
            switch raw.motor_version?.uppercased() {
            case "M1": motorVer = .m1
            case "M2": motorVer = .m2
            case "M3": motorVer = .m3
            default: motorVer = .standard
            }

            let disp50 = try raw.displacement_m3_h_50hz.flatMap { $0 > 0 ? try VolumeFlow.m3PerHour($0) : nil }
            let disp60 = try raw.displacement_m3_h_60hz.flatMap { $0 > 0 ? try VolumeFlow.m3PerHour($0) : nil }
            let maxLP = try raw.max_lp_bar_g.map { try GaugePressure.bar($0, reference: .standardSeaLevel) }
            let maxHP = try raw.max_hp_bar_g.map { try GaugePressure.bar($0, reference: .standardSeaLevel) }
            let oilCharge = try raw.oil_charge_dm3.flatMap { $0 > 0 ? try Volume(value: $0, unit: .cubicDecimeter) : nil }
            let weight = try raw.weight_kg.flatMap { $0 > 0 ? try Mass.kg($0) : nil }
            let voltage = try raw.nominal_voltage_v.flatMap { $0 > 0 ? try Voltage.volts($0) : nil }
            let maxCurrent = try raw.max_operating_current_a.flatMap { $0 > 0 ? try ElectricCurrent.amperes($0) : nil }

            let record = try CompressorRecord(
                compressorId: raw.compressor_id,
                manufacturer: manufacturer,
                series: raw.series,
                model: raw.model,
                compressorType: compType,
                motorVersion: motorVer,
                displacement50Hz: disp50,
                displacement60Hz: disp60,
                maxLP: maxLP,
                maxHP: maxHP,
                oilCharge: oilCharge,
                weight: weight,
                nominalVoltage: voltage,
                maxOperatingCurrent: maxCurrent,
                sourceId: raw.source_id
            )
            records.append(record)
        }

        return records
    }

    public func loadBundle(fromVerifiedDirectory directory: URL) throws -> VerifiedBitzerCatalogBundle {
        let ecolineURL = directory.appendingPathComponent("bitzer_ecoline_full_catalog.json")
        let screwURL = directory.appendingPathComponent("bitzer_screw_full_catalog.json")
        let gridURL = directory.appendingPathComponent("bitzer_r410a_rating_grid.json")

        let ecolineSummary = try loadCompressors(from: try Data(contentsOf: ecolineURL))
        let screwSummary = try loadCompressors(from: try Data(contentsOf: screwURL))
        let gridPoints = try loadR410ARatingGrid(from: try Data(contentsOf: gridURL))

        return VerifiedBitzerCatalogBundle(
            ecolineV1Compressors: ecolineSummary.records,
            ecolineOutOfScopeExcluded: ecolineSummary.outOfScopeExcludedCount,
            screwV1Compressors: screwSummary.records,
            screwOutOfScopeExcluded: screwSummary.outOfScopeExcludedCount,
            r410aRatingGrid: gridPoints
        )
    }

    // MARK: - Helpers

    private func mapCompressorType(series: String) throws -> CompressorType {
        switch series {
        case "ECOLINE_HFC_HFO", "ECOLINE_H_HEAT_PUMP", "ECOLINE_PRO_HYDROCARBONS", "ECOLINE_R410A":
            return .reciprocatingSemihermetic
        case "TWO_STAGE_RECIPROCATING":
            return .twoStageReciprocating
        case "NH3_OPEN_WA":
            return .reciprocatingOpen
        case "HS", "HS_R448A_LT", "CSH", "CSW", "CSVH_CSVW":
            return .screwSemihermetic
        default:
            throw EquipmentDatabaseError.invalidRecord("Unsupported BITZER series '\(series)' for v1 catalog.")
        }
    }

    private func parse400VCurrent(rawValue: Double?, rawString: String?) -> Double? {
        if let rawValue {
            return rawValue
        }
        guard let rawString else { return nil }
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("/") {
            let parts = trimmed.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 2, let i400 = Double(parts[1]) {
                return i400
            }
        }
        return Double(trimmed)
    }
}
