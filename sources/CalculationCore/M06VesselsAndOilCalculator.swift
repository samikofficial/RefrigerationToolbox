import CoreUnits
import Foundation
import ThermoEngine

/// Strictly typed inputs for `M06` Receiver, Oil Separator & Pressure Vessels (TR TS 032/2013).
public struct M06VesselsInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let systemRefrigerantCharge: Mass
    public let maxDesignTemp: Temperature
    public let designGaugePressureOverride: GaugePressure?
    public let maxFillFraction: Percentage?
    public let evacuatedSystemFraction: Percentage?
    public let selectedReceiverVolume: Volume?
    public let suctionVolumeFlow: VolumeFlow?
    public let dischargeVolumeFlow: VolumeFlow?
    public let compressorNominalOilCharge: Volume?
    public let atmosphericReference: AtmosphericReference

    public init(
        mode: CalculationMode,
        refrigerant: Refrigerant,
        systemRefrigerantCharge: Mass,
        maxDesignTemp: Temperature,
        designGaugePressureOverride: GaugePressure? = nil,
        maxFillFraction: Percentage? = nil,
        evacuatedSystemFraction: Percentage? = nil,
        selectedReceiverVolume: Volume? = nil,
        suctionVolumeFlow: VolumeFlow? = nil,
        dischargeVolumeFlow: VolumeFlow? = nil,
        compressorNominalOilCharge: Volume? = nil,
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.systemRefrigerantCharge = systemRefrigerantCharge
        self.maxDesignTemp = maxDesignTemp
        self.designGaugePressureOverride = designGaugePressureOverride
        self.maxFillFraction = maxFillFraction
        self.evacuatedSystemFraction = evacuatedSystemFraction
        self.selectedReceiverVolume = selectedReceiverVolume
        self.suctionVolumeFlow = suctionVolumeFlow
        self.dischargeVolumeFlow = dischargeVolumeFlow
        self.compressorNominalOilCharge = compressorNominalOilCharge
        self.atmosphericReference = atmosphericReference
    }
}

public struct M06VesselsOutput: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let liquidDensityAtMaxTemp: Density
    public let evacuatedMass: Mass
    public let liquidVolumeAtMaxTemp: Volume
    public let requiredReceiverVolume: Volume
    public let designGaugePressure: GaugePressure
    public let psVProduct: PressureVolumeProduct
    public let trTs032FluidGroup: Int
    public let trTs032PreliminaryNote: String
    public let oilSeparatorSizingNote: String
    public let totalEstimatedOilCharge: Volume?

    public init(
        refrigerant: Refrigerant,
        liquidDensityAtMaxTemp: Density,
        evacuatedMass: Mass,
        liquidVolumeAtMaxTemp: Volume,
        requiredReceiverVolume: Volume,
        designGaugePressure: GaugePressure,
        psVProduct: PressureVolumeProduct,
        trTs032FluidGroup: Int,
        trTs032PreliminaryNote: String,
        oilSeparatorSizingNote: String,
        totalEstimatedOilCharge: Volume?
    ) {
        self.refrigerant = refrigerant
        self.liquidDensityAtMaxTemp = liquidDensityAtMaxTemp
        self.evacuatedMass = evacuatedMass
        self.liquidVolumeAtMaxTemp = liquidVolumeAtMaxTemp
        self.requiredReceiverVolume = requiredReceiverVolume
        self.designGaugePressure = designGaugePressure
        self.psVProduct = psVProduct
        self.trTs032FluidGroup = trTs032FluidGroup
        self.trTs032PreliminaryNote = trTs032PreliminaryNote
        self.oilSeparatorSizingNote = oilSeparatorSizingNote
        self.totalEstimatedOilCharge = totalEstimatedOilCharge
    }
}

/// `M06` Receiver, Oil Separator & Auxiliary Pressure Vessels Calculator.
public enum M06VesselsAndOilCalculator {
    public static func calculate(
        input: M06VesselsInput,
        thermo: any ThermoProvider
    ) -> CalculationResult<M06VesselsOutput> {
        var trace = TraceBuilder(
            moduleId: .m06,
            mode: input.mode,
            thermoBackend: thermo.backendIdentifier
        )

        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)
        trace.addInput("systemRefrigerantCharge", label: "System charge", value: "\(input.systemRefrigerantCharge.value(in: .kilogram)) kg")
        trace.addInput("maxDesignTemp", label: "Max standstill/design temp", value: "\(input.maxDesignTemp.value(in: .celsius)) °C")

