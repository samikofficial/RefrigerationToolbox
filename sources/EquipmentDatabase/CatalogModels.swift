import CoreUnits
import Foundation

// MARK: - Domain Enums (matching SQLite CHECK constraints)

public enum VerificationStatus: String, Sendable, Hashable, Codable, CaseIterable {
    case verified
    case pendingVerification = "pending_verification"
    case deprecated
}

public enum Manufacturer: String, Sendable, Hashable, Codable, CaseIterable {
    case bitzer = "BITZER"
    case dorin = "Dorin"
    case copeland = "Copeland"
    case frascold = "Frascold"
}

public enum CompressorType: String, Sendable, Hashable, Codable, CaseIterable {
    case reciprocatingSemihermetic = "reciprocating_semihermetic"
    case reciprocatingOpen = "reciprocating_open"
    case twoStageReciprocating = "two_stage_reciprocating"
    case screwSemihermetic = "screw_semihermetic"
    case screwOpen = "screw_open"
    case scroll
}

public enum MotorVersion: String, Sendable, Hashable, Codable, CaseIterable {
    case m1 = "M1"
    case m2 = "M2"
    case m3 = "M3"
    case standard
}

/// Closed set of 9 supported refrigerants (AGENTS.md §2.2, §2.4).
public enum CatalogRefrigerant: String, Sendable, Hashable, Codable, CaseIterable {
    case r404A = "R404A"
    case r134a = "R134a"
    case r507 = "R507"
    case r448A = "R448A"
    case r449A = "R449A"
    case r32 = "R32"
    case r410A = "R410A"
    case r290 = "R290"
    case r717 = "R717"
}

public enum OperatingMode: String, Sendable, Hashable, Codable, CaseIterable {
    case standard
    case economizer
    case subcooler
    case partLoad = "part_load"
    case vfdCurve = "vfd_curve"
}

public enum RatingStandard: String, Sendable, Hashable, Codable, CaseIterable {
    case en12900 = "EN12900"
    case ahri540 = "AHRI540"
    case manufacturer = "Manufacturer"
}

public enum ReferenceTemperatureType: String, Sendable, Hashable, Codable, CaseIterable {
    case dewPoint = "dew_point"
    case bubblePoint = "bubble_point"
    case midpoint
}

public enum PolynomialTempUnit: String, Sendable, Hashable, Codable, CaseIterable {
    case celsius = "C"
    case fahrenheit = "F"

    public var temperatureUnit: Temperature.Unit {
        switch self {
        case .celsius: return .celsius
        case .fahrenheit: return .fahrenheit
        }
    }
}

public enum PolynomialOutputUnit: String, Sendable, Hashable, Codable, CaseIterable {
    case watt = "W"
    case kilowatt = "kW"
    case btuPerHour = "BTU_h"
    case ampere = "A"
    case kgPerHour = "kg_h"
    case lbPerHour = "lb_h"
}

public enum PolynomialMetricType: String, Sendable, Hashable, Codable, CaseIterable {
    case coolingCapacity = "cooling_capacity"
    case powerInput = "power_input"
    case current
    case massFlow = "mass_flow"
}

public enum EnvelopeZoneKind: String, Sendable, Hashable, Codable, CaseIterable {
    case unrestricted
    case additionalCoolingRequired = "additional_cooling_required"
    case minimumSuperheatRequired = "minimum_superheat_required"
    case additionalCoolingAndMinSuperheat = "additional_cooling_and_min_superheat"
    case dischargeTempProtection = "discharge_temp_protection"
    case limitedCapacityControl = "limited_capacity_control"
}

// MARK: - Provenance & Compressor Records

public struct DataSourceRecord: Sendable, Hashable, Codable {
    public let sourceId: String
    public let title: String
    public let publisher: String
    public let documentCode: String
    public let version: String
    public let publishedDate: String?
    public let retrievedDate: String
    public let sha256: String
    public let verificationStatus: VerificationStatus
    public let notes: String?

