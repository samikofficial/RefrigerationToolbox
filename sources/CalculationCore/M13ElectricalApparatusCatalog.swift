import CoreUnits
import Foundation

// MARK: - Switchgear Brand & Datasheet Spec Models

public enum M13SwitchgearBrand: String, Sendable, Hashable, Codable, CaseIterable {
    case siemens = "Siemens"
    case abb = "ABB"
}

/// Verified datasheet specification for a thermal-magnetic Motor Starter Protector (MSP).
public struct M13MotorStarterProtectorSpec: Sendable, Hashable, Codable {
    public let brand: M13SwitchgearBrand
    public let series: String
    public let orderNumber: String
    public let legacyOrderNumber: String?
    public let frameSize: String
    public let overloadMin: ElectricCurrent
    public let overloadMax: ElectricCurrent
    public let magneticTripCurrent: ElectricCurrent?
    public let maxMotorPower400V: ElectricalPower
    public let tripClass: String
    public let sourceCitation: SourceCitation

    public init(
        brand: M13SwitchgearBrand,
        series: String,
        orderNumber: String,
        legacyOrderNumber: String? = nil,
        frameSize: String,
        overloadMin: ElectricCurrent,
        overloadMax: ElectricCurrent,
        magneticTripCurrent: ElectricCurrent? = nil,
        maxMotorPower400V: ElectricalPower,
        tripClass: String = "CLASS 10",
        sourceCitation: SourceCitation
    ) {
        self.brand = brand
        self.series = series
        self.orderNumber = orderNumber
        self.legacyOrderNumber = legacyOrderNumber
        self.frameSize = frameSize
        self.overloadMin = overloadMin
        self.overloadMax = overloadMax
        self.magneticTripCurrent = magneticTripCurrent
        self.maxMotorPower400V = maxMotorPower400V
        self.tripClass = tripClass
        self.sourceCitation = sourceCitation
    }
}

/// Verified datasheet specification for a 3-pole AC-3 power contactor at 400 V.
public struct M13ContactorSpec: Sendable, Hashable, Codable {
    public let brand: M13SwitchgearBrand
    public let series: String
    public let orderNumber: String
    public let frameSize: String
    public let ratedAC3Current400V: ElectricCurrent
    public let maxMotorPower400V: ElectricalPower
    public let sourceCitation: SourceCitation

    public init(
        brand: M13SwitchgearBrand,
        series: String,
        orderNumber: String,
        frameSize: String,
        ratedAC3Current400V: ElectricCurrent,
        maxMotorPower400V: ElectricalPower,
        sourceCitation: SourceCitation
    ) {
        self.brand = brand
        self.series = series
        self.orderNumber = orderNumber
        self.frameSize = frameSize
        self.ratedAC3Current400V = ratedAC3Current400V
        self.maxMotorPower400V = maxMotorPower400V
        self.sourceCitation = sourceCitation
    }
}

/// Verified datasheet specification for an RCBO (30 mA, Type A, Curve C, 6 kA).
public struct M13RCBOSpec: Sendable, Hashable, Codable {
    public let brand: M13SwitchgearBrand
    public let series: String
    public let typeDesignation: String
    public let orderNumber: String
    public let poles: String
    public let ratedCurrent: ElectricCurrent
    public let residualCurrentmA: Int
    public let rcdType: String
    public let curve: String
    public let breakingCapacityKA: Int
    public let sourceCitation: SourceCitation

    public init(
        brand: M13SwitchgearBrand,
        series: String,
        typeDesignation: String,
        orderNumber: String,
        poles: String,
        ratedCurrent: ElectricCurrent,
        residualCurrentmA: Int = 30,
        rcdType: String = "A",
        curve: String = "C",
        breakingCapacityKA: Int = 6,
        sourceCitation: SourceCitation
    ) {
        self.brand = brand
        self.series = series
        self.typeDesignation = typeDesignation
        self.orderNumber = orderNumber
        self.poles = poles
        self.ratedCurrent = ratedCurrent
        self.residualCurrentmA = residualCurrentmA
        self.rcdType = rcdType
        self.curve = curve
        self.breakingCapacityKA = breakingCapacityKA
        self.sourceCitation = sourceCitation
    }
}

