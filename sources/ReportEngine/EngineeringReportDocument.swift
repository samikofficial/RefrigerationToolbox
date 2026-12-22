import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Core Enums & Header Types

public enum ReportDocumentKind: String, Sendable, Hashable, Codable {
    case draft
    case final
}

public enum ReportLanguage: String, Sendable, Hashable, Codable, CaseIterable {
    case ru
    case en
}

public struct ReportCatalogIdentity: Sendable, Hashable, Codable {
    public let catalogVersion: String
    public let catalogSHA256: String
    public let channel: String
    public let signingKeyId: String?

    public init(
        catalogVersion: String,
        catalogSHA256: String,
        channel: String,
        signingKeyId: String? = nil
    ) {
        self.catalogVersion = catalogVersion
        self.catalogSHA256 = catalogSHA256
        self.channel = channel
        self.signingKeyId = signingKeyId
    }
}

public struct ReportHeader: Sendable, Hashable, Codable {
    public let projectId: String?
    public let projectName: String
    public let generatedAtISO: String
    public let appVersion: String
    public let coreVersion: String
    public let thermoBackends: [String]
    public let catalog: ReportCatalogIdentity?
    public let calculationModes: [ModuleID: CalculationMode]
    public let draftWatermark: String?

    public init(
        projectId: String?,
        projectName: String,
        generatedAtISO: String,
        appVersion: String,
        coreVersion: String,
        thermoBackends: [String],
        catalog: ReportCatalogIdentity?,
        calculationModes: [ModuleID: CalculationMode],
        draftWatermark: String?
    ) {
        self.projectId = projectId
        self.projectName = projectName
        self.generatedAtISO = generatedAtISO
        self.appVersion = appVersion
        self.coreVersion = coreVersion
        self.thermoBackends = thermoBackends
        self.catalog = catalog
        self.calculationModes = calculationModes
        self.draftWatermark = draftWatermark
    }
}

// MARK: - Strictly Typed Values (Full Parity with CoreUnits — Zero Bare Double)

public enum ReportValue: Sendable, Hashable, Codable {
    case pressure(Pressure)
    case pressureDelta(PressureDelta)
    case temperature(Temperature)
    case temperatureDelta(TemperatureDelta)
    case enthalpy(Enthalpy)
    case entropy(Entropy)
    case density(Density)
    case dynamicViscosity(DynamicViscosity)
    case thermalConductivity(ThermalConductivity)
    case specificHeatCapacity(SpecificHeatCapacity)
    case thermalResistance(ThermalResistance)
    case vaporQuality(VaporQuality)
    case massFlow(MassFlow)
    case volumeFlow(VolumeFlow)
    case thermalPower(ThermalPower)
    case mechanicalPower(MechanicalPower)
    case electricalPower(ElectricalPower)
    case thermalEnergy(ThermalEnergy)
    case electricalEnergy(ElectricalEnergy)
    case heatTransferCoeff(HeatTransferCoeff)
    case flowCoefficient(FlowCoefficient)
    case airChangeRate(AirChangeRate)
    case mass(Mass)
    case volume(Volume)
    case area(Area)
    case length(Length)
    case velocity(Velocity)
    case timeDuration(TimeDuration)
    case pressureVolumeProduct(PressureVolumeProduct)
    case soundPressureLevel(SoundPressureLevel)
    case frequency(Frequency)
    case voltage(Voltage)
    case electricCurrent(ElectricCurrent)
    case cop(COP)
    case ratio(DimensionlessRatio)
    case percentage(Percentage)
    case currency(CurrencyAmount)
    case energyCostRate(EnergyCostRate)
    case angle(Angle)
    case kinematicViscosity(KinematicViscosity)
    case powerFactor(PowerFactor)
    case electricalResistivity(ElectricalResistivity)
    case thermalDiffusivity(ThermalDiffusivity)
    case text(String)