    public init(
        sourceId: String,
        title: String,
        publisher: String,
        documentCode: String,
        version: String,
        publishedDate: String?,
        retrievedDate: String,
        sha256: String,
        verificationStatus: VerificationStatus,
        notes: String? = nil
    ) throws {
        guard !sourceId.isEmpty, !title.isEmpty, !publisher.isEmpty, !documentCode.isEmpty, !version.isEmpty, !retrievedDate.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("DataSourceRecord required text field is empty.")
        }
        guard sha256.count == 64, sha256.allSatisfy({ $0.isHexDigit }) else {
            throw EquipmentDatabaseError.invalidRecord("DataSourceRecord sha256 must be 64 hex characters.")
        }
        self.sourceId = sourceId
        self.title = title
        self.publisher = publisher
        self.documentCode = documentCode
        self.version = version
        self.publishedDate = publishedDate
        self.retrievedDate = retrievedDate
        self.sha256 = sha256.lowercased()
        self.verificationStatus = verificationStatus
        self.notes = notes
    }
}

public struct CapacityControlSpec: Sendable, Hashable, Codable {
    public let fiMinFrequency: Frequency?
    public let fiMaxFrequency: Frequency?
    public let steppedStagesPercent: [Percentage]?
    public let steplessRangeMin: Percentage?
    public let steplessRangeMax: Percentage?

    public init(
        fiMinFrequency: Frequency? = nil,
        fiMaxFrequency: Frequency? = nil,
        steppedStagesPercent: [Percentage]? = nil,
        steplessRangeMin: Percentage? = nil,
        steplessRangeMax: Percentage? = nil
    ) throws {
        if let fMin = fiMinFrequency, let fMax = fiMaxFrequency, fMin > fMax {
            throw EquipmentDatabaseError.invalidRecord("fiMinFrequency must be <= fiMaxFrequency.")
        }
        if let sMin = steplessRangeMin, let sMax = steplessRangeMax, sMin > sMax {
            throw EquipmentDatabaseError.invalidRecord("steplessRangeMin must be <= steplessRangeMax.")
        }
        self.fiMinFrequency = fiMinFrequency
        self.fiMaxFrequency = fiMaxFrequency
        self.steppedStagesPercent = steppedStagesPercent
        self.steplessRangeMin = steplessRangeMin
        self.steplessRangeMax = steplessRangeMax
    }
}

public struct CompressorRecord: Sendable, Hashable, Codable {
    public let compressorId: String
    public let manufacturer: Manufacturer
    public let series: String
    public let model: String
    public let compressorType: CompressorType
    public let motorVersion: MotorVersion
    public let displacement50Hz: VolumeFlow?
    public let displacement60Hz: VolumeFlow?
    public let cylinderCount: Int?
    public let bore: Length?
    public let stroke: Length?
    public let maxLP: GaugePressure?
    public let maxHP: GaugePressure?
    public let oilType: String?
    public let oilCharge: Volume?
    public let weight: Mass?
    public let nominalVoltage: Voltage?
    public let maxOperatingCurrent: ElectricCurrent?
    public let suctionConnection: Length?
    public let dischargeConnection: Length?
    public let capacityControl: CapacityControlSpec?
    public let sourceId: String