/// Switchgear recommendation for a single manufacturer.
public struct M13BrandSwitchgearRecommendation: Sendable, Hashable, Codable {
    public let brand: M13SwitchgearBrand
    public let motorStarterProtector: M13MotorStarterProtectorSpec?
    public let mspRecommendedSetting: ElectricCurrent?
    public let mspNote: String?
    public let contactor: M13ContactorSpec?
    public let contactorCount: Int
    public let contactorNote: String?
    public let rcbo1PN: M13RCBOSpec?
    public let rcbo3PN: M13RCBOSpec?
    public let rcboNote: String?
    public let warnings: [String]

    public init(
        brand: M13SwitchgearBrand,
        motorStarterProtector: M13MotorStarterProtectorSpec?,
        mspRecommendedSetting: ElectricCurrent?,
        mspNote: String? = nil,
        contactor: M13ContactorSpec?,
        contactorCount: Int,
        contactorNote: String? = nil,
        rcbo1PN: M13RCBOSpec?,
        rcbo3PN: M13RCBOSpec?,
        rcboNote: String? = nil,
        warnings: [String] = []
    ) {
        self.brand = brand
        self.motorStarterProtector = motorStarterProtector
        self.mspRecommendedSetting = mspRecommendedSetting
        self.mspNote = mspNote
        self.contactor = contactor
        self.contactorCount = contactorCount
        self.contactorNote = contactorNote
        self.rcbo1PN = rcbo1PN
        self.rcbo3PN = rcbo3PN
        self.rcboNote = rcboNote
        self.warnings = warnings
    }
}

/// Paired Siemens & ABB switchgear selection for a calculated electrical load.
public struct M13SwitchgearSelection: Sendable, Hashable, Codable {
    public let loadId: String
    public let siemens: M13BrandSwitchgearRecommendation
    public let abb: M13BrandSwitchgearRecommendation

    public init(
        loadId: String,
        siemens: M13BrandSwitchgearRecommendation,
        abb: M13BrandSwitchgearRecommendation
    ) {
        self.loadId = loadId
        self.siemens = siemens
        self.abb = abb
    }
}

// MARK: - Verified Catalog Data

public enum M13ElectricalApparatusCatalog {
    public static let siemensMSPCitation = SourceCitation(
        sourceId: "siemens-ic10-3rv20",
        documentCode: "Siemens SIRIUS IC 10 (3RV20 / 3RV1041)",
        sectionOrPage: "Motor Starter Protectors S00/S0/S2/S3, Class 10"
    )
    public static let siemensContactorCitation = SourceCitation(
        sourceId: "siemens-ic10-3rt20",
        documentCode: "Siemens SIRIUS IC 10 (3RT20)",
        sectionOrPage: "3-Pole Power Contactors AC-3 400 V"
    )
    public static let siemensRCBOCitation = SourceCitation(
        sourceId: "siemens-lv10-5su1",
        documentCode: "Siemens SENTRON LV 10 (5SU1)",
        sectionOrPage: "RCBO 1P+N 230 V, 30 mA, Type A, Curve C, 6 kA"
    )
    public static let abbMSPCitation = SourceCitation(
        sourceId: "abb-ms-datasheet",
        documentCode: "ABB Manual Motor Starters MS132 / MS165",
        sectionOrPage: "Trip Class 10, 400V AC"
    )
    public static let abbContactorCitation = SourceCitation(
        sourceId: "abb-af-datasheet",
        documentCode: "ABB AF Contactors Technical Datasheet",
        sectionOrPage: "AF09–AF96 AC-3 400 V"
    )
    public static let abbRCBOCitation = SourceCitation(
        sourceId: "abb-ds201-ds203nc",
        documentCode: "ABB System pro M compact DS201 / DS203NC",
        sectionOrPage: "RCBO 30 mA, Type A, Curve C, 6 kA"
    )

    private static func amp(_ value: Double) -> ElectricCurrent {
        // Safe strictly positive datasheet constants.
        try! ElectricCurrent.amperes(value)
    }

    private static func kw(_ value: Double) -> ElectricalPower {
        try! ElectricalPower(value: value, unit: .kilowatt)
    }

    private static func siemensMSP(
        _ series: String,
        _ orderNumber: String,
        legacy: String? = nil,
        _ frame: String,
        _ minA: Double,
        _ maxA: Double,
        _ magA: Double,
        _ powerKW: Double
    ) -> M13MotorStarterProtectorSpec {
        M13MotorStarterProtectorSpec(
            brand: .siemens,
            series: series,
            orderNumber: orderNumber,
            legacyOrderNumber: legacy,
            frameSize: frame,
            overloadMin: amp(minA),
            overloadMax: amp(maxA),
            magneticTripCurrent: amp(magA),
            maxMotorPower400V: kw(powerKW),
            sourceCitation: siemensMSPCitation
        )
    }

