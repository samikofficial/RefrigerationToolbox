import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation
import ThermoEngine

/// Converts `CalculationResult<Output>` from all 15 engineering modules (`M01`–`M15`)
/// into strictly typed `ReportSourceSection` objects ready for `ReportDocumentBuilder`.
///
/// Invariants:
/// - Zero bare `Double` — every physical quantity is wrapped in `ReportValue` (`CoreUnits`).
/// - Preserves full `CalculationTrace` (inputs, `.fast` assumptions, steps, warnings, blockers, sources).
/// - When `result.status == .blocked || result.output == nil`, emits strictly empty `typedResults` and `statePoints`.
public enum ReportSectionAdapter {

    // MARK: - M01 Single-Stage Cycle

    public static func adaptM01(
        _ result: CalculationResult<M01CycleOutput>,
        sectionId: String = "sec-m01",
        title: String = "M01 — Single-Stage Vapor Compression Cycle",
        runId: String? = nil,
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        var states: [ReportStatePoint] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(out.refrigerant.rawValue)))
            rows.append(.init(key: "p_evap", label: "Evaporating Pressure", typedValue: .pressure(.absolute(out.evapSaturation.pressure))))
            rows.append(.init(key: "t_evap_bubble", label: "Evap Bubble Temp", typedValue: .temperature(out.evapSaturation.bubbleTemp)))
            rows.append(.init(key: "t_evap_dew", label: "Evap Dew Temp", typedValue: .temperature(out.evapSaturation.dewTemp)))
            rows.append(.init(key: "evap_glide", label: "Evap Glide", typedValue: .temperatureDelta(out.evapSaturation.glide)))
            rows.append(.init(key: "p_cond", label: "Condensing Pressure", typedValue: .pressure(.absolute(out.condSaturation.pressure))))
            rows.append(.init(key: "t_cond_bubble", label: "Cond Bubble Temp", typedValue: .temperature(out.condSaturation.bubbleTemp)))
            rows.append(.init(key: "t_cond_dew", label: "Cond Dew Temp", typedValue: .temperature(out.condSaturation.dewTemp)))
            rows.append(.init(key: "pressure_ratio", label: "Pressure Ratio", typedValue: .ratio(out.pressureRatio)))
            rows.append(.init(key: "q0", label: "Specific Cooling Capacity", typedValue: .enthalpy(out.specificCoolingCapacity)))
            rows.append(.init(key: "ls", label: "Specific Isentropic Work", typedValue: .enthalpy(out.specificIsentropicWork)))
            rows.append(.init(key: "qk", label: "Specific Heat Rejection", typedValue: .enthalpy(out.specificHeatRejection)))
            rows.append(.init(key: "cop_theo", label: "Theoretical COP", typedValue: .cop(out.copTheoretical)))
            if let copEff = out.copEffective {
                rows.append(.init(key: "cop_eff", label: "Effective COP", typedValue: .cop(copEff)))
            }
            if let m = out.massFlow {
                rows.append(.init(key: "mass_flow", label: "Mass Flow", typedValue: .massFlow(m)))
            }
            if let qk = out.condenserHeatRejection {
                rows.append(.init(key: "cond_heat_rejection", label: "Condenser Heat Rejection", typedValue: .thermalPower(qk)))
            }
            if let wShaft = out.shaftPower {
                rows.append(.init(key: "shaft_power", label: "Shaft Power", typedValue: .mechanicalPower(wShaft)))
            }
            if let pEl = out.electricalPowerInput {
                rows.append(.init(key: "electrical_power", label: "Electrical Power", typedValue: .electricalPower(pEl)))
            }
            states = [
                try ReportStatePoint(pointId: "1", description: "Compressor Suction", state: out.compressorSuctionState, atmosphericReference: atmosphericReference),
                try ReportStatePoint(pointId: "2s", description: "Isentropic Discharge", state: out.isentropicDischargeState, atmosphericReference: atmosphericReference),
                try ReportStatePoint(pointId: "2", description: "Actual Discharge", state: out.actualDischargeState, atmosphericReference: atmosphericReference),
                try ReportStatePoint(pointId: "3", description: "Condenser Outlet", state: out.condenserOutletState, atmosphericReference: atmosphericReference),
                try ReportStatePoint(pointId: "4", description: "Evaporator Inlet", state: out.evaporatorInletState, atmosphericReference: atmosphericReference)
            ]
        }
        return try makeSection(result, moduleId: .m01, sectionId: sectionId, title: title, runId: runId, rows: rows, states: states)
    }

    // MARK: - M02 Cold Room Load

    public static func adaptM02(
        _ result: CalculationResult<M02ColdRoomOutput>,
        sectionId: String = "sec-m02",
        title: String = "M02 — Cold Room Heat Load",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "q1_transmission", label: "Transmission Load Q1", typedValue: .thermalPower(out.q1Transmission)))
            rows.append(.init(key: "q2_product", label: "Product Cooling Q2", typedValue: .thermalPower(out.q2ProductCooling)))
            rows.append(.init(key: "q2_respiration", label: "Respiration Load Q2r", typedValue: .thermalPower(out.q2Respiration)))
            rows.append(.init(key: "q3_infiltration", label: "Infiltration Load Q3", typedValue: .thermalPower(out.q3Infiltration)))
            rows.append(.init(key: "q4_operational", label: "Operational Load Q4", typedValue: .thermalPower(out.q4Operational)))
            rows.append(.init(key: "q5_defrost", label: "Defrost Load Q5", typedValue: .thermalPower(out.q5Defrost)))
            rows.append(.init(key: "total_load", label: "Total Chamber Heat Load", typedValue: .thermalPower(out.totalChamberHeatLoad)))
            rows.append(.init(key: "runtime_ratio_krv", label: "Runtime Ratio Krv", typedValue: .ratio(out.runtimeRatioKrv)))
            rows.append(.init(key: "required_capacity", label: "Required Equipment Capacity", typedValue: .thermalPower(out.requiredEquipmentCapacity)))
        }
        return try makeSection(result, moduleId: .m02, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M03 Compressor Selection

    public static func adaptM03(
        _ result: CalculationResult<M03SelectionOutput>,
        sectionId: String = "sec-m03",
        title: String = "M03 — Compressor Selection",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "accepted_count", label: "Accepted Candidates", typedValue: .text("\(out.acceptedCandidates.count)")))
            rows.append(.init(key: "rejected_count", label: "Rejected Candidates", typedValue: .text("\(out.rejectedCandidates.count)")))
            if let top = out.acceptedCandidates.first {
                rows.append(.init(key: "top_model", label: "Selected Model", typedValue: .text("\(top.manufacturer.rawValue) \(top.model)")))
                rows.append(.init(key: "top_capacity", label: "Total Cooling Capacity", typedValue: .thermalPower(top.totalCoolingCapacity)))
                rows.append(.init(key: "top_cop", label: "COP", typedValue: .cop(top.cop)))
                rows.append(.init(key: "top_power_input", label: "Electrical Power Input", typedValue: .electricalPower(top.totalPowerInput)))
            }
        }
        return try makeSection(result, moduleId: .m03, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M04 Heat Exchanger

    public static func adaptM04(
        _ result: CalculationResult<M04HeatExchangerOutput>,
        sectionId: String = "sec-m04",
        title: String = "M04 — Heat Exchanger Sizing",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "role", label: "Role", typedValue: .text(out.role.rawValue)))
            rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(out.refrigerant.rawValue)))
            rows.append(.init(key: "duty", label: "Heat Duty", typedValue: .thermalPower(out.heatDuty)))
            rows.append(.init(key: "lmtd", label: "LMTD", typedValue: .temperatureDelta(out.lmtd)))
            rows.append(.init(key: "effective_dt", label: "Effective Temp Diff", typedValue: .temperatureDelta(out.effectiveTempDiff)))
            rows.append(.init(key: "fouling_factor", label: "Fouling Factor", typedValue: .thermalResistance(out.foulingFactorUsed)))
            if let u = out.fouledOverallU {
                rows.append(.init(key: "fouled_u", label: "Fouled Overall U", typedValue: .heatTransferCoeff(u)))
            }
            if let area = out.requiredArea {
                rows.append(.init(key: "required_area", label: "Required Area", typedValue: .area(area)))
            }
            if let rating = out.standardRatingAssessment {
                rows.append(.init(key: "en_standard_condition", label: "EN 328/327 Standard", typedValue: .text(rating.condition.rawValue)))
                rows.append(.init(key: "equivalent_nominal_capacity", label: "Equivalent Nominal Capacity", typedValue: .thermalPower(rating.equivalentNominalCapacity)))
                if let fin = rating.recommendedFinSpacingMm {
                    rows.append(.init(key: "recommended_fin_spacing", label: "Recommended Fin Spacing", typedValue: .text(fin)))
                }
                let seriesList = rating.matchingSeries.isEmpty
                    ? "None in bundled catalog for \(out.refrigerant.rawValue)"
                    : rating.matchingSeries.map { "\($0.manufacturer.rawValue) \($0.seriesCode)" }.joined(separator: ", ")
                rows.append(.init(key: "matching_hx_series", label: "Matching Verified Series", typedValue: .text(seriesList)))
            }
        }
        return try makeSection(result, moduleId: .m04, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M05 Expansion Valve & Piping

    public static func adaptM05(
        _ result: CalculationResult<M05ExpansionAndPipingOutput>,
        sectionId: String = "sec-m05",
        title: String = "M05 — Expansion Valve & Piping",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            if let valve = out.valve {
                rows.append(.init(key: "valve_kv", label: "Required Kv", typedValue: .flowCoefficient(valve.requiredKv)))
                rows.append(.init(key: "valve_dp", label: "Available Valve Pressure Drop", typedValue: .pressureDelta(valve.availableValvePressureDrop)))
            }
            for line in out.lines {
                rows.append(.init(key: "line_\(line.id)_v", label: "\(line.role.rawValue) (\(line.id)) Velocity", typedValue: .velocity(line.velocityFullLoad)))
                rows.append(.init(key: "line_\(line.id)_dp", label: "\(line.role.rawValue) (\(line.id)) Pressure Drop", typedValue: .pressureDelta(line.pressureDrop)))
            }
        }
        return try makeSection(result, moduleId: .m05, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M06 Vessels & TR TS 032

    public static func adaptM06(
        _ result: CalculationResult<M06VesselsOutput>,
        sectionId: String = "sec-m06",
        title: String = "M06 — Pressure Vessels & TR TS 032",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(out.refrigerant.rawValue)))
            rows.append(.init(key: "evacuated_mass", label: "Evacuated Mass", typedValue: .mass(out.evacuatedMass)))
            rows.append(.init(key: "min_receiver_vol", label: "Required Receiver Volume", typedValue: .volume(out.requiredReceiverVolume)))
            rows.append(.init(key: "design_ps", label: "Design Gauge Pressure", typedValue: .pressure(.gauge(out.designGaugePressure))))
            rows.append(.init(key: "pv_product", label: "PS × V Product", typedValue: .pressureVolumeProduct(out.psVProduct)))
            rows.append(.init(key: "tr_ts_032_group", label: "TR TS 032 Fluid Group", typedValue: .text("\(out.trTs032FluidGroup)")))
        }
        return try makeSection(result, moduleId: .m06, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M07 Two-Stage & ECO

    public static func adaptM07(
        _ result: CalculationResult<M07TwoStageOutput>,
        sectionId: String = "sec-m07",
        title: String = "M07 — Two-Stage & Economizer Cycle",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "topology", label: "Topology", typedValue: .text(out.topology.rawValue)))
            rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(out.refrigerant.rawValue)))
            rows.append(.init(key: "lp_mass_flow", label: "Low-Stage Mass Flow", typedValue: .massFlow(out.lowStageMassFlow)))
            rows.append(.init(key: "hp_mass_flow", label: "High-Stage Mass Flow", typedValue: .massFlow(out.highStageMassFlow)))
            rows.append(.init(key: "lp_shaft_power", label: "Low-Stage Shaft Power", typedValue: .mechanicalPower(out.lowStageShaftPower)))
            rows.append(.init(key: "hp_shaft_power", label: "High-Stage Shaft Power", typedValue: .mechanicalPower(out.highStageShaftPower)))
            rows.append(.init(key: "total_shaft_power", label: "Total Shaft Power", typedValue: .mechanicalPower(out.totalShaftPower)))
            if let pEl = out.totalElectricalPower {
                rows.append(.init(key: "total_electrical_power", label: "Total Electrical Power", typedValue: .electricalPower(pEl)))
            }
            rows.append(.init(key: "cop_improvement", label: "COP Improvement Ratio", typedValue: .ratio(out.copImprovementRatio)))
        }
        return try makeSection(result, moduleId: .m07, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M08 Charge & Retrofit

    public static func adaptM08(
        _ result: CalculationResult<M08Output>,
        sectionId: String = "sec-m08",
        title: String = "M08 — Refrigerant Charge & Retrofit",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            if let charge = out.charge {
                rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(charge.refrigerant.rawValue)))
                rows.append(.init(key: "safety_class", label: "Safety Class", typedValue: .text(charge.safetyClass.rawValue)))
                rows.append(.init(key: "total_charge", label: "Total Charge", typedValue: .mass(charge.totalCharge)))
                if let maxCharge = charge.maxAllowedCharge {
                    rows.append(.init(key: "max_allowed_charge", label: "EN 378 Max Allowed Charge", typedValue: .mass(maxCharge)))
                }
                if let status = charge.safetyStatus {
                    rows.append(.init(key: "safety_status", label: "Safety Status", typedValue: .text(status.rawValue)))
                }
            }
            if let retro = out.retrofit {
                rows.append(.init(key: "baseline_ref", label: "Baseline Refrigerant", typedValue: .text(retro.baselineRefrigerant.rawValue)))
                rows.append(.init(key: "candidate_ref", label: "Candidate Refrigerant", typedValue: .text(retro.candidateRefrigerant.rawValue)))
                rows.append(.init(key: "vol_capacity_change", label: "Volumetric Capacity Change Ratio", typedValue: .ratio(retro.volumetricCapacityChangeFraction)))
                rows.append(.init(key: "cop_change_fraction", label: "COP Change Ratio", typedValue: .ratio(retro.copChangeFraction)))
            }
        }
        return try makeSection(result, moduleId: .m08, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M09 Energy & Cost

    public static func adaptM09(
        _ result: CalculationResult<M09Output>,
        sectionId: String = "sec-m09",
        title: String = "M09 — Annual Energy & Operating Cost",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "annual_energy", label: "Annual Electrical Energy", typedValue: .electricalEnergy(out.annualElectricalEnergy)))
            rows.append(.init(key: "annual_cooling", label: "Annual Cooling Energy", typedValue: .thermalEnergy(out.annualCoolingEnergy)))
            if let scop = out.seasonalCOP {
                rows.append(.init(key: "scop", label: "Seasonal COP (SCOP)", typedValue: .cop(scop)))
            }
            rows.append(.init(key: "annual_cost", label: "Annual Electricity Cost", typedValue: .currency(out.annualElectricityCost)))
        }
        return try makeSection(result, moduleId: .m09, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M10 Project Composition

    public static func adaptM10(
        _ result: CalculationResult<M10ProjectOutput>,
        sectionId: String = "sec-m10",
        title: String = "M10 — Integrated Project Composition",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "project_name", label: "Project Name", typedValue: .text(out.projectName)))
            rows.append(.init(key: "included_modules", label: "Included Modules", typedValue: .text(out.includedModules.map(\.rawValue).joined(separator: ", "))))
            rows.append(.init(key: "bom_items_count", label: "BOM Items", typedValue: .text("\(out.billOfMaterials.count)")))
        }
        return try makeSection(result, moduleId: .m10, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M11 P/T Lookup & SH/SC Diagnostics

    public static func adaptM11(
        _ result: CalculationResult<M11Output>,
        sectionId: String = "sec-m11",
        title: String = "M11 — Refrigerant P/T & SH/SC Diagnostics",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(out.refrigerant.rawValue)))
            rows.append(.init(key: "safety_class", label: "ASHRAE Safety Class", typedValue: .text(out.safetyClass.rawValue)))
            if let pt = out.saturationPoint {
                rows.append(.init(key: "p_abs", label: "Saturation Pressure (abs)", typedValue: .pressure(.absolute(pt.pressureAbs))))
                rows.append(.init(key: "p_gauge", label: "Saturation Pressure (gauge)", typedValue: .pressure(.gauge(pt.pressureGauge))))
                rows.append(.init(key: "t_bubble", label: "Bubble Point Temp", typedValue: .temperature(pt.bubbleTemp)))
                rows.append(.init(key: "t_dew", label: "Dew Point Temp", typedValue: .temperature(pt.dewTemp)))
                rows.append(.init(key: "glide", label: "Temperature Glide", typedValue: .temperatureDelta(pt.glide)))
            }
            if let diag = out.fieldDiagnostics {
                rows.append(.init(key: "superheat_dew", label: "Superheat (vs Dew)", typedValue: .temperatureDelta(diag.superheatVsDew)))
                rows.append(.init(key: "subcooling_bubble", label: "Subcooling (vs Bubble)", typedValue: .temperatureDelta(diag.subcoolingVsBubble)))
            }
        }
        return try makeSection(result, moduleId: .m11, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M12 Product Cooling & Freezing

    public static func adaptM12(
        _ result: CalculationResult<M12Output>,
        sectionId: String = "sec-m12",
        title: String = "M12 — Product Cooling & Freezing",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "q_above", label: "Sensible Heat Above Freezing", typedValue: .thermalEnergy(out.sensibleHeatAboveFreezing)))
            rows.append(.init(key: "q_latent", label: "Latent Heat of Freezing", typedValue: .thermalEnergy(out.latentHeatOfFreezing)))
            rows.append(.init(key: "q_below", label: "Sensible Heat Below Freezing", typedValue: .thermalEnergy(out.sensibleHeatBelowFreezing)))
            rows.append(.init(key: "q_total_energy", label: "Total Product Heat Energy", typedValue: .thermalEnergy(out.totalProductHeatEnergy)))
            rows.append(.init(key: "q_avg_power", label: "Average Cooling Power", typedValue: .thermalPower(out.averageCoolingThermalPower)))
            rows.append(.init(key: "q_peak_power", label: "Peak Cooling Power", typedValue: .thermalPower(out.peakCoolingThermalPower)))
            if let tau = out.estimatedFreezingDuration {
                rows.append(.init(key: "plank_time", label: "Plank Freezing Time", typedValue: .timeDuration(tau)))
            }
            if let bi = out.biotNumber {
                rows.append(.init(key: "biot_number", label: "Biot Number", typedValue: .ratio(bi)))
            }
            if let alpha = out.frozenThermalDiffusivity {
                rows.append(.init(key: "thermal_diffusivity", label: "Frozen Thermal Diffusivity", typedValue: .thermalDiffusivity(alpha)))
            }
        }
        return try makeSection(result, moduleId: .m12, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M13 Electrical & Automation

    public static func adaptM13(
        _ result: CalculationResult<M13Output>,
        sectionId: String = "sec-m13",
        title: String = "M13 — Electrical Drives & Automation",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "total_running_current", label: "Total Running Current", typedValue: .electricCurrent(out.totalRunningCurrent)))
            rows.append(.init(key: "total_electrical_power", label: "Total Electrical Power", typedValue: .electricalPower(out.totalElectricalPower)))
            rows.append(.init(key: "peak_inrush_current", label: "Peak Inrush Current", typedValue: .electricCurrent(out.peakInrushCurrent)))
            if let cable = out.cableResult {
                rows.append(.init(key: "cable_area", label: "Selected Cable Cross-Section", typedValue: .area(cable.selectedCrossSection)))
                rows.append(.init(key: "cable_ampacity", label: "Derated Ampacity", typedValue: .electricCurrent(cable.deratedAmpacity)))
                rows.append(.init(key: "cable_vdrop", label: "Voltage Drop", typedValue: .voltage(cable.voltageDrop)))
                rows.append(.init(key: "cable_vdrop_pct", label: "Voltage Drop (%)", typedValue: .percentage(cable.voltageDropPercent)))
            }
            if let sw = out.switchgearSelection {
                appendSwitchgearRows(sw.siemens, prefix: "siemens", labelPrefix: "Siemens", into: &rows)
                appendSwitchgearRows(sw.abb, prefix: "abb", labelPrefix: "ABB", into: &rows)
            }
            if out.loadSwitchgearSelections.count > 1 {
                for sel in out.loadSwitchgearSelections {
                    rows.append(.init(
                        key: "feeder_\(sel.loadId)_siemens",
                        label: "Feeder \(sel.loadId) — Siemens",
                        typedValue: .text(formatFeederBOM(sel.siemens))
                    ))
                    rows.append(.init(
                        key: "feeder_\(sel.loadId)_abb",
                        label: "Feeder \(sel.loadId) — ABB",
                        typedValue: .text(formatFeederBOM(sel.abb))
                    ))
                }
            }
        }
        return try makeSection(result, moduleId: .m13, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    private static func formatFeederBOM(_ rec: M13BrandSwitchgearRecommendation) -> String {
        let msp = rec.motorStarterProtector?.orderNumber ?? "n/a"
        let cont = rec.contactor.map { "\($0.orderNumber) × \(rec.contactorCount)" } ?? "n/a"
        let rcbo = [rec.rcbo1PN?.orderNumber, rec.rcbo3PN?.orderNumber].compactMap { $0 }.joined(separator: "/")
        return rcbo.isEmpty ? "MSP: \(msp), Contactor: \(cont)" : "MSP: \(msp), Contactor: \(cont), RCBO: \(rcbo)"
    }

    private static func appendSwitchgearRows(
        _ rec: M13BrandSwitchgearRecommendation,
        prefix: String,
        labelPrefix: String,
        into rows: inout [ReportValueRow]
    ) {
        let mspText: String
        if let msp = rec.motorStarterProtector {
            let legacyPart = msp.legacyOrderNumber.map { ", replaces \($0)" } ?? ""
            mspText = String(
                format: "%@ (%.2f–%.2f A%@)",
                msp.orderNumber,
                msp.overloadMin.value(in: .ampere),
                msp.overloadMax.value(in: .ampere),
                legacyPart
            )
        } else {
            mspText = rec.mspNote ?? "N/A"
        }
        rows.append(.init(key: "\(prefix)_msp", label: "\(labelPrefix) MSP", typedValue: .text(mspText)))

        let contText: String
        if let cont = rec.contactor {
            contText = String(
                format: "%@ × %d (%.0f A AC-3)",
                cont.orderNumber,
                rec.contactorCount,
                cont.ratedAC3Current400V.value(in: .ampere)
            )
        } else {
            contText = rec.contactorNote ?? "N/A"
        }
        rows.append(.init(key: "\(prefix)_contactor", label: "\(labelPrefix) Contactor", typedValue: .text(contText)))

        let rcboParts: [String] = [
            rec.rcbo1PN.map { "\($0.typeDesignation) (\($0.orderNumber))" },
            rec.rcbo3PN.map { "\($0.typeDesignation) (\($0.orderNumber))" }
        ].compactMap { $0 }
        let rcboText: String
        if rcboParts.isEmpty {
            rcboText = rec.rcboNote ?? "N/A"
        } else if let note = rec.rcboNote, !note.isEmpty {
            rcboText = rcboParts.joined(separator: "; ") + " — " + note
        } else {
            rcboText = rcboParts.joined(separator: "; ")
        }
        rows.append(.init(key: "\(prefix)_rcbo", label: "\(labelPrefix) RCBO (30 mA, Type A, C)", typedValue: .text(rcboText)))
    }

    // MARK: - M14 Marine Refrigeration

    public static func adaptM14(
        _ result: CalculationResult<M14Output>,
        sectionId: String = "sec-m14",
        title: String = "M14 — Marine Refrigeration (RMRS)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "compliance_status", label: "Class Compliance Status", typedValue: .text(out.classificationComplianceStatus.rawValue)))
            rows.append(.init(key: "inclination_passed", label: "Inclination Check Passed", typedValue: .text(out.inclinationCheckPassed ? "true" : "false")))
            rows.append(.init(key: "seawater_temp", label: "Design Seawater Temp", typedValue: .temperature(out.seawaterCondensingCheck.designSeawaterTemp)))
            rows.append(.init(key: "tube_material", label: "Condenser Tube Material", typedValue: .text(out.seawaterCondensingCheck.tubeMaterial.rawValue)))
            rows.append(.init(key: "standby_compressors", label: "Standby Compressors", typedValue: .text("\(out.redundancyCompliance.availableStandbyCompressors)")))
            rows.append(.init(key: "standby_pumps", label: "Standby Seawater Pumps", typedValue: .text("\(out.redundancyCompliance.availableStandbyPumps)")))
        }
        return try makeSection(result, moduleId: .m14, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - M15 Chillers & Industrial

    public static func adaptM15(
        _ result: CalculationResult<M15Output>,
        sectionId: String = "sec-m15",
        title: String = "M15 — Chillers & Industrial Systems",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "freeze_margin", label: "Freeze Safety Margin (vs Bubble)", typedValue: .temperatureDelta(out.freezeSafetyMargin)))
            rows.append(.init(key: "fluid_mass_flow", label: "Secondary Fluid Mass Flow", typedValue: .massFlow(out.secondaryFluidMassFlow)))
            rows.append(.init(key: "fluid_vol_flow", label: "Secondary Fluid Volume Flow", typedValue: .volumeFlow(out.secondaryFluidVolumeFlow)))
            rows.append(.init(key: "total_dp", label: "Total Loop Pressure Drop", typedValue: .pressureDelta(out.totalLoopPressureDrop)))
            rows.append(.init(key: "pump_hyd_power", label: "Pump Hydraulic Power", typedValue: .mechanicalPower(out.pumpHydraulicPower)))
            if let pEl = out.pumpElectricalPower {
                rows.append(.init(key: "pump_el_power", label: "Pump Electrical Power", typedValue: .electricalPower(pEl)))
            }
            rows.append(.init(key: "total_evap_load", label: "Total Evaporator Load", typedValue: .thermalPower(out.totalEvaporatorLoad)))
            if let seasonal = out.seasonalEfficiency {
                rows.append(.init(key: "seasonal_cop", label: "\(seasonal.standardName) Weighted COP", typedValue: .cop(seasonal.weightedSeasonalCOP)))
            }
        }
        return try makeSection(result, moduleId: .m15, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    // MARK: - Shared Helper

    private static func makeSection<Output: Sendable & Hashable & Codable>(
        _ result: CalculationResult<Output>,
        moduleId: ModuleID,
        sectionId: String,
        title: String,
        runId: String?,
        rows: [ReportValueRow],
        states: [ReportStatePoint] = []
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
            statePoints: states
        )
    }
}
