import CoreUnits
import Foundation

// MARK: - Normative Provenance & Shared Types (Zero Bare Double on Public APIs)

public struct NormativeDatasetHeader: Sendable, Hashable, Codable {
    public let schemaVersion: String
    public let datasetId: String
    public let sourceId: String
    public let verificationStatus: String
    public let generatedAt: String

    public init(
        schemaVersion: String,
        datasetId: String,
        sourceId: String,
        verificationStatus: String,
        generatedAt: String
    ) {
        self.schemaVersion = schemaVersion
        self.datasetId = datasetId
        self.sourceId = sourceId
        self.verificationStatus = verificationStatus
        self.generatedAt = generatedAt
    }
}

// MARK: - 1. PUE-7 Copper Cables & GOST 22483

public struct PUE7CopperCableEntry: Sendable, Hashable, Codable {
    public let crossSection: Area
    public let cores: Int
    public let insulation: String
    public let installation: String
    public let maxContinuousCurrent: ElectricCurrent
    public let sourceCitation: String

    public init(
        crossSection: Area,
        cores: Int,
        insulation: String,
        installation: String,
        maxContinuousCurrent: ElectricCurrent,
        sourceCitation: String
    ) {
        self.crossSection = crossSection
        self.cores = cores
        self.insulation = insulation
        self.installation = installation
        self.maxContinuousCurrent = maxContinuousCurrent
        self.sourceCitation = sourceCitation
    }
}

public struct PUE7CopperCableDataset: Sendable, Hashable, Codable {
    public let header: NormativeDatasetHeader
    public let conductorMaterial: String
    public let copperResistivity20C: ElectricalResistivity
    public let resistivityReferenceTemp: Temperature
    public let resistivityStandard: String
    public let cables: [PUE7CopperCableEntry]

    public init(
        header: NormativeDatasetHeader,
        conductorMaterial: String,
        copperResistivity20C: ElectricalResistivity,
        resistivityReferenceTemp: Temperature,
        resistivityStandard: String,
        cables: [PUE7CopperCableEntry]
    ) {
        self.header = header
        self.conductorMaterial = conductorMaterial
        self.copperResistivity20C = copperResistivity20C
        self.resistivityReferenceTemp = resistivityReferenceTemp
        self.resistivityStandard = resistivityStandard
        self.cables = cables
    }
}

// MARK: - 2. RF SP 131.13330.2020 Climate Stations

public struct RFClimateStationRecord: Sendable, Hashable, Codable {
    public let cityRU: String
    public let cityEN: String
    public let tExt098: Temperature
    public let tHottestMonthMeanMax: Temperature
    public let sourceCitation: String

    public init(
        cityRU: String,
        cityEN: String,
        tExt098: Temperature,
        tHottestMonthMeanMax: Temperature,
        sourceCitation: String
    ) {
        self.cityRU = cityRU
        self.cityEN = cityEN
        self.tExt098 = tExt098
        self.tHottestMonthMeanMax = tHottestMonthMeanMax
        self.sourceCitation = sourceCitation
    }
}

public struct RFClimateStationsDataset: Sendable, Hashable, Codable {
    public let header: NormativeDatasetHeader
    public let stations: [RFClimateStationRecord]

    public init(header: NormativeDatasetHeader, stations: [RFClimateStationRecord]) {
        self.header = header
        self.stations = stations
    }
}

// MARK: - 3. ASHRAE / VNIKhI Food Thermal Properties

public struct FoodThermalPropertyRecord: Sendable, Hashable, Codable {
    public let productId: String
    public let nameEN: String
    public let nameRU: String
    public let waterFraction: Percentage
    public let cryoscopicTemp: Temperature
    public let cpAboveFreezing: SpecificHeatCapacity
    public let cpBelowFreezing: SpecificHeatCapacity
    public let latentHeat: Enthalpy
    public let sourceCitation: String

    public init(
        productId: String,
        nameEN: String,
        nameRU: String,
        waterFraction: Percentage,
        cryoscopicTemp: Temperature,
        cpAboveFreezing: SpecificHeatCapacity,
        cpBelowFreezing: SpecificHeatCapacity,
        latentHeat: Enthalpy,
        sourceCitation: String
    ) {
        self.productId = productId
        self.nameEN = nameEN
        self.nameRU = nameRU
        self.waterFraction = waterFraction
        self.cryoscopicTemp = cryoscopicTemp
        self.cpAboveFreezing = cpAboveFreezing
        self.cpBelowFreezing = cpBelowFreezing
        self.latentHeat = latentHeat
        self.sourceCitation = sourceCitation
    }
}