    private static func abbMSP(
        _ series: String,
        _ orderNumber: String,
        _ frame: String,
        _ minA: Double,
        _ maxA: Double,
        _ magA: Double,
        _ powerKW: Double
    ) -> M13MotorStarterProtectorSpec {
        M13MotorStarterProtectorSpec(
            brand: .abb,
            series: series,
            orderNumber: orderNumber,
            legacyOrderNumber: nil,
            frameSize: frame,
            overloadMin: amp(minA),
            overloadMax: amp(maxA),
            magneticTripCurrent: amp(magA),
            maxMotorPower400V: kw(powerKW),
            sourceCitation: abbMSPCitation
        )
    }

    /// Monotonic primary selector table: S00 (0.11–16 A), S0 (16–40 A), S2 (35–45 A), S3 (45–100 A).
    public static let siemensMSPs: [M13MotorStarterProtectorSpec] = [
        // S00 — 3RV2011
        siemensMSP("3RV2011", "3RV2011-0AA10", "S00", 0.11, 0.16, 2.1, 0.04),
        siemensMSP("3RV2011", "3RV2011-0BA10", "S00", 0.14, 0.20, 2.7, 0.06),
        siemensMSP("3RV2011", "3RV2011-0CA10", "S00", 0.18, 0.25, 3.5, 0.09),
        siemensMSP("3RV2011", "3RV2011-0DA10", "S00", 0.22, 0.32, 4.5, 0.09),
        siemensMSP("3RV2011", "3RV2011-0EA10", "S00", 0.28, 0.40, 5.6, 0.12),
        siemensMSP("3RV2011", "3RV2011-0FA10", "S00", 0.35, 0.50, 7.0, 0.12),
        siemensMSP("3RV2011", "3RV2011-0GA10", "S00", 0.45, 0.63, 8.8, 0.18),
        siemensMSP("3RV2011", "3RV2011-0HA10", "S00", 0.55, 0.80, 11.0, 0.25),
        siemensMSP("3RV2011", "3RV2011-0JA10", "S00", 0.70, 1.00, 13.0, 0.37),
        siemensMSP("3RV2011", "3RV2011-0KA10", "S00", 0.90, 1.25, 16.0, 0.37),
        siemensMSP("3RV2011", "3RV2011-1AA10", "S00", 1.10, 1.60, 21.0, 0.55),
        siemensMSP("3RV2011", "3RV2011-1BA10", "S00", 1.40, 2.00, 26.0, 0.75),
        siemensMSP("3RV2011", "3RV2011-1CA10", "S00", 1.80, 2.50, 33.0, 0.75),
        siemensMSP("3RV2011", "3RV2011-1DA10", "S00", 2.20, 3.20, 42.0, 1.1),
        siemensMSP("3RV2011", "3RV2011-1EA10", "S00", 2.80, 4.00, 52.0, 1.5),
        siemensMSP("3RV2011", "3RV2011-1FA10", "S00", 3.50, 5.00, 65.0, 2.2),
        siemensMSP("3RV2011", "3RV2011-1GA10", "S00", 4.50, 6.30, 82.0, 2.2),
        siemensMSP("3RV2011", "3RV2011-1HA10", "S00", 5.50, 8.00, 104.0, 3.0),
        siemensMSP("3RV2011", "3RV2011-1JA10", "S00", 7.00, 10.0, 130.0, 4.0),
        siemensMSP("3RV2011", "3RV2011-1KA10", "S00", 9.00, 12.5, 163.0, 5.5),
        siemensMSP("3RV2011", "3RV2011-4AA10", "S00", 11.0, 16.0, 208.0, 7.5),
        // S0 — 3RV2021 (above 16 A)
        siemensMSP("3RV2021", "3RV2021-4BA10", "S0", 14.0, 20.0, 260.0, 7.5),
        siemensMSP("3RV2021", "3RV2021-4CA10", "S0", 17.0, 22.0, 290.0, 11.0),
        siemensMSP("3RV2021", "3RV2021-4DA10", "S0", 20.0, 25.0, 325.0, 11.0),
        siemensMSP("3RV2021", "3RV2021-4NA10", "S0", 23.0, 28.0, 364.0, 15.0),
        siemensMSP("3RV2021", "3RV2021-4EA10", "S0", 27.0, 32.0, 416.0, 15.0),
        siemensMSP("3RV2021", "3RV2021-4PA10", "S0", 30.0, 36.0, 468.0, 18.5),
        siemensMSP("3RV2021", "3RV2021-4UA10", "S0", 34.0, 40.0, 520.0, 18.5),
        // S2 — 3RV2031 (40–45 A bridge)
        siemensMSP("3RV2031", "3RV2031-4VA10", "S2", 35.0, 45.0, 650.0, 22.0),
        // S3 — 3RV2041 (45–100 A industrial heavy-duty)
        siemensMSP("3RV2041", "3RV2041-4JA10", legacy: "3RV1041-4JA10", "S3", 45.0, 63.0, 819.0, 30.0),
        siemensMSP("3RV2041", "3RV2041-4KA10", "S3", 57.0, 75.0, 975.0, 37.0),
        siemensMSP("3RV2041", "3RV2041-4RA10", "S3", 65.0, 84.0, 1170.0, 45.0),
        siemensMSP("3RV2041", "3RV2041-4YA10", "S3", 75.0, 93.0, 1300.0, 45.0),
        siemensMSP("3RV2041", "3RV2041-4MA10", "S3", 80.0, 100.0, 1300.0, 45.0),
    ]