    public func formatted(language: ReportLanguage) -> String {
        switch self {
        case .pressure(let p):
            switch p {
            case .absolute(let absP):
                return formatNum(absP.value(in: .bar), decimals: 3, language: language) + " bar(a)"
            case .gauge(let gaugeP):
                return formatNum(gaugeP.value(in: .bar), decimals: 3, language: language) + " bar(g)"
            }
        case .pressureDelta(let dp):
            return formatNum(dp.value(in: .bar), decimals: 3, language: language) + " Δbar"
        case .temperature(let t):
            return formatNum(t.value(in: .celsius), decimals: 2, language: language) + " °C"
        case .temperatureDelta(let dt):
            return formatNum(dt.value(in: .kelvinDelta), decimals: 2, language: language) + " ΔK"
        case .enthalpy(let h):
            return formatNum(h.value(in: .kilojoulePerKg), decimals: 2, language: language) + " kJ/kg"
        case .entropy(let s):
            return formatNum(s.value(in: .kilojoulePerKgK), decimals: 4, language: language) + " kJ/(kg·K)"
        case .density(let rho):
            return formatNum(rho.value(in: .kgPerCubicMeter), decimals: 3, language: language) + " kg/m³"
        case .dynamicViscosity(let mu):
            return formatNum(mu.value(in: .millipascalSecond), decimals: 4, language: language) + " mPa·s"
        case .thermalConductivity(let k):
            return formatNum(k.value(in: .wPerMK), decimals: 4, language: language) + " W/(m·K)"
        case .specificHeatCapacity(let cp):
            return formatNum(cp.value(in: .kilojoulePerKgK), decimals: 3, language: language) + " kJ/(kg·K)"
        case .thermalResistance(let r):
            return formatNum(r.value(in: .squareMeterKelvinPerWatt), decimals: 6, language: language) + " m²·K/W"
        case .vaporQuality(let q):
            return formatNum(q.fraction, decimals: 3, language: language)
        case .massFlow(let m):
            return formatNum(m.value(in: .kgPerHour), decimals: 2, language: language) + " kg/h"
        case .volumeFlow(let v):
            return formatNum(v.value(in: .cubicMetersPerHour), decimals: 2, language: language) + " m³/h"
        case .thermalPower(let q):
            return formatNum(q.value(in: .kilowatt), decimals: 3, language: language) + " kW"
        case .mechanicalPower(let w):
            return formatNum(w.value(in: .kilowatt), decimals: 3, language: language) + " kW (mech)"
        case .electricalPower(let p):
            return formatNum(p.value(in: .kilowatt), decimals: 3, language: language) + " kW (el)"
        case .thermalEnergy(let e):
            return formatNum(e.value(in: .kilowattHour), decimals: 2, language: language) + " kWh_th"
        case .electricalEnergy(let e):
            return formatNum(e.value(in: .kilowattHour), decimals: 2, language: language) + " kWh"
        case .heatTransferCoeff(let u):
            return formatNum(u.value(in: .wPerM2K), decimals: 2, language: language) + " W/(m²·K)"
        case .flowCoefficient(let kv):
            return formatNum(kv.value(in: .kv), decimals: 4, language: language) + " m³/h"
        case .airChangeRate(let acr):
            return formatNum(acr.value(in: .perDay), decimals: 2, language: language) + " 1/day"
        case .mass(let m):
            return formatNum(m.value(in: .kilogram), decimals: 3, language: language) + " kg"
        case .volume(let v):
            return formatNum(v.value(in: .liter), decimals: 2, language: language) + " L"
        case .area(let a):
            return formatNum(a.value(in: .squareMeter), decimals: 2, language: language) + " m²"
        case .length(let l):
            return formatNum(l.value(in: .meter), decimals: 2, language: language) + " m"
        case .velocity(let v):
            return formatNum(v.value(in: .metersPerSecond), decimals: 2, language: language) + " m/s"
        case .timeDuration(let t):
            return formatNum(t.value(in: .hour), decimals: 2, language: language) + " h"
        case .pressureVolumeProduct(let pv):
            return formatNum(pv.value(in: .barGaugeLiter), decimals: 2, language: language) + " bar(g)·L"
        case .soundPressureLevel(let spl):
            return formatNum(spl.value(in: .dBA), decimals: 1, language: language) + " dB(A)"
        case .frequency(let f):
            return formatNum(f.value(in: .hertz), decimals: 1, language: language) + " Hz"
        case .voltage(let u):
            return formatNum(u.value(in: .volt), decimals: 1, language: language) + " V"
        case .electricCurrent(let i):
            return formatNum(i.value(in: .ampere), decimals: 2, language: language) + " A"
        case .cop(let c):
            return formatNum(c.rawValue, decimals: 3, language: language)
        case .ratio(let r):
            return formatNum(r.rawRatio, decimals: 4, language: language)
        case .percentage(let pct):
            return formatNum(pct.percent, decimals: 2, language: language) + " %"
        case .currency(let c):
            return formatNum(c.amount, decimals: 2, language: language) + " \(c.currency.rawValue)"
        case .energyCostRate(let r):
            return formatNum(r.perKWh, decimals: 4, language: language) + " \(r.currency.rawValue)/kWh"
        case .angle(let a):
            return formatNum(a.value(in: .degree), decimals: 2, language: language) + " °"
        case .kinematicViscosity(let nu):
            return formatNum(nu.value(in: .centistokes), decimals: 2, language: language) + " cSt"
        case .powerFactor(let pf):
            return formatNum(pf.rawValue, decimals: 3, language: language)
        case .electricalResistivity(let rho):
            return formatNum(rho.value(in: .ohmSquareMillimeterPerMeter), decimals: 4, language: language) + " Ω·mm²/m"
        case .thermalDiffusivity(let alpha):
            return formatNum(alpha.value(in: .squareMillimeterPerSecond), decimals: 4, language: language) + " mm²/s"
        case .text(let s):
            return s
        }
    }