    public init(
        compressorId: String,
        manufacturer: Manufacturer,
        series: String,
        model: String,
        compressorType: CompressorType,
        motorVersion: MotorVersion,
        displacement50Hz: VolumeFlow? = nil,
        displacement60Hz: VolumeFlow? = nil,
        cylinderCount: Int? = nil,
        bore: Length? = nil,
        stroke: Length? = nil,
        maxLP: GaugePressure? = nil,
        maxHP: GaugePressure? = nil,
        oilType: String? = nil,
        oilCharge: Volume? = nil,
        weight: Mass? = nil,
        nominalVoltage: Voltage? = nil,
        maxOperatingCurrent: ElectricCurrent? = nil,
        suctionConnection: Length? = nil,
        dischargeConnection: Length? = nil,
        capacityControl: CapacityControlSpec? = nil,
        sourceId: String
    ) throws {
        guard !compressorId.isEmpty, !series.isEmpty, !model.isEmpty, !sourceId.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("CompressorRecord required identifier is empty.")
        }
        if let cyl = cylinderCount, cyl <= 0 {
            throw EquipmentDatabaseError.invalidRecord("cylinderCount must be > 0.")
        }
        self.compressorId = compressorId
        self.manufacturer = manufacturer
        self.series = series
        self.model = model
        self.compressorType = compressorType
        self.motorVersion = motorVersion
        self.displacement50Hz = displacement50Hz
        self.displacement60Hz = displacement60Hz
        self.cylinderCount = cylinderCount
        self.bore = bore
        self.stroke = stroke
        self.maxLP = maxLP
        self.maxHP = maxHP
        self.oilType = oilType
        self.oilCharge = oilCharge
        self.weight = weight
        self.nominalVoltage = nominalVoltage
        self.maxOperatingCurrent = maxOperatingCurrent
        self.suctionConnection = suctionConnection
        self.dischargeConnection = dischargeConnection
        self.capacityControl = capacityControl
        self.sourceId = sourceId
    }
}

// MARK: - Polynomial Record

public enum RatingSuctionCondition: Sendable, Hashable, Codable {
    case suctionGasTemperature(Temperature)
    case superheat(TemperatureDelta)
}

public struct PolynomialCoefficients: Sendable, Hashable, Codable {
    public let c1: Double
    public let c2: Double
    public let c3: Double
    public let c4: Double
    public let c5: Double
    public let c6: Double
    public let c7: Double
    public let c8: Double
    public let c9: Double
    public let c10: Double

    public init(
        c1: Double, c2: Double, c3: Double, c4: Double, c5: Double,
        c6: Double, c7: Double, c8: Double, c9: Double, c10: Double
    ) throws {
        let all = [c1, c2, c3, c4, c5, c6, c7, c8, c9, c10]
        guard all.allSatisfy(\.isFinite) else {
            throw EquipmentDatabaseError.invalidRecord("All 10 polynomial coefficients must be finite.")
        }
        self.c1 = c1; self.c2 = c2; self.c3 = c3; self.c4 = c4; self.c5 = c5
        self.c6 = c6; self.c7 = c7; self.c8 = c8; self.c9 = c9; self.c10 = c10
    }
}

public struct PolynomialRecord: Sendable, Hashable, Codable {
    public let polynomialId: String
    public let compressorId: String
    public let refrigerant: CatalogRefrigerant
    public let nominalFrequency: Frequency
    public let operatingMode: OperatingMode
    public let ratingStandard: RatingStandard
    public let ratingConditionCode: String
    public let refTempType: ReferenceTemperatureType
    public let polyTempUnit: PolynomialTempUnit
    public let polyOutputUnit: PolynomialOutputUnit
    public let suctionCondition: RatingSuctionCondition
    public let ratingSubcooling: TemperatureDelta
    public let metricType: PolynomialMetricType
    public let coefficients: PolynomialCoefficients
    public let tEvapMin: Temperature
    public let tEvapMax: Temperature
    public let tCondMin: Temperature
    public let tCondMax: Temperature
    public let sourceId: String