    public static let abbMSPs: [M13MotorStarterProtectorSpec] = [
        // MS132 (0.10–32 A) — nominal instantaneous magnetic trip Ii (midpoint of ABB ±20% band)
        abbMSP("MS132", "MS132-0.16", "MS132", 0.10, 0.16, 1.56, 0.03),
        abbMSP("MS132", "MS132-0.25", "MS132", 0.16, 0.25, 2.44, 0.06),
        abbMSP("MS132", "MS132-0.4", "MS132", 0.25, 0.40, 3.90, 0.09),
        abbMSP("MS132", "MS132-0.63", "MS132", 0.40, 0.63, 6.14, 0.18),
        abbMSP("MS132", "MS132-1.0", "MS132", 0.63, 1.00, 11.5, 0.25),
        abbMSP("MS132", "MS132-1.6", "MS132", 1.00, 1.60, 18.4, 0.55),
        abbMSP("MS132", "MS132-2.5", "MS132", 1.60, 2.50, 28.8, 0.75),
        abbMSP("MS132", "MS132-4.0", "MS132", 2.50, 4.00, 50.0, 1.5),
        abbMSP("MS132", "MS132-6.3", "MS132", 4.00, 6.30, 78.8, 2.2),
        abbMSP("MS132", "MS132-10", "MS132", 6.30, 10.0, 150.0, 4.0),
        abbMSP("MS132", "MS132-12", "MS132", 8.00, 12.0, 180.0, 5.5),
        abbMSP("MS132", "MS132-16", "MS132", 10.0, 16.0, 240.0, 7.5),
        abbMSP("MS132", "MS132-20", "MS132", 16.0, 20.0, 300.0, 9.0),
        abbMSP("MS132", "MS132-25", "MS132", 20.0, 25.0, 375.0, 11.5),
        abbMSP("MS132", "MS132-32", "MS132", 25.0, 32.0, 480.0, 15.0),
        // MS165 (> 32–80 A) — nominal instantaneous magnetic trip Ii per ABB MS165 datasheet
        abbMSP("MS165", "MS165-42", "MS165", 30.0, 42.0, 630.0, 22.0),
        abbMSP("MS165", "MS165-54", "MS165", 40.0, 54.0, 810.0, 22.0),
        abbMSP("MS165", "MS165-65", "MS165", 52.0, 65.0, 975.0, 30.0),
        abbMSP("MS165", "MS165-73", "MS165", 62.0, 73.0, 1022.0, 37.0),
        abbMSP("MS165", "MS165-80", "MS165", 70.0, 80.0, 1120.0, 45.0),
    ]

