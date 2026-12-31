import CoreUnits
import Foundation
import ThermoEngine

/// Standard EN 328 (air coolers / evaporators) and EN 327 (air-cooled condensers) rating conditions.
public enum M04StandardRatingCondition: String, Sendable, Hashable, Codable, CaseIterable {
    case en328SC1 = "EN 328 SC1"
    case en328SC2 = "EN 328 SC2"
    case en328SC3 = "EN 328 SC3"
    case en328SC4 = "EN 328 SC4"
    case en327Condenser = "EN 327"

    public var role: M04ExchangerRole {
        switch self {
        case .en328SC1, .en328SC2, .en328SC3, .en328SC4:
            return .evaporator
        case .en327Condenser:
            return .condenser
        }
    }

    /// Standard air inlet temperature per EN 328 / EN 327.
    public var standardAirInlet: Temperature {
        switch self {
        case .en328SC1: return try! Temperature.celsius(10.0)
        case .en328SC2: return try! Temperature.celsius(0.0)
        case .en328SC3: return try! Temperature.celsius(-18.0)
        case .en328SC4: return try! Temperature.celsius(-25.0)
        case .en327Condenser: return try! Temperature.celsius(25.0)
        }
    }

    /// Standard evaporating (EN 328) or condensing (EN 327) dew-point temperature.
    public var standardSatTemp: Temperature {
        switch self {
        case .en328SC1: return try! Temperature.celsius(0.0)
        case .en328SC2: return try! Temperature.celsius(-8.0)
        case .en328SC3: return try! Temperature.celsius(-25.0)
        case .en328SC4: return try! Temperature.celsius(-31.0)
        case .en327Condenser: return try! Temperature.celsius(40.0)
        }
    }

    /// Standard temperature difference `DT1` per EN 328 / EN 327.
    public var standardDT1: TemperatureDelta {
        switch self {
        case .en328SC1: return try! TemperatureDelta.kelvinDelta(10.0)
        case .en328SC2: return try! TemperatureDelta.kelvinDelta(8.0)
        case .en328SC3: return try! TemperatureDelta.kelvinDelta(7.0)
        case .en328SC4: return try! TemperatureDelta.kelvinDelta(6.0)
        case .en327Condenser: return try! TemperatureDelta.kelvinDelta(15.0)
        }
    }
}

public enum M04HeatExchangerManufacturer: String, Sendable, Hashable, Codable, CaseIterable {
    case guntner = "Güntner"
    case thermofin = "thermofin®"
}

/// Verified manufacturer series metadata backed by registered PDFs in `sources/manifest.json`.
/// Intentionally stores NO fabricated model kW capacities or dimensions.
public struct M04HeatExchangerSeriesSpec: Sendable, Hashable, Codable, Identifiable {
    public let id: String
    public let manufacturer: M04HeatExchangerManufacturer
    public let seriesCode: String
    public let role: M04ExchangerRole
    public let supportedRefrigerants: [Refrigerant]
    public let defrostOptions: [String]
    public let defrostOptionsRU: [String]
    public let summaryRU: String
    public let summaryEN: String
    public let sourceCitation: SourceCitation

    public init(
        id: String,
        manufacturer: M04HeatExchangerManufacturer,
        seriesCode: String,
        role: M04ExchangerRole,
        supportedRefrigerants: [Refrigerant],
        defrostOptions: [String],
        defrostOptionsRU: [String] = [],
        summaryRU: String,
        summaryEN: String,
        sourceCitation: SourceCitation
    ) {
        self.id = id
        self.manufacturer = manufacturer
        self.seriesCode = seriesCode
        self.role = role
        self.supportedRefrigerants = supportedRefrigerants
        self.defrostOptions = defrostOptions
        self.defrostOptionsRU = defrostOptionsRU
        self.summaryRU = summaryRU
        self.summaryEN = summaryEN
        self.sourceCitation = sourceCitation
    }