        if input.systemRefrigerantCharge.value(in: .kilogram) <= 0.0 {
            trace.addBlocker(
                code: "M06_NON_POSITIVE_CHARGE",
                message: "systemRefrigerantCharge must be > 0 kg.",
                parameter: "systemRefrigerantCharge"
            )
        }

        let resolvedFillMax: Percentage
        if let fill = input.maxFillFraction {
            resolvedFillMax = fill
        } else if input.mode == .fast {
            resolvedFillMax = (try? Percentage(percent: 80.0)) ?? resolvedPctPlaceholder()
            trace.addAssumption(
                parameter: "maxFillFraction",
                value: "80 %",
                justification: "Maximum 80% liquid fill limit at maxDesignTemp against hydrostatic overpressure in Fast Mode.",
                normativeBasis: "01-ten-modules-spec.md §6 / EN 378-2"
            )
        } else {
            resolvedFillMax = (try? Percentage(percent: 80.0)) ?? resolvedPctPlaceholder()
            trace.addBlocker(code: "M06_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit maxFillFraction.", parameter: "maxFillFraction")
        }

        let resolvedEvacFrac: Percentage
        if let evac = input.evacuatedSystemFraction {
            resolvedEvacFrac = evac
        } else if input.mode == .fast {
            resolvedEvacFrac = (try? Percentage(percent: 100.0)) ?? resolvedPctPlaceholder()
            trace.addAssumption(
                parameter: "evacuatedSystemFraction",
                value: "100 %",
                justification: "Receiver sized to accommodate 100% of system refrigerant charge during pump-down/service in Fast Mode.",
                normativeBasis: "01-ten-modules-spec.md §6"
            )
        } else {
            resolvedEvacFrac = (try? Percentage(percent: 100.0)) ?? resolvedPctPlaceholder()
            trace.addBlocker(code: "M06_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit evacuatedSystemFraction.", parameter: "evacuatedSystemFraction")
        }

        if resolvedFillMax.percent <= 0.0 || resolvedFillMax.percent > 85.0 {
            trace.addBlocker(
                code: "M06_INVALID_FILL_LIMIT",
                message: "maxFillFraction (\(resolvedFillMax.percent)%) must lie in (0, 85]% to prevent hydrostatic rupture.",
                parameter: "maxFillFraction"
            )
        }
        if resolvedEvacFrac.percent <= 0.0 {
            trace.addBlocker(
                code: "M06_NON_POSITIVE_EVAC_FRACTION",
                message: "evacuatedSystemFraction must be > 0%.",
                parameter: "evacuatedSystemFraction"
            )
        }
        if input.mode == .detailed && input.designGaugePressureOverride == nil {
            trace.addBlocker(
                code: "M06_MISSING_DETAILED_PARAM",
                message: "Detailed mode requires explicit designGaugePressureOverride (vessel design pressure PS in bar(g)).",
                parameter: "designGaugePressureOverride"
            )
        }
        if let selVol = input.selectedReceiverVolume, selVol.value(in: .liter) <= 0.0 {
            trace.addBlocker(
                code: "M06_NON_POSITIVE_VOLUME",
                message: "selectedReceiverVolume must be > 0 L.",
                parameter: "selectedReceiverVolume"
            )
        }

        if !trace.blockers.isEmpty {
            return trace.build(output: nil)
        }

