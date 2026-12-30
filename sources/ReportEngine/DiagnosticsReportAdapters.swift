import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation

/// Adapts standalone diagnostic & sizing estimators into verifiable `ReportSourceSection`s.
public enum DiagnosticsReportAdapters {

    public static func adaptSuperheatSubcooling(
        _ result: CalculationResult<SuperheatSubcoolingOutput>,
        sectionId: String = "sec-diag-sh-sc",
        title: String = "Diagnostics — Superheat & Subcooling (SH/SC)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(out.refrigerant.rawValue)))
            rows.append(.init(key: "t_evap_dew", label: "Evaporating Dew Temp", typedValue: .temperature(out.evaporatingDewTemp)))
            rows.append(.init(key: "t_cond_bubble", label: "Condensing Bubble Temp", typedValue: .temperature(out.condensingBubbleTemp)))
            rows.append(.init(key: "superheat", label: "Superheat (SH)", typedValue: .temperatureDelta(out.superheat)))
            rows.append(.init(key: "subcooling", label: "Subcooling (SC)", typedValue: .temperatureDelta(out.subcooling)))
            rows.append(.init(key: "primary_state", label: "Primary Diagnosis", typedValue: .text(out.primaryState.rawValue)))
        }
        return try makeSection(result, moduleId: .m11, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptEnergyTariff(
        _ result: CalculationResult<EnergyTariffOutput>,
        sectionId: String = "sec-diag-energy-tariff",
        title: String = "Diagnostics — Multi-Zone Energy Tariff",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "scheme", label: "Tariff Scheme", typedValue: .text(out.scheme.rawValue)))
            rows.append(.init(key: "daily_energy", label: "Total Daily Energy", typedValue: .electricalEnergy(out.totalDailyEnergy)))
            rows.append(.init(key: "annual_energy", label: "Total Annual Energy", typedValue: .electricalEnergy(out.totalAnnualEnergy)))
            rows.append(.init(key: "daily_cost", label: "Total Daily Cost", typedValue: .currency(out.totalDailyCost)))
            rows.append(.init(key: "annual_cost", label: "Total Annual Cost", typedValue: .currency(out.totalAnnualCost)))
        }
        return try makeSection(result, moduleId: .m09, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptRefrigerantCharge(
        _ result: CalculationResult<RefrigerantChargeEstimateOutput>,
        sectionId: String = "sec-diag-charge",
        title: String = "Diagnostics — Component Refrigerant Charge",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(out.refrigerant.rawValue)))
            rows.append(.init(key: "total_charge", label: "Total Charge", typedValue: .mass(out.totalCharge)))
            for comp in out.componentBreakdowns {
                rows.append(.init(key: "comp_\(comp.kind.rawValue)", label: comp.label, typedValue: .mass(comp.refrigerantMass)))
            }
        }
        return try makeSection(result, moduleId: .m08, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptDefrostEnergy(
        _ result: CalculationResult<DefrostEnergyOutput>,
        sectionId: String = "sec-diag-defrost",
        title: String = "Diagnostics — Defrost Energy & Heat Load",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "method", label: "Defrost Method", typedValue: .text(out.method.rawValue)))
            rows.append(.init(key: "total_duration", label: "Total Daily Duration", typedValue: .timeDuration(out.totalDailyDuration)))
            rows.append(.init(key: "daily_elec_energy", label: "Daily Electrical Energy", typedValue: .electricalEnergy(out.dailyElectricalEnergy)))
            rows.append(.init(key: "daily_room_heat", label: "Daily Heat Added to Room", typedValue: .thermalEnergy(out.dailyHeatAddedToRoom)))
            rows.append(.init(key: "avg_cooling_load", label: "Equivalent Avg Load", typedValue: .thermalPower(out.equivalentAverageCoolingLoad)))
        }
        return try makeSection(result, moduleId: .m02, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - Shared Helper

    private static func makeSection<Output: Sendable & Hashable & Codable>(
        _ result: CalculationResult<Output>,
        moduleId: ModuleID,
        sectionId: String,
        title: String,
        runId: String?,
        rows: [ReportValueRow]
    ) throws -> ReportSourceSection {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(result)
        let digest = try CanonicalJSON.digest(jsonData: data, excludingPaths: ResultDigestPolicy.v1ExcludedPaths)
        return ReportSourceSection(
            sectionId: sectionId,
            moduleId: moduleId,
            title: title,
            runId: runId ?? result.trace.traceId.uuidString,
            runResultDigest: digest,
            status: result.status,
            trace: result.trace,
            typedResults: rows,
            statePoints: []
        )
    }
}