    public func defrostOptions(isRU: Bool) -> [String] {
        isRU && !defrostOptionsRU.isEmpty ? defrostOptionsRU : defrostOptions
    }
}

/// EN 328 / EN 327 nominal capacity conversion and matching manufacturer series assessment.
public struct M04StandardRatingAssessment: Sendable, Hashable, Codable {
    public let condition: M04StandardRatingCondition
    public let equivalentNominalCapacity: ThermalPower
    public let recommendedFinSpacingMm: String?
    public let matchingSeries: [M04HeatExchangerSeriesSpec]
    public let warnings: [String]
    public let catalogSelectionNote: String

    public init(
        condition: M04StandardRatingCondition,
        equivalentNominalCapacity: ThermalPower,
        recommendedFinSpacingMm: String?,
        matchingSeries: [M04HeatExchangerSeriesSpec],
        warnings: [String],
        catalogSelectionNote: String
    ) {
        self.condition = condition
        self.equivalentNominalCapacity = equivalentNominalCapacity
        self.recommendedFinSpacingMm = recommendedFinSpacingMm
        self.matchingSeries = matchingSeries
        self.warnings = warnings
        self.catalogSelectionNote = catalogSelectionNote
    }
}

/// Verified Güntner & thermofin® heat exchanger series catalog backed by `sources/manifest.json`.
public enum M04HeatExchangerCatalog {
    public static let en328En327Citation = SourceCitation(
        sourceId: "en-328-en-327-standard-conditions",
        documentCode: "EN 328 (SC1–SC4) / EN 327",
        sectionOrPage: "Standard rating points for air coolers and air-cooled condensers"
    )

    public static let guntnerGACCRXCitation = SourceCitation(
        sourceId: "guntner-gacc-rx-manual",
        documentCode: "Güntner GACC RX Operating Instructions (2015-12)",
        sectionOrPage: "Cubic compact commercial HFC air coolers",
        sha256: "0ecb016c0c2d7e0661c300d640e95d33b717385a152c200db4ba6c802ab471ba"
    )

    public static let guntnerGHN2Citation = SourceCitation(
        sourceId: "guntner-ghn2-manual",
        documentCode: "Güntner GHN.2 Operating Instructions (2015-12)",
        sectionOrPage: "Industrial ceiling/wall HFC air coolers",
        sha256: "aa8db72499976705b2a0e78049e643cb07ab303eba143e3f675a9194bbc9c6e0"
    )

    public static let guntnerGVDCitation = SourceCitation(
        sourceId: "guntner-gvd-manual",
        documentCode: "Güntner GVD Operating Instructions (2018-04)",
        sectionOrPage: "V-coil outdoor HFC air-cooled condensers",
        sha256: "9938e7539d9491e88ae2cec65675b9b0dd193c1a8f53acb839f5574666959547"
    )

    public static let thermofinOverviewCitation = SourceCitation(
        sourceId: "thermofin-industrial-overview",
        documentCode: "thermofin® Industrial Refrigeration Overview Catalog",
        sectionOrPage: "DIN EN ISO 9001 / AD 2000 HP0 — HFC/HFO, NH3, CO2 heat exchangers",
        sha256: "004217a9fdcf6948a6f1ca109520a9fcfa5c969664b5db2e7d92c7b5778b07ef"
    )

    private static let hfcBlendRefrigerants: [Refrigerant] = [.R134a, .R404A, .R507, .R448A, .R449A]
    private static let thermofinAllSupported: [Refrigerant] = [.R134a, .R404A, .R507, .R448A, .R449A, .R32, .R410A, .R290, .R717]