    public init(
        polynomialId: String,
        compressorId: String,
        refrigerant: CatalogRefrigerant,
        nominalFrequency: Frequency,
        operatingMode: OperatingMode = .standard,
        ratingStandard: RatingStandard,
        ratingConditionCode: String,
        refTempType: ReferenceTemperatureType,
        polyTempUnit: PolynomialTempUnit,
        polyOutputUnit: PolynomialOutputUnit,
        suctionCondition: RatingSuctionCondition,
        ratingSubcooling: TemperatureDelta,
        metricType: PolynomialMetricType,
        coefficients: PolynomialCoefficients,
        tEvapMin: Temperature,
        tEvapMax: Temperature,
        tCondMin: Temperature,
        tCondMax: Temperature,
        sourceId: String
    ) throws {
        guard !polynomialId.isEmpty, !compressorId.isEmpty, !ratingConditionCode.isEmpty, !sourceId.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("PolynomialRecord required identifier is empty.")
        }
        guard tEvapMin < tEvapMax, tCondMin < tCondMax else {
            throw EquipmentDatabaseError.invalidRecord("Polynomial temperature bounds must satisfy min < max.")
        }
        guard Self.isCompatible(metric: metricType, unit: polyOutputUnit) else {
            throw EquipmentDatabaseError.incompatiblePolynomialUnit(metric: metricType, outputUnit: polyOutputUnit)
        }
        self.polynomialId = polynomialId
        self.compressorId = compressorId
        self.refrigerant = refrigerant
        self.nominalFrequency = nominalFrequency
        self.operatingMode = operatingMode
        self.ratingStandard = ratingStandard
        self.ratingConditionCode = ratingConditionCode
        self.refTempType = refTempType
        self.polyTempUnit = polyTempUnit
        self.polyOutputUnit = polyOutputUnit
        self.suctionCondition = suctionCondition
        self.ratingSubcooling = ratingSubcooling
        self.metricType = metricType
        self.coefficients = coefficients
        self.tEvapMin = tEvapMin
        self.tEvapMax = tEvapMax
        self.tCondMin = tCondMin
        self.tCondMax = tCondMax
        self.sourceId = sourceId
    }

    public static func isCompatible(metric: PolynomialMetricType, unit: PolynomialOutputUnit) -> Bool {
        switch (metric, unit) {
        case (.coolingCapacity, .watt), (.coolingCapacity, .kilowatt), (.coolingCapacity, .btuPerHour):
            return true
        case (.powerInput, .watt), (.powerInput, .kilowatt):
            return true
        case (.current, .ampere):
            return true
        case (.massFlow, .kgPerHour), (.massFlow, .lbPerHour):
            return true
        default:
            return false
        }
    }
}

// MARK: - Operating Envelope Records

public struct EnvelopeVertex: Sendable, Hashable, Codable {
    public let vertexOrder: Int
    public let tEvap: Temperature
    public let tCond: Temperature

    public init(vertexOrder: Int, tEvap: Temperature, tCond: Temperature) {
        self.vertexOrder = vertexOrder
        self.tEvap = tEvap
        self.tCond = tCond
    }
}

public struct EnvelopeZoneRecord: Sendable, Hashable, Codable {
    public let zoneId: String
    public let envelopeId: String
    public let zoneKind: EnvelopeZoneKind
    public let requiredCoolingMethod: String?
    public let minRequiredSuperheat: TemperatureDelta?
    public let minSuperheatStrictGt: Bool
    public let note: String?
    public let vertices: [EnvelopeVertex]

    public init(
        zoneId: String,
        envelopeId: String,
        zoneKind: EnvelopeZoneKind,
        requiredCoolingMethod: String? = nil,
        minRequiredSuperheat: TemperatureDelta? = nil,
        minSuperheatStrictGt: Bool = false,
        note: String? = nil,
        vertices: [EnvelopeVertex]
    ) throws {
        guard !zoneId.isEmpty, !envelopeId.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("EnvelopeZoneRecord identifier is empty.")
        }
        guard vertices.count >= 3 else {
            throw EquipmentDatabaseError.invalidRecord("EnvelopeZoneRecord '\(zoneId)' requires at least 3 polygon vertices.")
        }
        if zoneKind == .additionalCoolingRequired || zoneKind == .additionalCoolingAndMinSuperheat {
            let trimmed = requiredCoolingMethod?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !trimmed.isEmpty else {
                throw EquipmentDatabaseError.invalidRecord("EnvelopeZoneRecord '\(zoneId)' with zoneKind '\(zoneKind.rawValue)' requires non-empty requiredCoolingMethod.")
            }
        }
        self.zoneId = zoneId
        self.envelopeId = envelopeId
        self.zoneKind = zoneKind
        self.requiredCoolingMethod = requiredCoolingMethod
        self.minRequiredSuperheat = minRequiredSuperheat
        self.minSuperheatStrictGt = minSuperheatStrictGt
        self.note = note
        self.vertices = vertices.sorted { $0.vertexOrder < $1.vertexOrder }
    }
}

