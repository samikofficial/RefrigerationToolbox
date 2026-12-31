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

    public static func adaptMoistureCondensation(
        _ result: CalculationResult<MoistureCondensationOutput>,
        sectionId: String = "sec-diag-condensation",
        title: String = "Diagnostics — Moisture Condensation Margin",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "t_dew", label: "Dew Point Temp", typedValue: .temperature(out.dewPointTemp)))
            rows.append(.init(key: "t_surface", label: "Surface Temp", typedValue: .temperature(out.surfaceTemp)))
            rows.append(.init(key: "margin", label: "Margin Above Dew Point", typedValue: .temperatureDelta(out.marginAboveDewPoint)))
            rows.append(.init(key: "is_condensing", label: "Condensation Risk", typedValue: .text(out.isCondensing ? "true" : "false")))
            rows.append(.init(key: "is_frosting", label: "Frost Risk", typedValue: .text(out.isFrosting ? "true" : "false")))
        }
        return try makeSection(result, moduleId: .m02, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptHeatRecovery(
        _ result: CalculationResult<HeatRecoveryOutput>,
        sectionId: String = "sec-diag-heat-recovery",
        title: String = "Diagnostics — Desuperheater / Condenser Heat Recovery",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "q_recovered", label: "Recovered Thermal Power", typedValue: .thermalPower(out.recoveredThermalPower)))
            rows.append(.init(key: "q_available", label: "Available Refrigerant Heat", typedValue: .thermalPower(out.availableRefrigerantHeat)))
            rows.append(.init(key: "m_water", label: "Water Mass Flow", typedValue: .massFlow(out.waterMassFlow)))
            rows.append(.init(key: "dt_water", label: "Water Temp Rise", typedValue: .temperatureDelta(out.waterTempRise)))
            rows.append(.init(key: "hot_end_approach", label: "Hot-End Approach", typedValue: .temperatureDelta(out.hotEndApproach)))
        }
        return try makeSection(result, moduleId: .m04, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptLiquidLineFlashGas(
        _ result: CalculationResult<LiquidLineFlashGasOutput>,
        sectionId: String = "sec-diag-flash-gas",
        title: String = "Diagnostics — Liquid-Line Flash Gas Check",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(out.refrigerant.rawValue)))
            rows.append(.init(key: "dp_friction", label: "Friction Pressure Drop", typedValue: .pressureDelta(out.frictionPressureDrop)))
            rows.append(.init(key: "dp_static", label: "Static Head Pressure Drop", typedValue: .pressureDelta(out.staticHeadPressureDrop)))
            rows.append(.init(key: "p_valve", label: "Valve Inlet Pressure", typedValue: .pressure(.absolute(out.valveInletPressure))))
            rows.append(.init(key: "t_bubble_valve", label: "Bubble Temp at Valve", typedValue: .temperature(out.bubbleTempAtValve)))
            rows.append(.init(key: "t_liquid_valve", label: "Liquid Temp at Valve", typedValue: .temperature(out.liquidTempAtValve)))
            rows.append(.init(key: "subcooling_margin", label: "Subcooling Margin", typedValue: .temperatureDelta(out.subcoolingMarginAtValve)))
            rows.append(.init(key: "has_flash_gas", label: "Flash Gas Detected", typedValue: .text(out.hasFlashGas ? "true" : "false")))
        }
        return try makeSection(result, moduleId: .m05, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptOilReturnVelocity(
        _ result: CalculationResult<OilReturnVelocityOutput>,
        sectionId: String = "sec-diag-oil-return",
        title: String = "Diagnostics — Suction Oil-Return Velocity",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "orientation", label: "Orientation", typedValue: .text(out.orientation.rawValue)))
            rows.append(.init(key: "area", label: "Cross-Section Area", typedValue: .area(out.crossSectionArea)))
            rows.append(.init(key: "velocity", label: "Vapor Velocity", typedValue: .velocity(out.vaporVelocity)))
            rows.append(.init(key: "min_velocity", label: "Min Required Velocity", typedValue: .velocity(out.minRequiredVelocity)))
            rows.append(.init(key: "meets_criterion", label: "Meets Oil Return Criterion", typedValue: .text(out.meetsOilReturnCriterion ? "true" : "false")))
            if let exceeds = out.exceedsMaxVelocity {
                rows.append(.init(key: "exceeds_max", label: "Exceeds Max Velocity", typedValue: .text(exceeds ? "true" : "false")))
            }
        }
        return try makeSection(result, moduleId: .m05, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptCompressorPowerDerating(
        _ result: CalculationResult<CompressorPowerDeratingOutput>,
        sectionId: String = "sec-diag-power-derating",
        title: String = "Diagnostics — Compressor VFD & Altitude Derating",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "frequency_ratio", label: "Frequency Ratio", typedValue: .ratio(out.frequencyRatio)))
            rows.append(.init(key: "scaled_power", label: "Frequency-Scaled Power", typedValue: .electricalPower(out.frequencyScaledPower)))
            rows.append(.init(key: "site_pressure", label: "Site Atmospheric Pressure", typedValue: .pressure(.absolute(out.siteAtmosphericPressure))))
            rows.append(.init(key: "air_density_ratio", label: "Air Density Ratio", typedValue: .ratio(out.airDensityRatio)))
            rows.append(.init(key: "derating_factor", label: "Cooling Derating Factor", typedValue: .ratio(out.altitudeCoolingDeratingFactor)))
            rows.append(.init(key: "derated_limit", label: "Derated Motor Power Limit", typedValue: .electricalPower(out.deratedMotorPowerLimit)))
            rows.append(.init(key: "within_limit", label: "Within Derated Limit", typedValue: .text(out.isWithinDeratedMotorLimit ? "true" : "false")))
        }
        return try makeSection(result, moduleId: .m03, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptCoolingTowerApproach(
        _ result: CalculationResult<CoolingTowerOutput>,
        sectionId: String = "sec-diag-cooling-tower",
        title: String = "Diagnostics — Cooling Tower Range & Approach",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "t_wet_bulb", label: "Ambient Wet-Bulb Temp", typedValue: .temperature(out.ambientWetBulbTemp)))
            rows.append(.init(key: "range", label: "Cooling Range", typedValue: .temperatureDelta(out.coolingRange)))
            rows.append(.init(key: "approach", label: "Approach to Wet-Bulb", typedValue: .temperatureDelta(out.approach)))
            rows.append(.init(key: "heat_rejection", label: "Heat Rejection", typedValue: .thermalPower(out.heatRejection)))
        }
        return try makeSection(result, moduleId: .m04, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptColdRoomPullDownTime(
        _ result: CalculationResult<ColdRoomPullDownOutput>,
        sectionId: String = "sec-diag-pulldown",
        title: String = "Diagnostics — Cold-Room Product Pull-Down Time",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "net_cooling_power", label: "Net Cooling Power", typedValue: .thermalPower(out.netCoolingPower)))
            rows.append(.init(key: "specific_energy", label: "Specific Sensible Energy", typedValue: .enthalpy(out.specificSensibleEnergy)))
            rows.append(.init(key: "temp_drop", label: "Temperature Drop", typedValue: .temperatureDelta(out.temperatureDrop)))
            rows.append(.init(key: "pulldown_duration", label: "Pull-Down Duration", typedValue: .timeDuration(out.pullDownDuration)))
        }
        return try makeSection(result, moduleId: .m02, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptPressureReliefValveSizing(
        _ result: CalculationResult<PressureReliefValveSizingOutput>,
        sectionId: String = "sec-diag-prv-sizing",
        title: String = "Diagnostics — PRV Discharge Capacity (EN 13136 / ASHRAE 15)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "refrigerant", label: "Refrigerant", typedValue: .text(out.refrigerant.rawValue)))
            rows.append(.init(key: "area_dl", label: "Projected Area (D × L)", typedValue: .area(out.projectedAreaDL)))
            rows.append(.init(key: "ext_cyl_area", label: "External Cylindrical Area", typedValue: .area(out.externalCylindricalArea)))
            rows.append(.init(key: "min_mass_flow", label: "Minimum Required Mass Flow", typedValue: .massFlow(out.minimumRequiredMassFlow)))
        }
        return try makeSection(result, moduleId: .m06, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptEvaporatorValveSizing(
        _ result: CalculationResult<EvaporatorValveSizingOutput>,
        sectionId: String = "sec-diag-txv-kv",
        title: String = "Diagnostics — TXV / EEV Orifice Kv (IEC 60534-2-1)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "pressure_drop", label: "Pressure Drop ΔP", typedValue: .pressureDelta(out.pressureDrop)))
            rows.append(.init(key: "volumetric_flow", label: "Liquid Volumetric Flow", typedValue: .volumeFlow(out.volumetricFlow)))
            rows.append(.init(key: "kv", label: "Flow Coefficient Kv", typedValue: .flowCoefficient(try FlowCoefficient(value: out.kv.rawValue, unit: .kv))))
        }
        return try makeSection(result, moduleId: .m05, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptPumpHydraulicPower(
        _ result: CalculationResult<PumpHydraulicPowerOutput>,
        sectionId: String = "sec-diag-pump-power",
        title: String = "Diagnostics — Secondary-Loop Pump Power (ISO 9906)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "hydraulic_power", label: "Hydraulic Power", typedValue: .mechanicalPower(out.hydraulicPower)))
            rows.append(.init(key: "shaft_power", label: "Shaft Power", typedValue: .mechanicalPower(out.shaftPower)))
            rows.append(.init(key: "electrical_power", label: "Electrical Input Power", typedValue: .electricalPower(out.electricalPower)))
            rows.append(.init(key: "overall_efficiency", label: "Overall Pump-Motor Efficiency", typedValue: .percentage(out.overallEfficiency)))
        }
        return try makeSection(result, moduleId: .m09, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptSubcoolerEffectiveness(
        _ result: CalculationResult<SubcoolerEffectivenessOutput>,
        sectionId: String = "sec-diag-subcooler",
        title: String = "Diagnostics — Subcooler / SLHX Effectiveness",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "effectiveness", label: "Effectiveness ε", typedValue: .percentage(out.effectiveness)))
            rows.append(.init(key: "subcooling_duty", label: "Subcooling Duty Q_sub", typedValue: .thermalPower(out.subcoolingDuty)))
            rows.append(.init(key: "hot_temp_drop", label: "Liquid Temp Drop ΔT_h", typedValue: .temperatureDelta(out.hotTempDrop)))
            rows.append(.init(key: "cold_end_approach", label: "Cold-End Approach", typedValue: .temperatureDelta(out.coldEndApproach)))
        }
        return try makeSection(result, moduleId: .m04, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptThermalExpansionVolume(
        _ result: CalculationResult<ThermalExpansionOutput>,
        sectionId: String = "sec-diag-expansion-vessel",
        title: String = "Diagnostics — Closed-Loop Expansion Vessel (EN 12828 / DIN 4807)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "expansion_volume", label: "Expansion Volume V_exp", typedValue: .volume(out.expansionVolume)))
            rows.append(.init(key: "relative_expansion", label: "Relative Expansion Fraction", typedValue: .ratio(out.relativeExpansionFraction)))
            rows.append(.init(key: "acceptance_factor", label: "Acceptance Factor", typedValue: .ratio(out.acceptanceFactor)))
            rows.append(.init(key: "min_vessel_volume", label: "Minimum Vessel Volume V_min", typedValue: .volume(out.minimumVesselVolume)))
        }
        return try makeSection(result, moduleId: .m06, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptPipeHeatGain(
        _ result: CalculationResult<PipeHeatGainOutput>,
        sectionId: String = "sec-diag-pipe-heat-gain",
        title: String = "Diagnostics — Insulated Pipe Heat Gain (ISO 12241)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "insulation_thickness", label: "Insulation Thickness", typedValue: .length(out.insulationThickness)))
            rows.append(.init(key: "total_heat_gain", label: "Total Heat Gain", typedValue: .thermalPower(out.totalHeatGain)))
            rows.append(.init(key: "heat_gain_per_m", label: "Heat Gain per Meter", typedValue: .thermalPower(out.heatGainPerMeter)))
            rows.append(.init(key: "outer_surface_temp", label: "Outer Surface Temp", typedValue: .temperature(out.outerSurfaceTemp)))
        }
        return try makeSection(result, moduleId: .m05, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptVentilationCoolingLoad(
        _ result: CalculationResult<VentilationCoolingLoadOutput>,
        sectionId: String = "sec-diag-ventilation-load",
        title: String = "Diagnostics — Ventilation & Infiltration Load (ASHRAE Ch. 18)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "dry_air_mass_flow", label: "Dry Air Mass Flow", typedValue: .massFlow(out.dryAirMassFlow)))
            rows.append(.init(key: "total_load", label: "Total Cooling Load", typedValue: .thermalPower(out.totalLoad)))
            rows.append(.init(key: "sensible_load", label: "Sensible Load", typedValue: .thermalPower(out.sensibleLoad)))
            rows.append(.init(key: "latent_load", label: "Latent Load", typedValue: .thermalPower(out.latentLoad)))
            rows.append(.init(key: "outdoor_enthalpy", label: "Outdoor Enthalpy", typedValue: .enthalpy(out.outdoorEnthalpy)))
            rows.append(.init(key: "room_enthalpy", label: "Room Enthalpy", typedValue: .enthalpy(out.roomEnthalpy)))
        }
        return try makeSection(result, moduleId: .m02, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptCoolingWaterBlowdown(
        _ result: CalculationResult<CoolingWaterBlowdownOutput>,
        sectionId: String = "sec-diag-cw-blowdown",
        title: String = "Diagnostics — Cooling Tower Water Balance (ASHRAE Ch. 40)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "evaporation_rate", label: "Evaporation Rate", typedValue: .massFlow(out.evaporationRate)))
            rows.append(.init(key: "blowdown_rate", label: "Blowdown Rate", typedValue: .massFlow(out.blowdownRate)))
            rows.append(.init(key: "drift_loss_rate", label: "Drift Loss Rate", typedValue: .massFlow(out.driftLossRate)))
            rows.append(.init(key: "makeup_water_rate", label: "Make-Up Water Rate", typedValue: .massFlow(out.makeupWaterRate)))
        }
        return try makeSection(result, moduleId: .m04, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptCoolingLoadDiversity(
        _ result: CalculationResult<CoolingLoadDiversityOutput>,
        sectionId: String = "sec-diag-load-diversity",
        title: String = "Diagnostics — Multi-Room Load Diversity (ASHRAE Ch. 16)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "sum_peak_loads", label: "Sum of Peak Loads", typedValue: .thermalPower(out.sumOfPeakLoads)))
            rows.append(.init(key: "diversity_factor", label: "Diversity Factor", typedValue: .ratio(out.diversityFactor)))
            rows.append(.init(key: "simultaneous_load", label: "Simultaneous Design Load", typedValue: .thermalPower(out.simultaneousDesignLoad)))
            rows.append(.init(key: "diversity_savings", label: "Peak Diversity Savings", typedValue: .thermalPower(out.peakDiversitySavings)))
            rows.append(.init(key: "peak_room", label: "Peak Load Room", typedValue: .text(out.peakRoom.roomName)))
        }
        return try makeSection(result, moduleId: .m02, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptInsulationThickness(
        _ result: CalculationResult<InsulationThicknessOutput>,
        sectionId: String = "sec-diag-insulation",
        title: String = "Diagnostics — Anti-Condensation Insulation Thickness (ISO 12241)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "dew_point_temp", label: "Dew Point Temp", typedValue: .temperature(out.dewPointTemp)))
            rows.append(.init(key: "min_thickness", label: "Minimum Insulation Thickness", typedValue: .length(out.minimumThickness)))
            rows.append(.init(key: "req_thermal_resistance", label: "Required Thermal Resistance", typedValue: .thermalResistance(out.requiredThermalResistance)))
            rows.append(.init(key: "overall_u", label: "Overall U at Min Thickness", typedValue: .heatTransferCoeff(out.overallHeatTransferCoeffAtMinThickness)))
        }
        return try makeSection(result, moduleId: .m02, sectionId: sectionId, title: title, runId: runId, rows: rows)
    }

    public static func adaptCondenserFoulingImpact(
        _ result: CalculationResult<CondenserFoulingImpactOutput>,
        sectionId: String = "sec-diag-condenser-fouling",
        title: String = "Diagnostics — Condenser Fouling Impact (TEMA / AHRI 450)",
        runId: String? = nil
    ) throws -> ReportSourceSection {
        var rows: [ReportValueRow] = []
        if result.status != .blocked, let out = result.output {
            rows.append(.init(key: "clean_u", label: "Clean Overall U", typedValue: .heatTransferCoeff(out.cleanOverallU)))
            rows.append(.init(key: "fouled_u", label: "Fouled Overall U", typedValue: .heatTransferCoeff(out.fouledOverallU)))
            rows.append(.init(key: "clean_lmtd", label: "Clean LMTD", typedValue: .temperatureDelta(out.cleanLMTD)))
            rows.append(.init(key: "fouled_lmtd", label: "Fouled LMTD", typedValue: .temperatureDelta(out.fouledLMTD)))
            rows.append(.init(key: "condensing_temp_rise", label: "Condensing Temp Rise ΔT_c", typedValue: .temperatureDelta(out.condensingTempRise)))
            rows.append(.init(key: "capacity_factor", label: "Capacity Factor", typedValue: .ratio(out.capacityFactor)))
            rows.append(.init(key: "power_penalty_pct", label: "Power Penalty", typedValue: .percentage(out.powerPenaltyPercent)))
            rows.append(.init(key: "additional_power", label: "Additional Compressor Power", typedValue: .electricalPower(out.additionalCompressorPower)))
            rows.append(.init(key: "fouled_power", label: "Fouled Compressor Power", typedValue: .electricalPower(out.fouledCompressorPower)))
        }
        return try makeSection(result, moduleId: .m04, sectionId: sectionId, title: title, runId: runId, rows: rows)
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