public struct FoodThermalPropertiesDataset: Sendable, Hashable, Codable {
    public let header: NormativeDatasetHeader
    public let products: [FoodThermalPropertyRecord]

    public init(header: NormativeDatasetHeader, products: [FoodThermalPropertyRecord]) {
        self.header = header
        self.products = products
    }
}

// MARK: - 4. RMRS Marine Limits

public struct RMRSMarineLimitsDataset: Sendable, Hashable, Codable {
    public let header: NormativeDatasetHeader
    public let rollStatic: Angle
    public let rollDynamic: Angle
    public let trimStatic: Angle
    public let trimDynamic: Angle
    public let seawaterStandardTemp: Temperature
    public let seawaterTropicalTemp: Temperature
    public let minStandbyCompressors: Int
    public let minStandbySeawaterPumps: Int
    public let minStandbyBrinePumps: Int
    public let sourceCitation: String

    public init(
        header: NormativeDatasetHeader,
        rollStatic: Angle,
        rollDynamic: Angle,
        trimStatic: Angle,
        trimDynamic: Angle,
        seawaterStandardTemp: Temperature,
        seawaterTropicalTemp: Temperature,
        minStandbyCompressors: Int,
        minStandbySeawaterPumps: Int,
        minStandbyBrinePumps: Int,
        sourceCitation: String
    ) {
        self.header = header
        self.rollStatic = rollStatic
        self.rollDynamic = rollDynamic
        self.trimStatic = trimStatic
        self.trimDynamic = trimDynamic
        self.seawaterStandardTemp = seawaterStandardTemp
        self.seawaterTropicalTemp = seawaterTropicalTemp
        self.minStandbyCompressors = minStandbyCompressors
        self.minStandbySeawaterPumps = minStandbySeawaterPumps
        self.minStandbyBrinePumps = minStandbyBrinePumps
        self.sourceCitation = sourceCitation
    }
}

// MARK: - Private JSON DTOs

private struct PUE7ConductorDTO: Codable {
    let material: String
    let resistivity20COhmMm2PerM: Double
    let referenceTempC: Double
    let sourceStandard: String

    private enum CodingKeys: String, CodingKey {
        case material
        case resistivity20COhmMm2PerM = "resistivity_20C_ohm_mm2_per_m"
        case referenceTempC = "reference_temp_C"
        case sourceStandard = "source_standard"
    }
}

private struct PUE7CableDTO: Codable {
    let crossSectionMm2: Double
    let cores: Int
    let insulation: String
    let installation: String
    let maxContinuousCurrentA: Double
    let source: String

    private enum CodingKeys: String, CodingKey {
        case crossSectionMm2 = "cross_section_mm2"
        case cores
        case insulation
        case installation
        case maxContinuousCurrentA = "max_continuous_current_A"
        case source
    }
}

private struct PUE7DatasetDTO: Codable {
    let schemaVersion: String
    let datasetId: String
    let sourceId: String
    let verificationStatus: String
    let generatedAt: String
    let conductorMaterial: PUE7ConductorDTO
    let cables: [PUE7CableDTO]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case datasetId = "dataset_id"
        case sourceId = "source_id"
        case verificationStatus = "verification_status"
        case generatedAt = "generated_at"
        case conductorMaterial = "conductor_material"
        case cables
    }
}

private struct RFStationDTO: Codable {
    let cityRU: String
    let cityEN: String
    let tExt098C: Double
    let tHottestMonthMeanMaxC: Double
    let source: String

    private enum CodingKeys: String, CodingKey {
        case cityRU = "city_ru"
        case cityEN = "city_en"
        case tExt098C = "t_ext_0_98_C"
        case tHottestMonthMeanMaxC = "t_hottest_month_mean_max_C"
        case source
    }
}

private struct RFClimateDatasetDTO: Codable {
    let schemaVersion: String
    let datasetId: String
    let sourceId: String
    let verificationStatus: String
    let generatedAt: String
    let stations: [RFStationDTO]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case datasetId = "dataset_id"
        case sourceId = "source_id"
        case verificationStatus = "verification_status"
        case generatedAt = "generated_at"
        case stations
    }
}