    private func formatNum(_ value: Double, decimals: Int, language: ReportLanguage) -> String {
        let formatted = String(format: "%.\(decimals)f", locale: Locale(identifier: "en_US_POSIX"), value)
        return language == .ru ? formatted.replacingOccurrences(of: ".", with: ",") : formatted
    }
}

public struct ReportValueRow: Sendable, Hashable, Codable {
    public let key: String
    public let label: String
    public let typedValue: ReportValue?
    public let displayFallback: String?

    public init(key: String, label: String, typedValue: ReportValue) {
        self.key = key
        self.label = label
        self.typedValue = typedValue
        self.displayFallback = nil
    }

    public init(key: String, label: String, displayValue: String) {
        self.key = key
        self.label = label
        self.typedValue = nil
        self.displayFallback = displayValue
    }

    public func renderedValue(language: ReportLanguage) -> String {
        if let typedValue {
            return typedValue.formatted(language: language)
        }
        return displayFallback ?? ""
    }
}

/// Explicitly pairs both `bar(a)` and `bar(g)` with `AtmosphericReference` per `03` §4.2.
public struct ReportStatePoint: Sendable, Hashable, Codable {
    public let pointId: String
    public let description: String
    public let pressureAbs: AbsolutePressure
    public let pressureGauge: GaugePressure
    public let atmosphericReference: AtmosphericReference
    public let temperature: Temperature
    public let enthalpy: Enthalpy
    public let entropy: Entropy
    public let density: Density
    public let quality: VaporQuality?

    public init(
        pointId: String,
        description: String,
        state: ThermodynamicState,
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) throws {
        self.pointId = pointId
        self.description = description
        self.pressureAbs = state.pressure
        self.pressureGauge = state.pressure.gauge(relativeTo: atmosphericReference)
        self.atmosphericReference = atmosphericReference
        self.temperature = state.temperature
        self.enthalpy = state.enthalpy
        self.entropy = state.entropy
        self.density = state.density
        self.quality = state.quality
    }
}

public struct ReportLineageRow: Sendable, Hashable, Codable {
    public let downstreamPort: String
    public let upstreamRunId: String
    public let upstreamPort: String
    public let valueDisplay: String

    public init(downstreamPort: String, upstreamRunId: String, upstreamPort: String, valueDisplay: String) {
        self.downstreamPort = downstreamPort
        self.upstreamRunId = upstreamRunId
        self.upstreamPort = upstreamPort
        self.valueDisplay = valueDisplay
    }
}

public struct ReportChartSeriesPoint: Sendable, Hashable, Codable {
    public let label: String
    public let x: Double
    public let y: Double

    public init(label: String, x: Double, y: Double) {
        self.label = label
        self.x = x
        self.y = y
    }
}

public struct ReportChart: Sendable, Hashable, Codable {
    public let chartId: String
    public let title: String
    public let xAxisLabel: String
    public let yAxisLabel: String
    public let points: [ReportChartSeriesPoint]

    public init(
        chartId: String,
        title: String,
        xAxisLabel: String,
        yAxisLabel: String,
        points: [ReportChartSeriesPoint]
    ) {
        self.chartId = chartId
        self.title = title
        self.xAxisLabel = xAxisLabel
        self.yAxisLabel = yAxisLabel
        self.points = points
    }
}