public struct OperatingEnvelopeRecord: Sendable, Hashable, Codable {
    public let envelopeId: String
    public let compressorId: String
    public let refrigerant: CatalogRefrigerant
    public let nominalFrequency: Frequency
    public let operatingMode: OperatingMode
    public let refTempType: ReferenceTemperatureType
    public let minSuctionSuperheat: TemperatureDelta
    public let maxSuctionGasTemp: Temperature?
    public let maxDischargeTemp: Temperature?
    public let minPressureDiff: PressureDelta?
    public let maxPressureDiff: PressureDelta?
    public let minPressureRatio: DimensionlessRatio?
    public let maxPressureRatio: DimensionlessRatio?
    public let sourceId: String
    public let zones: [EnvelopeZoneRecord]

    public init(
        envelopeId: String,
        compressorId: String,
        refrigerant: CatalogRefrigerant,
        nominalFrequency: Frequency,
        operatingMode: OperatingMode = .standard,
        refTempType: ReferenceTemperatureType,
        minSuctionSuperheat: TemperatureDelta,
        maxSuctionGasTemp: Temperature? = nil,
        maxDischargeTemp: Temperature? = nil,
        minPressureDiff: PressureDelta? = nil,
        maxPressureDiff: PressureDelta? = nil,
        minPressureRatio: DimensionlessRatio? = nil,
        maxPressureRatio: DimensionlessRatio? = nil,
        sourceId: String,
        zones: [EnvelopeZoneRecord]
    ) throws {
        guard !envelopeId.isEmpty, !compressorId.isEmpty, !sourceId.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("OperatingEnvelopeRecord required identifier is empty.")
        }
        guard !zones.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("OperatingEnvelopeRecord '\(envelopeId)' must contain at least one zone.")
        }
        guard zones.allSatisfy({ $0.envelopeId == envelopeId }) else {
            throw EquipmentDatabaseError.invalidRecord("All zones in OperatingEnvelopeRecord '\(envelopeId)' must match its envelopeId.")
        }
        guard minSuctionSuperheat >= .zero else {
            throw EquipmentDatabaseError.invalidRecord("minSuctionSuperheat must be >= 0 ΔK.")
        }
        if let dpMin = minPressureDiff, dpMin < .zero {
            throw EquipmentDatabaseError.invalidRecord("minPressureDiff must be >= 0 bar.")
        }
        if let dpMax = maxPressureDiff, dpMax <= .zero {
            throw EquipmentDatabaseError.invalidRecord("maxPressureDiff must be > 0 bar.")
        }
        if let dpMin = minPressureDiff, let dpMax = maxPressureDiff, dpMin > dpMax {
            throw EquipmentDatabaseError.invalidRecord("minPressureDiff must be <= maxPressureDiff.")
        }
        if let prMin = minPressureRatio, prMin.rawRatio < 1.0 {
            throw EquipmentDatabaseError.invalidRecord("minPressureRatio must be >= 1.0.")
        }
        if let prMax = maxPressureRatio, prMax.rawRatio <= 1.0 {
            throw EquipmentDatabaseError.invalidRecord("maxPressureRatio must be > 1.0.")
        }
        if let prMin = minPressureRatio, let prMax = maxPressureRatio, prMin > prMax {
            throw EquipmentDatabaseError.invalidRecord("minPressureRatio must be <= maxPressureRatio.")
        }
        self.envelopeId = envelopeId
        self.compressorId = compressorId
        self.refrigerant = refrigerant
        self.nominalFrequency = nominalFrequency
        self.operatingMode = operatingMode
        self.refTempType = refTempType
        self.minSuctionSuperheat = minSuctionSuperheat
        self.maxSuctionGasTemp = maxSuctionGasTemp
        self.maxDischargeTemp = maxDischargeTemp
        self.minPressureDiff = minPressureDiff
        self.maxPressureDiff = maxPressureDiff
        self.minPressureRatio = minPressureRatio
        self.maxPressureRatio = maxPressureRatio
        self.sourceId = sourceId
        self.zones = zones
    }
}