private struct FoodProductDTO: Codable {
    let productId: String
    let nameEN: String
    let nameRU: String
    let waterFraction: Double
    let cryoscopicTempC: Double
    let cpAboveFreezingKJkgK: Double
    let cpBelowFreezingKJkgK: Double
    let latentHeatKJkg: Double
    let source: String

    private enum CodingKeys: String, CodingKey {
        case productId = "product_id"
        case nameEN = "name_en"
        case nameRU = "name_ru"
        case waterFraction = "water_fraction"
        case cryoscopicTempC = "cryoscopic_temp_C"
        case cpAboveFreezingKJkgK = "cp_above_freezing_kJ_kgK"
        case cpBelowFreezingKJkgK = "cp_below_freezing_kJ_kgK"
        case latentHeatKJkg = "latent_heat_kJ_kg"
        case source
    }
}

private struct FoodDatasetDTO: Codable {
    let schemaVersion: String
    let datasetId: String
    let sourceId: String
    let verificationStatus: String
    let generatedAt: String
    let products: [FoodProductDTO]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case datasetId = "dataset_id"
        case sourceId = "source_id"
        case verificationStatus = "verification_status"
        case generatedAt = "generated_at"
        case products
    }
}

private struct RMRSInclinationDTO: Codable {
    let rollStaticDeg: Double
    let rollDynamicDeg: Double
    let trimStaticDeg: Double
    let trimDynamicDeg: Double
    let source: String

    private enum CodingKeys: String, CodingKey {
        case rollStaticDeg = "roll_static_deg"
        case rollDynamicDeg = "roll_dynamic_deg"
        case trimStaticDeg = "trim_static_deg"
        case trimDynamicDeg = "trim_dynamic_deg"
        case source
    }
}

private struct RMRSSeawaterDTO: Codable {
    let standardUnrestrictedServiceC: Double
    let tropicalServiceC: Double

    private enum CodingKeys: String, CodingKey {
        case standardUnrestrictedServiceC = "standard_unrestricted_service_C"
        case tropicalServiceC = "tropical_service_C"
    }
}

private struct RMRSRedundancyDTO: Codable {
    let minStandbyCompressors: Int
    let minStandbySeawaterPumps: Int
    let minStandbyBrinePumps: Int

    private enum CodingKeys: String, CodingKey {
        case minStandbyCompressors = "min_standby_compressors"
        case minStandbySeawaterPumps = "min_standby_seawater_pumps"
        case minStandbyBrinePumps = "min_standby_brine_pumps"
    }
}

private struct RMRSDatasetDTO: Codable {
    let schemaVersion: String
    let datasetId: String
    let sourceId: String
    let verificationStatus: String
    let generatedAt: String
    let inclinationLimitsDeg: RMRSInclinationDTO
    let seawaterDesignTemperaturesC: RMRSSeawaterDTO
    let redundancyRules: RMRSRedundancyDTO

    private enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case datasetId = "dataset_id"
        case sourceId = "source_id"
        case verificationStatus = "verification_status"
        case generatedAt = "generated_at"
        case inclinationLimitsDeg = "inclination_limits_deg"
        case seawaterDesignTemperaturesC = "seawater_design_temperatures_C"
        case redundancyRules = "redundancy_rules"
    }
}

// MARK: - NormativeReferenceLoaders

public enum NormativeReferenceLoaders {