        do {
            let satLiq = try thermo.stateFromTQ(
                refrigerant: input.refrigerant,
                temperature: input.maxDesignTemp,
                quality: .saturatedLiquid
            )
            let rhoLiq = satLiq.density
            let evacMassKg = input.systemRefrigerantCharge.value(in: .kilogram) * resolvedEvacFrac.fraction
            let evacuatedMass = try Mass.kg(evacMassKg)
            let liqVolM3 = evacMassKg / rhoLiq.value(in: .kgPerCubicMeter)
            let liquidVol = try Volume.cubicMeter(liqVolM3)
            let reqVol = try Volume.cubicMeter(liqVolM3 / resolvedFillMax.fraction)

            if let selVol = input.selectedReceiverVolume, liqVolM3 / selVol.value(in: .cubicMeter) > resolvedFillMax.fraction {
                trace.addBlocker(
                    code: "M06_RECEIVER_OVERFILL",
                    message: "Selected receiver volume (\(selVol.value(in: .liter)) L) exceeds \(resolvedFillMax.percent)% fill limit (requires >= \(reqVol.value(in: .liter)) L at \(input.maxDesignTemp.value(in: .celsius)) °C).",
                    parameter: "selectedReceiverVolume"
                )
                return trace.build(output: nil)
            }

            // Design gauge pressure PS (bubblePoint equilibrium vapor pressure at maxDesignTemp when unoverridden in Fast Mode)
            let designPS: GaugePressure
            if let overridePS = input.designGaugePressureOverride {
                designPS = overridePS
            } else {
                let satAtMax = try thermo.saturationPressures(
                    refrigerant: input.refrigerant,
                    at: input.maxDesignTemp,
                    reference: .bubblePoint
                )
                designPS = satAtMax.pressure.gauge(relativeTo: input.atmosphericReference)
                trace.addAssumption(
                    parameter: "designGaugePressure",
                    value: "\(designPS.value(in: .bar)) bar(g) (bubblePoint at \(input.maxDesignTemp.value(in: .celsius)) °C)",
                    justification: "Fast Mode sets vessel design pressure PS from saturated liquid (bubblePoint, Q=0) vapor pressure at maxDesignTemp.",
                    normativeBasis: "01-ten-modules-spec.md §6 / EN 378-2"
                )
            }

            guard designPS.value(in: .bar) > 0.0 else {
                trace.addBlocker(
                    code: "M06_NON_POSITIVE_DESIGN_PS",
                    message: "Design gauge pressure PS (\(designPS.value(in: .bar)) bar(g)) must be > 0 bar(g).",
                    parameter: "designGaugePressureOverride"
                )
                return trace.build(output: nil)
            }

            let evalVolume = input.selectedReceiverVolume ?? reqVol
            let psv = designPS * evalVolume

            // TR TS 032/2013 working medium group: Group 1 (hazardous/flammable/toxic: A2L, A3, B2L), Group 2 (A1)
            let fluidGroup = input.refrigerant.ashraeSafetyClass == .a1 ? 2 : 1
            let trNote = "TR TS 032/2013 Group \(fluidGroup) (\(input.refrigerant.ashraeSafetyClass.rawValue)): PS=\(designPS.value(in: .bar)) bar(g), V=\(evalVolume.value(in: .liter)) L, PS·V=\(psv.value(in: .barGaugeLiter)) bar(g)·L (\(psv.value(in: .megapascalCubicMeter)) MPa·m³). Verify final vessel category against manufacturer passport."
            trace.addSource(
                SourceCitation(
                    sourceId: "rf-tr-ts-032-2013",
                    documentCode: "ТР ТС 032/2013 / ГОСТ EN 378-2",
                    sectionOrPage: "01-ten-modules-spec.md §6"
                )
            )

            if !input.refrigerant.isCopperCompatible {
                trace.addWarning(
                    code: "M06_R717_STEEL_VESSEL",
                    message: "R717 requires steel pressure vessels and steel valves/fittings (no copper/brass)."
                )
            }

            let oilSepNote: String
            if let vDisch = input.dischargeVolumeFlow {
                oilSepNote = "Size discharge oil separator for actual discharge volume flow \(vDisch.value(in: .cubicMetersPerHour)) m³/h at max pressure drop <= 0.1..0.2 bar."
            } else {
                oilSepNote = "Discharge volume flow not supplied; provide M01/M03 discharge volume flow for oil separator sizing."
            }

            trace.addStep(
                id: "M06_RECEIVER_TR_TS_032",
                description: "Receiver volume at max design temperature and TR TS 032/2013 PS·V product",
                equation: "V_req = m_evac / (rho_liq(T_max) * fill_max); PS·V = P_gauge * V",
                result: "V_req=\(reqVol.value(in: .liter)) L, PS=\(designPS.value(in: .bar)) bar(g), PS·V=\(psv.value(in: .barGaugeLiter)) bar(g)·L"
            )

            return trace.build(
                output: M06VesselsOutput(
                    refrigerant: input.refrigerant,
                    liquidDensityAtMaxTemp: rhoLiq,
                    evacuatedMass: evacuatedMass,
                    liquidVolumeAtMaxTemp: liquidVol,
                    requiredReceiverVolume: reqVol,
                    designGaugePressure: designPS,
                    psVProduct: psv,
                    trTs032FluidGroup: fluidGroup,
                    trTs032PreliminaryNote: trNote,
                    oilSeparatorSizingNote: oilSepNote,
                    totalEstimatedOilCharge: input.compressorNominalOilCharge
                )
            )
        } catch let thermoErr as ThermoError {
            trace.addBlocker(code: "M06_THERMO_ERROR", message: thermoErr.localizedDescription)
            return trace.build(output: nil)
        } catch {
            trace.addBlocker(code: "M06_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }

    private static func resolvedPctPlaceholder() -> Percentage {
        do { return try Percentage(percent: 80.0) } catch { preconditionFailure("\(error)") }
    }
}