    public static let allSeries: [M04HeatExchangerSeriesSpec] = [
        M04HeatExchangerSeriesSpec(
            id: "guntner-gacc-rx",
            manufacturer: .guntner,
            seriesCode: "GACC RX",
            role: .evaporator,
            supportedRefrigerants: hfcBlendRefrigerants,
            defrostOptions: ["Circulation air defrost", "Electric defrost"],
            defrostOptionsRU: ["Воздушная оттайка", "Электрическая оттайка"],
            summaryRU: "Компактные кубические коммерческие воздухоохладители для ХФУ/ГФУ (в т.ч. R134a, R404A). Не предназначены для R717 (NH3).",
            summaryEN: "Compact cubic commercial air coolers for HFC refrigerants (incl. R134a, R404A). Not rated for R717 (NH3).",
            sourceCitation: guntnerGACCRXCitation
        ),
        M04HeatExchangerSeriesSpec(
            id: "guntner-ghn2",
            manufacturer: .guntner,
            seriesCode: "GHN.2",
            role: .evaporator,
            supportedRefrigerants: hfcBlendRefrigerants,
            defrostOptions: ["Circulation air defrost", "Electric defrost", "Hot gas defrost (order-specific)"],
            defrostOptionsRU: ["Воздушная оттайка", "Электрическая оттайка", "Оттайка горячим газом (опция)"],
            summaryRU: "Промышленные потолочные/настенные воздухоохладители для ГФУ-систем. Точная мощность подбирается в Güntner GPC.",
            summaryEN: "Industrial ceiling/wall air coolers for HFC systems. Exact capacity requires Güntner GPC selection.",
            sourceCitation: guntnerGHN2Citation
        ),
        M04HeatExchangerSeriesSpec(
            id: "guntner-gvd",
            manufacturer: .guntner,
            seriesCode: "GVD",
            role: .condenser,
            supportedRefrigerants: hfcBlendRefrigerants,
            defrostOptions: [],
            defrostOptionsRU: [],
            summaryRU: "Наружные V-образные воздушные конденсаторы для ГФУ-хладагентов (R134a, R404A и аналоги группы L1/A1). Не для R717.",
            summaryEN: "Outdoor V-coil dry air-cooled condensers for L1/A1 HFC refrigerants (incl. R134a, R404A). Not rated for R717.",
            sourceCitation: guntnerGVDCitation
        ),
        M04HeatExchangerSeriesSpec(
            id: "thermofin-air-coolers",
            manufacturer: .thermofin,
            seriesCode: "Industrial Air Coolers",
            role: .evaporator,
            supportedRefrigerants: thermofinAllSupported,
            defrostOptions: ["Air defrost", "Electric defrost", "Hot gas defrost (order-specific)"],
            defrostOptionsRU: ["Воздушная оттайка", "Электрическая оттайка", "Оттайка горячим газом (опция)"],
            summaryRU: "Потолочные и двухпоточные промышленные воздухоохладители thermofin® для ГФУ/ГФО, R290 и R717 (NH3). Сертификация DIN EN ISO 9001 / AD 2000 HP0.",
            summaryEN: "Ceiling-mounted and double-coil industrial air coolers for HFC/HFO, R290, and R717 (NH3). DIN EN ISO 9001 / AD 2000 HP0 certified.",
            sourceCitation: thermofinOverviewCitation
        ),
        M04HeatExchangerSeriesSpec(
            id: "thermofin-condensers",
            manufacturer: .thermofin,
            seriesCode: "Industrial Condensers",
            role: .condenser,
            supportedRefrigerants: thermofinAllSupported,
            defrostOptions: [],
            defrostOptionsRU: [],
            summaryRU: "Промышленные воздушные конденсаторы thermofin® (плоские и V-образные) для ГФУ/ГФО, R290 и R717 (NH3).",
            summaryEN: "Industrial air-cooled condensers (flat and V-coil) for HFC/HFO, R290, and R717 (NH3).",
            sourceCitation: thermofinOverviewCitation
        )
    ]