    public static func loadPUE7CopperCables(from fileURL: URL) throws -> PUE7CopperCableDataset {
        let data = try Data(contentsOf: fileURL)
        let dto = try JSONDecoder().decode(PUE7DatasetDTO.self, from: data)
        guard !dto.cables.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("rf_pue7_copper_cables_v1.json contains no cable entries.")
        }
        let header = NormativeDatasetHeader(
            schemaVersion: dto.schemaVersion,
            datasetId: dto.datasetId,
            sourceId: dto.sourceId,
            verificationStatus: dto.verificationStatus,
            generatedAt: dto.generatedAt
        )
        let cables = try dto.cables.map { c in
            PUE7CopperCableEntry(
                crossSection: try Area(value: c.crossSectionMm2, unit: .squareMillimeter),
                cores: c.cores,
                insulation: c.insulation,
                installation: c.installation,
                maxContinuousCurrent: try ElectricCurrent(value: c.maxContinuousCurrentA, unit: .ampere),
                sourceCitation: c.source
            )
        }
        return PUE7CopperCableDataset(
            header: header,
            conductorMaterial: dto.conductorMaterial.material,
            copperResistivity20C: try ElectricalResistivity.ohmSquareMillimeterPerMeter(dto.conductorMaterial.resistivity20COhmMm2PerM),
            resistivityReferenceTemp: try Temperature.celsius(dto.conductorMaterial.referenceTempC),
            resistivityStandard: dto.conductorMaterial.sourceStandard,
            cables: cables
        )
    }

    public static func loadRFClimateStations(from fileURL: URL) throws -> RFClimateStationsDataset {
        let data = try Data(contentsOf: fileURL)
        let dto = try JSONDecoder().decode(RFClimateDatasetDTO.self, from: data)
        guard !dto.stations.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("rf_sp131_climate_stations_v1.json contains no stations.")
        }
        let header = NormativeDatasetHeader(
            schemaVersion: dto.schemaVersion,
            datasetId: dto.datasetId,
            sourceId: dto.sourceId,
            verificationStatus: dto.verificationStatus,
            generatedAt: dto.generatedAt
        )
        let stations = try dto.stations.map { s in
            RFClimateStationRecord(
                cityRU: s.cityRU,
                cityEN: s.cityEN,
                tExt098: try Temperature.celsius(s.tExt098C),
                tHottestMonthMeanMax: try Temperature.celsius(s.tHottestMonthMeanMaxC),
                sourceCitation: s.source
            )
        }
        return RFClimateStationsDataset(header: header, stations: stations)
    }

    public static func loadFoodThermalProperties(from fileURL: URL) throws -> FoodThermalPropertiesDataset {
        let data = try Data(contentsOf: fileURL)
        let dto = try JSONDecoder().decode(FoodDatasetDTO.self, from: data)
        guard !dto.products.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("food_thermal_properties_v1.json contains no products.")
        }
        let header = NormativeDatasetHeader(
            schemaVersion: dto.schemaVersion,
            datasetId: dto.datasetId,
            sourceId: dto.sourceId,
            verificationStatus: dto.verificationStatus,
            generatedAt: dto.generatedAt
        )
        let products = try dto.products.map { p in
            FoodThermalPropertyRecord(
                productId: p.productId,
                nameEN: p.nameEN,
                nameRU: p.nameRU,
                waterFraction: try Percentage(percent: p.waterFraction * 100.0),
                cryoscopicTemp: try Temperature.celsius(p.cryoscopicTempC),
                cpAboveFreezing: try SpecificHeatCapacity(value: p.cpAboveFreezingKJkgK, unit: .kilojoulePerKgK),
                cpBelowFreezing: try SpecificHeatCapacity(value: p.cpBelowFreezingKJkgK, unit: .kilojoulePerKgK),
                latentHeat: try Enthalpy.kJPerKg(p.latentHeatKJkg),
                sourceCitation: p.source
            )
        }
        return FoodThermalPropertiesDataset(header: header, products: products)
    }

    public static func loadRMRSMarineLimits(from fileURL: URL) throws -> RMRSMarineLimitsDataset {
        let data = try Data(contentsOf: fileURL)
        let dto = try JSONDecoder().decode(RMRSDatasetDTO.self, from: data)
        let header = NormativeDatasetHeader(
            schemaVersion: dto.schemaVersion,
            datasetId: dto.datasetId,
            sourceId: dto.sourceId,
            verificationStatus: dto.verificationStatus,
            generatedAt: dto.generatedAt
        )
        return RMRSMarineLimitsDataset(
            header: header,
            rollStatic: try Angle.degrees(dto.inclinationLimitsDeg.rollStaticDeg),
            rollDynamic: try Angle.degrees(dto.inclinationLimitsDeg.rollDynamicDeg),
            trimStatic: try Angle.degrees(dto.inclinationLimitsDeg.trimStaticDeg),
            trimDynamic: try Angle.degrees(dto.inclinationLimitsDeg.trimDynamicDeg),
            seawaterStandardTemp: try Temperature.celsius(dto.seawaterDesignTemperaturesC.standardUnrestrictedServiceC),
            seawaterTropicalTemp: try Temperature.celsius(dto.seawaterDesignTemperaturesC.tropicalServiceC),
            minStandbyCompressors: dto.redundancyRules.minStandbyCompressors,
            minStandbySeawaterPumps: dto.redundancyRules.minStandbySeawaterPumps,
            minStandbyBrinePumps: dto.redundancyRules.minStandbyBrinePumps,
            sourceCitation: dto.inclinationLimitsDeg.source
        )
    }
}