// MARK: - Sections, Registers & Integrity

public enum ReportBlock: Sendable, Hashable, Codable {
    case inputs([ReportValueRow])
    case assumptions([CalculationAssumption])
    case formulaSteps([TraceStep])
    case statePoints([ReportStatePoint])
    case results([ReportValueRow])
    case diagnostics([CalculationWarning])
    case lineage([ReportLineageRow])
    case chart(ReportChart)
    case missingSection(moduleId: ModuleID, reason: String)
}

public struct ReportSection: Sendable, Hashable, Codable {
    public let sectionId: String
    public let moduleId: ModuleID?
    public let runId: String?
    public let runResultDigest: String?
    public let title: String
    public let blocks: [ReportBlock]

    public init(
        sectionId: String,
        moduleId: ModuleID?,
        runId: String?,
        runResultDigest: String?,
        title: String,
        blocks: [ReportBlock]
    ) {
        self.sectionId = sectionId
        self.moduleId = moduleId
        self.runId = runId
        self.runResultDigest = runResultDigest
        self.title = title
        self.blocks = blocks
    }
}

public struct ReportAssumptionEntry: Sendable, Hashable, Codable {
    public let moduleId: ModuleID
    public let assumption: CalculationAssumption

    public init(moduleId: ModuleID, assumption: CalculationAssumption) {
        self.moduleId = moduleId
        self.assumption = assumption
    }
}

public struct ReportDiagnosticEntry: Sendable, Hashable, Codable {
    public let moduleId: ModuleID
    public let diagnostic: CalculationWarning

    public init(moduleId: ModuleID, diagnostic: CalculationWarning) {
        self.moduleId = moduleId
        self.diagnostic = diagnostic
    }
}

public struct ReportSourceEntry: Sendable, Hashable, Codable {
    public let citation: SourceCitation
    public let verificationStatus: String
    public let isUserSupplied: Bool

    public init(
        citation: SourceCitation,
        verificationStatus: String = "verified",
        isUserSupplied: Bool = false
    ) {
        self.citation = citation
        self.verificationStatus = verificationStatus
        self.isUserSupplied = isUserSupplied
    }
}

public struct ReportIntegrity: Sendable, Hashable, Codable {
    public let documentSHA256: String
    public let runResultDigests: [String: String]
    public let resultDigestPolicy: String

    public init(
        documentSHA256: String,
        runResultDigests: [String: String],
        resultDigestPolicy: String = "v1"
    ) {
        self.documentSHA256 = documentSHA256
        self.runResultDigests = runResultDigests
        self.resultDigestPolicy = resultDigestPolicy
    }
}

public struct EngineeringReportDocument: Sendable, Hashable, Codable {
    public let documentFormatVersion: Int
    public let reportKind: ReportDocumentKind
    public let language: ReportLanguage
    public let header: ReportHeader
    public let sections: [ReportSection]
    public let assumptionsRegister: [ReportAssumptionEntry]
    public let diagnosticsRegister: [ReportDiagnosticEntry]
    public let sourcesRegister: [ReportSourceEntry]
    public let billOfMaterials: [M10BOMItem]
    public let embeddedPHDiagramSVG: String?
    public let integrity: ReportIntegrity

    public init(
        documentFormatVersion: Int = 1,
        reportKind: ReportDocumentKind,
        language: ReportLanguage,
        header: ReportHeader,
        sections: [ReportSection],
        assumptionsRegister: [ReportAssumptionEntry],
        diagnosticsRegister: [ReportDiagnosticEntry],
        sourcesRegister: [ReportSourceEntry],
        billOfMaterials: [M10BOMItem],
        embeddedPHDiagramSVG: String? = nil,
        integrity: ReportIntegrity
    ) {
        self.documentFormatVersion = documentFormatVersion
        self.reportKind = reportKind
        self.language = language
        self.header = header
        self.sections = sections
        self.assumptionsRegister = assumptionsRegister
        self.diagnosticsRegister = diagnosticsRegister
        self.sourcesRegister = sourcesRegister
        self.billOfMaterials = billOfMaterials
        self.embeddedPHDiagramSVG = embeddedPHDiagramSVG
        self.integrity = integrity
    }
}