    /// Strict role and refrigerant filter — never substitutes another refrigerant.
    public static func matchingSeries(
        role: M04ExchangerRole,
        refrigerant: Refrigerant
    ) -> [M04HeatExchangerSeriesSpec] {
        allSeries.filter { $0.role == role && $0.supportedRefrigerants.contains(refrigerant) }
    }

    public static func selectCondition(
        role: M04ExchangerRole,
        airInletTemp: Temperature
    ) -> M04StandardRatingCondition {
        switch role {
        case .condenser:
            return .en327Condenser
        case .evaporator:
            let tAir = airInletTemp.value(in: .celsius)
            if tAir >= 5.0 { return .en328SC1 }
            if tAir >= -5.0 { return .en328SC2 }
            if tAir >= -22.0 { return .en328SC3 }
            return .en328SC4
        }
    }

    /// Converts site duty at actual `DT1` and altitude air-density ratio into equivalent EN 328 / EN 327 nominal capacity.
    public static func evaluateStandardRating(
        role: M04ExchangerRole,
        refrigerant: Refrigerant,
        heatDuty: ThermalPower,
        airInletTemp: Temperature,
        deltaT1: TemperatureDelta,
        airDensityCorrectionRatio: DimensionlessRatio
    ) throws -> M04StandardRatingAssessment {
        let condition = selectCondition(role: role, airInletTemp: airInletTemp)
        let dt1Actual = deltaT1.value(in: .kelvinDelta)
        let rhoRatio = airDensityCorrectionRatio.rawRatio
        let dt1Std = condition.standardDT1.value(in: .kelvinDelta)

        guard dt1Actual > 0.0 else {
            throw UnitError.nonPositiveQuantity(quantity: "deltaT1", value: dt1Actual)
        }
        guard rhoRatio > 0.0 else {
            throw UnitError.nonPositiveQuantity(quantity: "airDensityCorrectionRatio", value: rhoRatio)
        }

        let equivW = heatDuty.value(in: .watt) * (dt1Std / dt1Actual) / rhoRatio
        let equivalentNominalCapacity = try ThermalPower.watt(equivW)

        let finSpacing: String?
        var warnings: [String] = []
        switch role {
        case .evaporator:
            let tAir = airInletTemp.value(in: .celsius)
            if tAir >= 2.0 {
                finSpacing = "4 mm"
            } else if tAir >= -10.0 {
                finSpacing = "6–7 mm"
            } else {
                finSpacing = "7–10 mm"
            }
            if dt1Actual < 4.0 {
                warnings.append(String(format: "Evaporator DT1=%.1f K is below 4 K (very large surface / low dehumidification).", dt1Actual))
            } else if dt1Actual > 12.0 {
                warnings.append(String(format: "Evaporator DT1=%.1f K exceeds 12 K (heavy frosting and product dehydration risk).", dt1Actual))
            }
        case .condenser:
            finSpacing = nil
            if dt1Actual < 8.0 {
                warnings.append(String(format: "Condenser DT1=%.1f K is below 8 K (oversized condenser surface).", dt1Actual))
            } else if dt1Actual > 20.0 {
                warnings.append(String(format: "Condenser DT1=%.1f K exceeds 20 K (high condensing pressure / power penalty).", dt1Actual))
            }
        }

        let matched = matchingSeries(role: role, refrigerant: refrigerant)
        if matched.isEmpty {
            warnings.append("No bundled verified series matches \(role.rawValue) with \(refrigerant.rawValue); zero refrigerant substitution performed.")
        }

        let note = "Equivalent \(condition.rawValue) duty only. Exact model capacity/dimensions require official Güntner GPC or thermofin® rating sheets (zero fabricated model kW)."
        return M04StandardRatingAssessment(
            condition: condition,
            equivalentNominalCapacity: equivalentNominalCapacity,
            recommendedFinSpacingMm: finSpacing,
            matchingSeries: matched,
            warnings: warnings,
            catalogSelectionNote: note
        )
    }
}