    public static let siemensContactors: [M13ContactorSpec] = [
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2016", frameSize: "S00", ratedAC3Current400V: amp(9.0), maxMotorPower400V: kw(4.0), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2017", frameSize: "S00", ratedAC3Current400V: amp(12.0), maxMotorPower400V: kw(5.5), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2018", frameSize: "S00", ratedAC3Current400V: amp(16.0), maxMotorPower400V: kw(7.5), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2026", frameSize: "S0", ratedAC3Current400V: amp(25.0), maxMotorPower400V: kw(11.0), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2027", frameSize: "S0", ratedAC3Current400V: amp(32.0), maxMotorPower400V: kw(15.0), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2028", frameSize: "S0", ratedAC3Current400V: amp(38.0), maxMotorPower400V: kw(18.5), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2035", frameSize: "S2", ratedAC3Current400V: amp(40.0), maxMotorPower400V: kw(18.5), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2036", frameSize: "S2", ratedAC3Current400V: amp(50.0), maxMotorPower400V: kw(22.0), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2037", frameSize: "S2", ratedAC3Current400V: amp(65.0), maxMotorPower400V: kw(30.0), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2038", frameSize: "S2", ratedAC3Current400V: amp(80.0), maxMotorPower400V: kw(37.0), sourceCitation: siemensContactorCitation),
        M13ContactorSpec(brand: .siemens, series: "SIRIUS 3RT20", orderNumber: "3RT2046", frameSize: "S3", ratedAC3Current400V: amp(95.0), maxMotorPower400V: kw(45.0), sourceCitation: siemensContactorCitation),
    ]

    public static let abbContactors: [M13ContactorSpec] = [
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF09", frameSize: "AF09", ratedAC3Current400V: amp(9.0), maxMotorPower400V: kw(4.0), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF12", frameSize: "AF12", ratedAC3Current400V: amp(12.0), maxMotorPower400V: kw(5.5), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF16", frameSize: "AF16", ratedAC3Current400V: amp(18.0), maxMotorPower400V: kw(7.5), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF26", frameSize: "AF26", ratedAC3Current400V: amp(26.0), maxMotorPower400V: kw(11.0), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF30", frameSize: "AF30", ratedAC3Current400V: amp(32.0), maxMotorPower400V: kw(15.0), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF38", frameSize: "AF38", ratedAC3Current400V: amp(38.0), maxMotorPower400V: kw(18.5), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF40", frameSize: "AF40", ratedAC3Current400V: amp(40.0), maxMotorPower400V: kw(18.5), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF52", frameSize: "AF52", ratedAC3Current400V: amp(53.0), maxMotorPower400V: kw(22.0), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF65", frameSize: "AF65", ratedAC3Current400V: amp(65.0), maxMotorPower400V: kw(30.0), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF80", frameSize: "AF80", ratedAC3Current400V: amp(80.0), maxMotorPower400V: kw(37.0), sourceCitation: abbContactorCitation),
        M13ContactorSpec(brand: .abb, series: "ABB AF", orderNumber: "AF96", frameSize: "AF96", ratedAC3Current400V: amp(96.0), maxMotorPower400V: kw(45.0), sourceCitation: abbContactorCitation),
    ]

    public static let siemensRCBOs1PN: [M13RCBOSpec] = [
        M13RCBOSpec(brand: .siemens, series: "SENTRON 5SU1", typeDesignation: "5SU1 C6 A30", orderNumber: "5SU1356-7KK06", poles: "1P+N", ratedCurrent: amp(6.0), sourceCitation: siemensRCBOCitation),
        M13RCBOSpec(brand: .siemens, series: "SENTRON 5SU1", typeDesignation: "5SU1 C10 A30", orderNumber: "5SU1356-7KK10", poles: "1P+N", ratedCurrent: amp(10.0), sourceCitation: siemensRCBOCitation),
        M13RCBOSpec(brand: .siemens, series: "SENTRON 5SU1", typeDesignation: "5SU1 C13 A30", orderNumber: "5SU1356-7KK13", poles: "1P+N", ratedCurrent: amp(13.0), sourceCitation: siemensRCBOCitation),
        M13RCBOSpec(brand: .siemens, series: "SENTRON 5SU1", typeDesignation: "5SU1 C16 A30", orderNumber: "5SU1356-7KK16", poles: "1P+N", ratedCurrent: amp(16.0), sourceCitation: siemensRCBOCitation),
        M13RCBOSpec(brand: .siemens, series: "SENTRON 5SU1", typeDesignation: "5SU1 C20 A30", orderNumber: "5SU1356-7KK20", poles: "1P+N", ratedCurrent: amp(20.0), sourceCitation: siemensRCBOCitation),
        M13RCBOSpec(brand: .siemens, series: "SENTRON 5SU1", typeDesignation: "5SU1 C25 A30", orderNumber: "5SU1356-7KK25", poles: "1P+N", ratedCurrent: amp(25.0), sourceCitation: siemensRCBOCitation),
        M13RCBOSpec(brand: .siemens, series: "SENTRON 5SU1", typeDesignation: "5SU1 C32 A30", orderNumber: "5SU1356-7KK32", poles: "1P+N", ratedCurrent: amp(32.0), sourceCitation: siemensRCBOCitation),
        M13RCBOSpec(brand: .siemens, series: "SENTRON 5SU1", typeDesignation: "5SU1 C40 A30", orderNumber: "5SU1356-7KK40", poles: "1P+N", ratedCurrent: amp(40.0), sourceCitation: siemensRCBOCitation),
    ]

    public static let abbRCBOs1PN: [M13RCBOSpec] = [
        M13RCBOSpec(brand: .abb, series: "DS201", typeDesignation: "DS201 C6 A30", orderNumber: "2CSR255140R1064", poles: "1P+N", ratedCurrent: amp(6.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS201", typeDesignation: "DS201 C10 A30", orderNumber: "2CSR255140R1104", poles: "1P+N", ratedCurrent: amp(10.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS201", typeDesignation: "DS201 C16 A30", orderNumber: "2CSR255140R1164", poles: "1P+N", ratedCurrent: amp(16.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS201", typeDesignation: "DS201 C20 A30", orderNumber: "2CSR255140R1204", poles: "1P+N", ratedCurrent: amp(20.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS201", typeDesignation: "DS201 C25 A30", orderNumber: "2CSR255140R1254", poles: "1P+N", ratedCurrent: amp(25.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS201", typeDesignation: "DS201 C32 A30", orderNumber: "2CSR255140R1324", poles: "1P+N", ratedCurrent: amp(32.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS201", typeDesignation: "DS201 C40 A30", orderNumber: "2CSR255140R1404", poles: "1P+N", ratedCurrent: amp(40.0), sourceCitation: abbRCBOCitation),
    ]

    public static let abbRCBOs3PN: [M13RCBOSpec] = [
        M13RCBOSpec(brand: .abb, series: "DS203NC", typeDesignation: "DS203NC C6 A30", orderNumber: "2CSR256140R1064", poles: "3P+N", ratedCurrent: amp(6.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS203NC", typeDesignation: "DS203NC C10 A30", orderNumber: "2CSR256140R1104", poles: "3P+N", ratedCurrent: amp(10.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS203NC", typeDesignation: "DS203NC C16 A30", orderNumber: "2CSR256140R1164", poles: "3P+N", ratedCurrent: amp(16.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS203NC", typeDesignation: "DS203NC C20 A30", orderNumber: "2CSR256140R1204", poles: "3P+N", ratedCurrent: amp(20.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS203NC", typeDesignation: "DS203NC C25 A30", orderNumber: "2CSR256140R1254", poles: "3P+N", ratedCurrent: amp(25.0), sourceCitation: abbRCBOCitation),
        M13RCBOSpec(brand: .abb, series: "DS203NC", typeDesignation: "DS203NC C32 A30", orderNumber: "2CSR256140R1324", poles: "3P+N", ratedCurrent: amp(32.0), sourceCitation: abbRCBOCitation),
    ]

    public struct M13SwitchgearSearchResults: Sendable, Hashable {
        public let msps: [M13MotorStarterProtectorSpec]
        public let contactors: [M13ContactorSpec]
        public let rcbos: [M13RCBOSpec]
        public var totalCount: Int { msps.count + contactors.count + rcbos.count }

        public init(
            msps: [M13MotorStarterProtectorSpec],
            contactors: [M13ContactorSpec],
            rcbos: [M13RCBOSpec]
        ) {
            self.msps = msps
            self.contactors = contactors
            self.rcbos = rcbos
        }
    }

    /// Searches Siemens & ABB switchgear by order number, legacy number (e.g. `3RV1041-4JA10` / `3rv1041`),
    /// series, frame size, or RCBO designation. Case- and hyphen-insensitive.
    public static func search(_ rawQuery: String, brand: M13SwitchgearBrand? = nil) -> M13SwitchgearSearchResults {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let compact = trimmed.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "")

        func matches(_ fields: [String?]) -> Bool {
            if trimmed.isEmpty { return true }
            for field in fields {
                guard let value = field?.uppercased(), !value.isEmpty else { continue }
                if value.contains(trimmed) { return true }
                let valueCompact = value.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "")
                if !compact.isEmpty && valueCompact.contains(compact) { return true }
            }
            return false
        }

        let allMSPs = (siemensMSPs + abbMSPs).filter { brand == nil || $0.brand == brand }
        let allContactors = (siemensContactors + abbContactors).filter { brand == nil || $0.brand == brand }
        let allRCBOs = (siemensRCBOs1PN + abbRCBOs1PN + abbRCBOs3PN).filter { brand == nil || $0.brand == brand }

        return M13SwitchgearSearchResults(
            msps: allMSPs.filter { matches([$0.orderNumber, $0.legacyOrderNumber, $0.series, $0.frameSize]) },
            contactors: allContactors.filter { matches([$0.orderNumber, $0.series, $0.frameSize]) },
            rcbos: allRCBOs.filter { matches([$0.orderNumber, $0.typeDesignation, $0.series, $0.poles]) }
        )
    }

    /// Returns opposite-brand MSPs whose overload current range overlaps `[spec.overloadMin, spec.overloadMax]`.
    public static func crossReferenceMSP(for spec: M13MotorStarterProtectorSpec) -> [M13MotorStarterProtectorSpec] {
        let candidates = spec.brand == .siemens ? abbMSPs : siemensMSPs
        let lo = spec.overloadMin.value(in: .ampere)
        let hi = spec.overloadMax.value(in: .ampere)
        return candidates.filter {
            let otherLo = $0.overloadMin.value(in: .ampere)
            let otherHi = $0.overloadMax.value(in: .ampere)
            return otherLo <= hi + 1e-6 && otherHi >= lo - 1e-6
        }
    }

    /// Returns the smallest opposite-brand AC-3 contactor with rated current >= `spec.ratedAC3Current400V`.
    public static func crossReferenceContactor(for spec: M13ContactorSpec) -> M13ContactorSpec? {
        let candidates = spec.brand == .siemens ? abbContactors : siemensContactors
        let targetA = spec.ratedAC3Current400V.value(in: .ampere)
        return candidates.first { $0.ratedAC3Current400V.value(in: .ampere) >= targetA - 1e-6 }
    }
}

// MARK: - Selector

public enum M13ElectricalApparatusSelector {
    public static func select(
        load: M13ElectricalLoadItem,
        result: M13LoadElectricalResult,
        phaseCount: M13PhaseCount
    ) -> M13SwitchgearSelection {
        let isVFD: Bool
        if case .externalVFD = load.startingMethod {
            isVFD = true
        } else {
            isVFD = false
        }

        let siemens = recommend(
            brand: .siemens,
            load: load,
            result: result,
            phaseCount: phaseCount,
            isVFD: isVFD,
            msps: M13ElectricalApparatusCatalog.siemensMSPs,
            contactors: M13ElectricalApparatusCatalog.siemensContactors,
            rcbos1PN: M13ElectricalApparatusCatalog.siemensRCBOs1PN,
            rcbos3PN: []
        )

        let abb = recommend(
            brand: .abb,
            load: load,
            result: result,
            phaseCount: phaseCount,
            isVFD: isVFD,
            msps: M13ElectricalApparatusCatalog.abbMSPs,
            contactors: M13ElectricalApparatusCatalog.abbContactors,
            rcbos1PN: M13ElectricalApparatusCatalog.abbRCBOs1PN,
            rcbos3PN: M13ElectricalApparatusCatalog.abbRCBOs3PN
        )

        return M13SwitchgearSelection(loadId: load.id, siemens: siemens, abb: abb)
    }

    private static func recommend(
        brand: M13SwitchgearBrand,
        load: M13ElectricalLoadItem,
        result: M13LoadElectricalResult,
        phaseCount: M13PhaseCount,
        isVFD: Bool,
        msps: [M13MotorStarterProtectorSpec],
        contactors: [M13ContactorSpec],
        rcbos1PN: [M13RCBOSpec],
        rcbos3PN: [M13RCBOSpec]
    ) -> M13BrandSwitchgearRecommendation {
        let runA = result.runningCurrent.value(in: .ampere)
        let startA = result.effectiveStartingCurrent.value(in: .ampere)
        let reqContactorA = result.requiredContactorAC3Current.value(in: .ampere)
        var warnings: [String] = []

        // 1. Motor Starter Protector (MSP)
        let selectedMSP = msps.first {
            let lo = $0.overloadMin.value(in: .ampere)
            let hi = $0.overloadMax.value(in: .ampere)
            return runA >= lo - 1e-6 && runA <= hi + 1e-6
        }
        var mspNote: String? = nil
        if let msp = selectedMSP {
            if let mag = msp.magneticTripCurrent, startA >= mag.value(in: .ampere) {
                warnings.append(
                    String(
                        format: "%@ %@: effective starting current (%.1f A) meets or exceeds magnetic trip (%.0f A) — verify inrush / trip class.",
                        brand.rawValue,
                        msp.orderNumber,
                        startA,
                        mag.value(in: .ampere)
                    )
                )
            }
            if let legacy = msp.legacyOrderNumber {
                mspNote = "Successor to legacy \(legacy)."
            }
        } else {
            let maxCatalogA = msps.map { $0.overloadMax.value(in: .ampere) }.max() ?? 0.0
            mspNote = String(
                format: "No %@ MSP covers %.1f A (catalog max %.0f A) — use MCCB + external thermal/electronic overload relay.",
                brand.rawValue,
                runA,
                maxCatalogA
            )
            warnings.append(mspNote!)
        }

        // 2. AC-3 Contactor
        let selectedContactor = contactors.first {
            $0.ratedAC3Current400V.value(in: .ampere) >= reqContactorA - 1e-6
        }
        var contactorNote: String? = nil
        if selectedContactor == nil {
            let maxContA = contactors.map { $0.ratedAC3Current400V.value(in: .ampere) }.max() ?? 0.0
            let higherSeries = brand == .siemens ? "3RT205 / 3RT206" : "AF116+"
            contactorNote = String(
                format: "Required AC-3 current %.1f A exceeds verified table (max %.0f A) — select higher frame (%@).",
                reqContactorA,
                maxContA,
                higherSeries
            )
            warnings.append(contactorNote!)
        } else if result.requiredContactorCount == 2 {
            contactorNote = "Part-Winding: 2 contactors each rated >= 60% MRA."
        } else if result.requiredContactorCount == 3 {
            contactorNote = "Star-Delta (Y-Δ): 3 contactors (main/delta >= I/√3)."
        }

        // 3. RCBO (30 mA, Type A, Curve C, 6 kA)
        let rcbo1PN: M13RCBOSpec?
        let rcbo3PN: M13RCBOSpec?
        var rcboNote: String? = nil

        if isVFD {
            rcbo1PN = nil
            rcbo3PN = nil
            let vfdMsg = "Type A 30 mA RCBO is prohibited on VFD/inverter circuits (smooth DC leakage can blind Type A). Use Type B RCD or direct fixed wiring per IEC 61800-5-1 / PUE-7."
            rcboNote = vfdMsg
            warnings.append(vfdMsg)
        } else {
            rcbo1PN = rcbos1PN.first { $0.ratedCurrent.value(in: .ampere) >= runA - 1e-6 }
            rcbo3PN = rcbos3PN.first { $0.ratedCurrent.value(in: .ampere) >= runA - 1e-6 }

            var rcboNotes: [String] = []
            if brand == .siemens && phaseCount == .threePhase {
                rcboNotes.append("For 3P+N circuits on Siemens use 4-pole 5SV3 RCCB + 5SY MCB (or 4P 5SU1 where available); 5SU1 1P+N shown for auxiliary/defrost/control lines.")
            }
            if load.category == .compressor {
                rcboNotes.append("Primary compressor protection is MSP + Contactor. RCBO (30 mA, Type A, C) applies to defrost heaters, drain/frame heaters, lighting, and wet-zone auxiliary lines.")
            }
            if rcbo1PN == nil && rcbo3PN == nil {
                rcboNotes.append(String(format: "Current %.1f A exceeds compact RCBO range — use separate RCCB + MCB.", runA))
            }
            rcboNote = rcboNotes.isEmpty ? nil : rcboNotes.joined(separator: " ")
        }

        return M13BrandSwitchgearRecommendation(
            brand: brand,
            motorStarterProtector: selectedMSP,
            mspRecommendedSetting: selectedMSP != nil ? result.runningCurrent : nil,
            mspNote: mspNote,
            contactor: selectedContactor,
            contactorCount: result.requiredContactorCount,
            contactorNote: contactorNote,
            rcbo1PN: rcbo1PN,
            rcbo3PN: rcbo3PN,
            rcboNote: rcboNote,
            warnings: warnings
        )
    }
}
