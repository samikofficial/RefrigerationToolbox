import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Input & Output Types

public enum M13PhaseCount: String, Sendable, Hashable, Codable {
    case singlePhase = "1ph"
    case threePhase = "3ph"
}

public enum M13CompressorSeriesFamily: String, Sendable, Hashable, Codable {
    case ecoline = "ECOLINE"
    case screwHS = "HS"
    case screwCS = "CS"
    case screwCSH = "CSH"
    case other = "other"
}

public enum M13StartingMethod: Sendable, Hashable, Codable {
    case directOnLine
    case partWinding50_50(lraFraction: Percentage? = nil)
    case partWinding60_40(lraFraction: Percentage? = nil)
    case starDelta
    case softStarter(currentLimitMultiple: DimensionlessRatio)
    case externalVFD(
        minHz: Frequency,
        maxHz: Frequency,
        seriesMinHz: Frequency? = nil,
        seriesMaxHz: Frequency? = nil
    )
}

public struct M13SupplySpec: Sendable, Hashable, Codable {
    public let phaseCount: M13PhaseCount
    public let motorNominalVoltage: Voltage
    public let gridVoltage: Voltage
    public let supplyFrequency: Frequency
    public let powerFactor: PowerFactor?

    public init(
        phaseCount: M13PhaseCount,
        motorNominalVoltage: Voltage,
        gridVoltage: Voltage,
        supplyFrequency: Frequency,
        powerFactor: PowerFactor? = nil
    ) {
        self.phaseCount = phaseCount
        self.motorNominalVoltage = motorNominalVoltage
        self.gridVoltage = gridVoltage
        self.supplyFrequency = supplyFrequency
        self.powerFactor = powerFactor
    }
}

public enum M13LoadCategory: String, Sendable, Hashable, Codable {
    case compressor
    case condenserFan
    case evaporatorFan
    case pump
    case defrostHeater
}

public struct M13ElectricalLoadItem: Sendable, Hashable, Codable {
    public let id: String
    public let category: M13LoadCategory
    public let electricalPower: ElectricalPower?
    public let maxOperatingCurrentMRA: ElectricCurrent?
    public let lockedRotorCurrentLRA: ElectricCurrent?
    public let powerFactor: PowerFactor?
    public let startingMethod: M13StartingMethod
    public let seriesFamily: M13CompressorSeriesFamily?
    public let hasMechanicalCR: Bool
    public let hasSlideValveCR: Bool
    public let hasCMSW01: Bool
    public let isTandem: Bool

    public init(
        id: String,
        category: M13LoadCategory,
        electricalPower: ElectricalPower? = nil,
        maxOperatingCurrentMRA: ElectricCurrent? = nil,
        lockedRotorCurrentLRA: ElectricCurrent? = nil,
        powerFactor: PowerFactor? = nil,
        startingMethod: M13StartingMethod = .directOnLine,
        seriesFamily: M13CompressorSeriesFamily? = nil,
        hasMechanicalCR: Bool = false,
        hasSlideValveCR: Bool = false,
        hasCMSW01: Bool = false,
        isTandem: Bool = false
    ) {
        self.id = id
        self.category = category
        self.electricalPower = electricalPower
        self.maxOperatingCurrentMRA = maxOperatingCurrentMRA
        self.lockedRotorCurrentLRA = lockedRotorCurrentLRA
        self.powerFactor = powerFactor
        self.startingMethod = startingMethod
        self.seriesFamily = seriesFamily
        self.hasMechanicalCR = hasMechanicalCR
        self.hasSlideValveCR = hasSlideValveCR
        self.hasCMSW01 = hasCMSW01
        self.isTandem = isTandem
    }
}

public enum M13ConductorMaterial: String, Sendable, Hashable, Codable {
    case copper
    case aluminum
}

public struct M13VerifiedConductorRow: Sendable, Hashable, Codable {
    public let crossSection: Area
    public let material: M13ConductorMaterial
    public let maxAmpacity: ElectricCurrent
    public let resistivity: ElectricalResistivity
    public let sourceCitation: SourceCitation

    public init(
        crossSection: Area,
        material: M13ConductorMaterial,
        maxAmpacity: ElectricCurrent,
        resistivity: ElectricalResistivity,
        sourceCitation: SourceCitation
    ) {
        self.crossSection = crossSection
        self.material = material
        self.maxAmpacity = maxAmpacity
        self.resistivity = resistivity
        self.sourceCitation = sourceCitation
    }
}

public struct M13CableSizingSpec: Sendable, Hashable, Codable {
    public let lineLength: Length
    public let material: M13ConductorMaterial
    public let maxAllowedVoltageDrop: Percentage?
    public let ambientTemp: Temperature?
    public let tempCorrectionFactor: DimensionlessRatio?
    public let verifiedConductorTable: [M13VerifiedConductorRow]

    public init(
        lineLength: Length,
        material: M13ConductorMaterial,
        maxAllowedVoltageDrop: Percentage? = nil,
        ambientTemp: Temperature? = nil,
        tempCorrectionFactor: DimensionlessRatio? = nil,
        verifiedConductorTable: [M13VerifiedConductorRow]
    ) {
        self.lineLength = lineLength
        self.material = material
        self.maxAllowedVoltageDrop = maxAllowedVoltageDrop
        self.ambientTemp = ambientTemp
        self.tempCorrectionFactor = tempCorrectionFactor
        self.verifiedConductorTable = verifiedConductorTable
    }
}

public enum M13OilPumpType: String, Sendable, Hashable, Codable {
    case centrifugal
    case gearPumpWithDeltaPII = "gear_pump_delta_p_ii"
}

public struct M13AutomationPressureSpec: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let tempReference: TemperatureReference
    public let compressorMaxLP: GaugePressure
    public let compressorMaxHP: GaugePressure
    public let vesselPS: GaugePressure?
    public let proposedHPCutout: GaugePressure?
    public let proposedLPCutout: GaugePressure?
    public let oilPumpType: M13OilPumpType
    public let atmosphericReference: AtmosphericReference
    public let compressorSeriesFamily: M13CompressorSeriesFamily?

    public init(
        refrigerant: Refrigerant,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        tempReference: TemperatureReference = .dewPoint,
        compressorMaxLP: GaugePressure,
        compressorMaxHP: GaugePressure,
        vesselPS: GaugePressure? = nil,
        proposedHPCutout: GaugePressure? = nil,
        proposedLPCutout: GaugePressure? = nil,
        oilPumpType: M13OilPumpType = .centrifugal,
        atmosphericReference: AtmosphericReference = .standardSeaLevel,
        compressorSeriesFamily: M13CompressorSeriesFamily? = nil
    ) {
        self.refrigerant = refrigerant
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.tempReference = tempReference
        self.compressorMaxLP = compressorMaxLP
        self.compressorMaxHP = compressorMaxHP
        self.vesselPS = vesselPS
        self.proposedHPCutout = proposedHPCutout
        self.proposedLPCutout = proposedLPCutout
        self.oilPumpType = oilPumpType
        self.atmosphericReference = atmosphericReference
        self.compressorSeriesFamily = compressorSeriesFamily
    }
}

public struct M13Input: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let supply: M13SupplySpec
    public let loads: [M13ElectricalLoadItem]
    public let cableSizing: M13CableSizingSpec?
    public let automationPressure: M13AutomationPressureSpec?

    public init(
        mode: CalculationMode,
        supply: M13SupplySpec,
        loads: [M13ElectricalLoadItem],
        cableSizing: M13CableSizingSpec? = nil,
        automationPressure: M13AutomationPressureSpec? = nil
    ) {
        self.mode = mode
        self.supply = supply
        self.loads = loads
        self.cableSizing = cableSizing
        self.automationPressure = automationPressure
    }
}

public struct M13LoadElectricalResult: Sendable, Hashable, Codable {
    public let id: String
    public let runningCurrent: ElectricCurrent
    public let voltageScaledLRA: ElectricCurrent?
    public let effectiveStartingCurrent: ElectricCurrent
    public let requiredContactorAC3Current: ElectricCurrent
    public let requiredContactorCount: Int

    public init(
        id: String,
        runningCurrent: ElectricCurrent,
        voltageScaledLRA: ElectricCurrent?,
        effectiveStartingCurrent: ElectricCurrent,
        requiredContactorAC3Current: ElectricCurrent,
        requiredContactorCount: Int
    ) {
        self.id = id
        self.runningCurrent = runningCurrent
        self.voltageScaledLRA = voltageScaledLRA
        self.effectiveStartingCurrent = effectiveStartingCurrent
        self.requiredContactorAC3Current = requiredContactorAC3Current
        self.requiredContactorCount = requiredContactorCount
    }
}

public struct M13CableResult: Sendable, Hashable, Codable {
    public let selectedCrossSection: Area
    public let deratedAmpacity: ElectricCurrent
    public let voltageDrop: Voltage
    public let voltageDropPercent: Percentage
    public let sourceCitation: SourceCitation

    public init(
        selectedCrossSection: Area,
        deratedAmpacity: ElectricCurrent,
        voltageDrop: Voltage,
        voltageDropPercent: Percentage,
        sourceCitation: SourceCitation
    ) {
        self.selectedCrossSection = selectedCrossSection
        self.deratedAmpacity = deratedAmpacity
        self.voltageDrop = voltageDrop
        self.voltageDropPercent = voltageDropPercent
        self.sourceCitation = sourceCitation
    }
}

public struct M13PressureSwitchSetpoints: Sendable, Hashable, Codable {
    public let operatingEvapPressure: GaugePressure
    public let operatingCondPressure: GaugePressure
    public let hpCutoutMaxAllowed: GaugePressure
    public let lpSafetyMinimum: GaugePressure
    public let protectionModules: [String]

    public init(
        operatingEvapPressure: GaugePressure,
        operatingCondPressure: GaugePressure,
        hpCutoutMaxAllowed: GaugePressure,
        lpSafetyMinimum: GaugePressure,
        protectionModules: [String]
    ) {
        self.operatingEvapPressure = operatingEvapPressure
        self.operatingCondPressure = operatingCondPressure
        self.hpCutoutMaxAllowed = hpCutoutMaxAllowed
        self.lpSafetyMinimum = lpSafetyMinimum
        self.protectionModules = protectionModules
    }
}

public struct M13Output: Sendable, Hashable, Codable {
    public let loadEvaluations: [M13LoadElectricalResult]
    public let totalRunningCurrent: ElectricCurrent
    public let totalElectricalPower: ElectricalPower
    public let peakInrushCurrent: ElectricCurrent
    public let cableResult: M13CableResult?
    public let pressureSetpoints: M13PressureSwitchSetpoints?
    public let switchgearSelection: M13SwitchgearSelection?
    public let loadSwitchgearSelections: [M13SwitchgearSelection]

    public init(
        loadEvaluations: [M13LoadElectricalResult],
        totalRunningCurrent: ElectricCurrent,
        totalElectricalPower: ElectricalPower,
        peakInrushCurrent: ElectricCurrent,
        cableResult: M13CableResult? = nil,
        pressureSetpoints: M13PressureSwitchSetpoints? = nil,
        switchgearSelection: M13SwitchgearSelection? = nil,
        loadSwitchgearSelections: [M13SwitchgearSelection] = []
    ) {
        self.loadEvaluations = loadEvaluations
        self.totalRunningCurrent = totalRunningCurrent
        self.totalElectricalPower = totalElectricalPower
        self.peakInrushCurrent = peakInrushCurrent
        self.cableResult = cableResult
        self.pressureSetpoints = pressureSetpoints
        self.switchgearSelection = switchgearSelection
        self.loadSwitchgearSelections = loadSwitchgearSelections
    }
}

// MARK: - Calculator

/// `M13`: Electrical Drives, BITZER Starting/VFD Interlocks, PUE-7 Cable Sizing & Pressure/Protection Setpoints.
public struct M13ElectricalAndAutomationCalculator: Sendable {
    public init() {}

    public func calculate(
        input: M13Input,
        thermo: ThermoProvider? = nil
    ) -> CalculationResult<M13Output> {
        var trace = TraceBuilder(moduleId: .m13, mode: input.mode, thermoBackend: thermo?.backendIdentifier)
        trace.addSource(
            SourceCitation(
                sourceId: "bitzer-kp-101-rus-p6",
                documentCode: "BITZER KP-101-2-RUS / SP-100-6-EN",
                sectionOrPage: "p.6 Amp.4 LRA factor & PW 60% MRA"
            )
        )

        guard !input.loads.isEmpty else {
            trace.addBlocker(code: "M13_NO_LOADS", message: "At least one electrical load item is required.", parameter: "loads")
            return trace.build(output: nil)
        }

        let uNominal = input.supply.motorNominalVoltage.value(in: .volt)
        let uGrid = input.supply.gridVoltage.value(in: .volt)
        trace.addInput("gridVoltage", label: "Grid Voltage", value: String(format: "%.1f V", uGrid))
        trace.addInput("motorNominalVoltage", label: "Motor Nominal Voltage", value: String(format: "%.1f V", uNominal))

        // Voltage tolerance check: ±10%
        let voltageRatio = uGrid / uNominal
        if abs(voltageRatio - 1.0) > 0.10 + 1e-9 {
            trace.addBlocker(
                code: "M13_VOLTAGE_OUT_OF_TOLERANCE",
                message: String(format: "Grid voltage (%.1f V) deviates more than ±10%% from motor nominal voltage (%.1f V).", uGrid, uNominal),
                parameter: "gridVoltage"
            )
            return trace.build(output: nil)
        }

        let phaseFactor: Double = (input.supply.phaseCount == .threePhase) ? sqrt(3.0) : 1.0

        var loadResults: [M13LoadElectricalResult] = []
        var totalRunningA = 0.0
        var totalPowerW = 0.0
        var maxInrushDeltaA = 0.0
        var weightedCosPhiSum = 0.0

        for load in input.loads {
            let loadCosPhi = load.powerFactor ?? input.supply.powerFactor
            let runningA: Double
            let loadPowerW: Double
            let loadPfVal: Double

            if let mra = load.maxOperatingCurrentMRA {
                // MRA is NEVER derated downward at lower voltage (BITZER KP-101-2-RUS p.6 Footnote 4).
                let mraA = mra.value(in: .ampere)
                if let pEl = load.electricalPower {
                    guard let pf = loadCosPhi else {
                        trace.addBlocker(
                            code: "M13_MISSING_POWER_FACTOR",
                            message: "PowerFactor (cos φ) is required to evaluate current from ElectricalPower for load '\(load.id)'.",
                            parameter: "powerFactor"
                        )
                        return trace.build(output: nil)
                    }
                    let flaA = pEl.value(in: .watt) / (phaseFactor * uGrid * pf.rawValue)
                    runningA = max(mraA, flaA)
                    loadPowerW = pEl.value(in: .watt)
                    loadPfVal = pf.rawValue
                } else {
                    runningA = mraA
                    loadPfVal = loadCosPhi?.rawValue ?? 1.0
                    loadPowerW = phaseFactor * uGrid * runningA * loadPfVal
                }
            } else if let pEl = load.electricalPower {
                if load.category == .defrostHeater {
                    loadPfVal = loadCosPhi?.rawValue ?? 1.0
                    runningA = pEl.value(in: .watt) / (phaseFactor * uGrid * loadPfVal)
                    loadPowerW = pEl.value(in: .watt)
                } else {
                    guard let pf = loadCosPhi else {
                        trace.addBlocker(
                            code: "M13_MISSING_POWER_FACTOR",
                            message: "PowerFactor (cos φ) is required for inductive load '\(load.id)' when MRA is not provided.",
                            parameter: "powerFactor"
                        )
                        return trace.build(output: nil)
                    }
                    // FLA scales inversely with voltage: I = P / (sqrt(3)*U*cosφ)
                    runningA = pEl.value(in: .watt) / (phaseFactor * uGrid * pf.rawValue)
                    loadPowerW = pEl.value(in: .watt)
                    loadPfVal = pf.rawValue
                }
            } else {
                trace.addBlocker(
                    code: "M13_MISSING_LOAD_RATING",
                    message: "Load '\(load.id)' must provide either maxOperatingCurrentMRA or electricalPower.",
                    parameter: "loads"
                )
                return trace.build(output: nil)
            }

            // LRA voltage scaling (BITZER Footnote 4 on Amp. 4 applies strictly to LRA)
            let scaledLRAA = load.lockedRotorCurrentLRA.map { $0.value(in: .ampere) * voltageRatio }

            // Starting method & interlock checks
            let effectiveStartA: Double
            let contactorAC3A: Double
            let contactorCount: Int

            switch load.startingMethod {
            case .directOnLine:
                effectiveStartA = scaledLRAA ?? runningA
                contactorAC3A = runningA
                contactorCount = 1
                if let lra = scaledLRAA, lra > 4.0 * runningA {
                    trace.addWarning(
                        code: "M13_HIGH_DOL_INRUSH",
                        message: String(format: "Load '%@' DOL starting current (%.1f A) is high relative to running current (%.1f A).", load.id, lra, runningA),
                        parameter: "startingMethod"
                    )
                }

            case .partWinding50_50(let lraFraction), .partWinding60_40(let lraFraction):
                // BITZER KP-101-2-RUS p.6: each PW contactor >= 60% of MRA
                contactorAC3A = max(0.60 * runningA, 0.60 * (load.maxOperatingCurrentMRA?.value(in: .ampere) ?? runningA))
                contactorCount = 2
                if let frac = lraFraction, let lra = scaledLRAA {
                    effectiveStartA = lra * frac.fraction
                } else {
                    effectiveStartA = scaledLRAA ?? runningA
                }
                trace.addWarning(
                    code: "M13_PW_UNLOADED_START_CHECK",
                    message: "Part-Winding selected for '\(load.id)': verify unloaded start / Delta-P II delay and dual contactors >= 60% MRA.",
                    parameter: "startingMethod"
                )

            case .starDelta:
                effectiveStartA = (scaledLRAA ?? runningA) / 3.0
                contactorAC3A = runningA / sqrt(3.0)
                contactorCount = 3

            case .softStarter(let multiple):
                let capA = multiple.rawRatio * runningA
                effectiveStartA = min(scaledLRAA ?? capA, capA)
                contactorAC3A = runningA
                contactorCount = 1

            case .externalVFD(let minHz, let maxHz, let seriesMinHz, let seriesMaxHz):
                if minHz > maxHz {
                    trace.addBlocker(
                        code: "M13_VFD_FREQ_OUT_OF_RANGE",
                        message: String(format: "VFD min frequency (%.1f Hz) cannot exceed max frequency (%.1f Hz).", minHz.value(in: .hertz), maxHz.value(in: .hertz)),
                        parameter: "startingMethod"
                    )
                    return trace.build(output: nil)
                }
                if load.seriesFamily == .ecoline && load.hasMechanicalCR {
                    trace.addBlocker(
                        code: "M13_VFD_CR_INTERLOCK",
                        message: "BITZER KT-420/ST-420 interlock: simultaneous External FI (VFD) and mechanical cylinder unloading (CR) on ECOLINE is prohibited.",
                        parameter: "startingMethod"
                    )
                    return trace.build(output: nil)
                }
                if (load.seriesFamily == .screwCS || load.seriesFamily == .screwCSH) && load.hasSlideValveCR && load.hasCMSW01 {
                    trace.addBlocker(
                        code: "M13_VFD_SLIDE_INTERLOCK",
                        message: "BITZER interlock: part-load slide valve operation is prohibited on CS/CSH with CM-SW-01 in External FI (VFD) mode.",
                        parameter: "startingMethod"
                    )
                    return trace.build(output: nil)
                }
                if let sMin = seriesMinHz, minHz < sMin {
                    trace.addBlocker(
                        code: "M13_VFD_FREQ_OUT_OF_RANGE",
                        message: String(format: "VFD min frequency %.1f Hz is below series minimum %.1f Hz.", minHz.value(in: .hertz), sMin.value(in: .hertz)),
                        parameter: "startingMethod"
                    )
                    return trace.build(output: nil)
                }
                if let sMax = seriesMaxHz, maxHz > sMax {
                    trace.addBlocker(
                        code: "M13_VFD_FREQ_OUT_OF_RANGE",
                        message: String(format: "VFD max frequency %.1f Hz exceeds series maximum %.1f Hz.", maxHz.value(in: .hertz), sMax.value(in: .hertz)),
                        parameter: "startingMethod"
                    )
                    return trace.build(output: nil)
                }
                if load.isTandem {
                    trace.addWarning(
                        code: "M13_TANDEM_OIL_EQUALIZATION_REQUIRED",
                        message: "ECOLINE Tandem with External FI requires active oil level equalization system.",
                        parameter: "isTandem"
                    )
                }
                effectiveStartA = runningA
                contactorAC3A = runningA
                contactorCount = 1
            }

            totalRunningA += runningA
            totalPowerW += loadPowerW
            weightedCosPhiSum += runningA * loadPfVal
            maxInrushDeltaA = max(maxInrushDeltaA, max(0.0, effectiveStartA - runningA))

            guard let runCurr = try? ElectricCurrent.amperes(runningA),
                  let effStartCurr = try? ElectricCurrent.amperes(effectiveStartA),
                  let contCurr = try? ElectricCurrent.amperes(contactorAC3A) else {
                trace.addBlocker(code: "M13_INVALID_CURRENT_COMPUTED", message: "Computed current is invalid for '\(load.id)'.")
                return trace.build(output: nil)
            }
            let scaledLRACurr = scaledLRAA.flatMap { try? ElectricCurrent.amperes($0) }

            loadResults.append(
                M13LoadElectricalResult(
                    id: load.id,
                    runningCurrent: runCurr,
                    voltageScaledLRA: scaledLRACurr,
                    effectiveStartingCurrent: effStartCurr,
                    requiredContactorAC3Current: contCurr,
                    requiredContactorCount: contactorCount
                )
            )
        }

        let peakInrushA = totalRunningA + maxInrushDeltaA

        let representativeCosPhi = totalRunningA > 0.0 ? (weightedCosPhiSum / totalRunningA) : (input.supply.powerFactor?.rawValue ?? 1.0)

        // Cable Sizing (PUE-7 / GOST 31996)
        var cableResult: M13CableResult? = nil
        if let cable = input.cableSizing {
            guard cable.lineLength.value(in: .meter) > 0.0 else {
                trace.addBlocker(
                    code: "M13_INVALID_LINE_LENGTH",
                    message: "Cable lineLength must be > 0 m.",
                    parameter: "lineLength"
                )
                return trace.build(output: nil)
            }
            guard !cable.verifiedConductorTable.isEmpty else {
                trace.addBlocker(
                    code: "M13_MISSING_CONDUCTOR_TABLE",
                    message: "Verified PUE-7 / GOST 31996 conductor table is required for cable sizing.",
                    parameter: "cableSizing"
                )
                return trace.build(output: nil)
            }

            let maxDropPct: Double
            if let drop = cable.maxAllowedVoltageDrop {
                maxDropPct = drop.percent
            } else if input.mode == .fast {
                trace.addAssumption(
                    parameter: "maxAllowedVoltageDrop",
                    value: "5.0%",
                    justification: "Standard maximum steady-state voltage drop limit in .fast mode.",
                    normativeBasis: "PUE-7 / GOST 31996"
                )
                maxDropPct = 5.0
            } else {
                trace.addBlocker(
                    code: "M13_MISSING_VOLTAGE_DROP_LIMIT",
                    message: "Explicit maxAllowedVoltageDrop is required in .detailed mode.",
                    parameter: "maxAllowedVoltageDrop"
                )
                return trace.build(output: nil)
            }

            let tempFactor: Double
            if let tf = cable.tempCorrectionFactor {
                guard tf.rawRatio > 0.0 else {
                    trace.addBlocker(
                        code: "M13_INVALID_TEMP_CORRECTION",
                        message: "Ambient temperature correction factor must be > 0.",
                        parameter: "tempCorrectionFactor"
                    )
                    return trace.build(output: nil)
                }
                tempFactor = tf.rawRatio
            } else if input.mode == .fast {
                trace.addAssumption(
                    parameter: "cableAmbientTempAndFactor",
                    value: "25 °C (factor 1.0)",
                    justification: "Nominal PUE-7 air reference temperature 25 °C in .fast mode.",
                    normativeBasis: "PUE-7 Ch. 1.3"
                )
                tempFactor = 1.0
            } else {
                trace.addBlocker(
                    code: "M13_MISSING_TEMP_CORRECTION",
                    message: "Explicit ambient temperature correction factor is required in .detailed mode.",
                    parameter: "tempCorrectionFactor"
                )
                return trace.build(output: nil)
            }

            let matchingRows = cable.verifiedConductorTable
                .filter { $0.material == cable.material }
                .sorted { $0.crossSection < $1.crossSection }

            let lengthM = cable.lineLength.value(in: .meter)
            let dropCoeff: Double = (input.supply.phaseCount == .threePhase) ? sqrt(3.0) : 2.0

            var selected: M13CableResult? = nil
            for row in matchingRows {
                trace.addSource(row.sourceCitation)
                let deratedA = row.maxAmpacity.value(in: .ampere) * tempFactor
                guard deratedA >= totalRunningA else { continue }

                let areaMM2 = row.crossSection.value(in: .squareMillimeter)
                guard areaMM2 > 0.0 else { continue }
                let rhoOhmMM2PerM = row.resistivity.value(in: .ohmSquareMillimeterPerMeter)
                let deltaU = dropCoeff * totalRunningA * lengthM * (rhoOhmMM2PerM / areaMM2) * representativeCosPhi
                let dropPct = (deltaU / uGrid) * 100.0

                if dropPct <= maxDropPct {
                    if let dAmp = try? ElectricCurrent.amperes(deratedA),
                       let dV = try? Voltage.volts(deltaU),
                       let dPct = try? Percentage(percent: dropPct) {
                        selected = M13CableResult(
                            selectedCrossSection: row.crossSection,
                            deratedAmpacity: dAmp,
                            voltageDrop: dV,
                            voltageDropPercent: dPct,
                            sourceCitation: row.sourceCitation
                        )
                        break
                    }
                }
            }

            guard let resolvedCable = selected else {
                trace.addBlocker(
                    code: "M13_NO_SUITABLE_CABLE",
                    message: "No cable cross-section in the verified PUE-7 table satisfies both ampacity (\(String(format: "%.1f A", totalRunningA))) and voltage drop (<= \(String(format: "%.1f%%", maxDropPct))).",
                    parameter: "cableSizing"
                )
                return trace.build(output: nil)
            }
            cableResult = resolvedCable
        }

        // Automation & Pressure Switch Setpoints
        var pressureSetpoints: M13PressureSwitchSetpoints? = nil
        if let auto = input.automationPressure {
            guard let thermo else {
                trace.addBlocker(
                    code: "M13_THERMO_REQUIRED_FOR_SETPOINTS",
                    message: "ThermoProvider is required to compute HP/LP pressure switch setpoints.",
                    parameter: "automationPressure"
                )
                return trace.build(output: nil)
            }

            do {
                let evapPair = try thermo.saturationPressures(
                    refrigerant: auto.refrigerant,
                    at: auto.evaporatingTemp,
                    reference: auto.tempReference
                )
                let condPair = try thermo.saturationPressures(
                    refrigerant: auto.refrigerant,
                    at: auto.condensingTemp,
                    reference: auto.tempReference
                )
                let evapGauge = evapPair.pressure.gauge(relativeTo: auto.atmosphericReference)
                let condGauge = condPair.pressure.gauge(relativeTo: auto.atmosphericReference)

                let maxAllowedAbsPa = min(
                    auto.compressorMaxHP.absolute.value(in: .pascal),
                    auto.vesselPS?.absolute.value(in: .pascal) ?? auto.compressorMaxHP.absolute.value(in: .pascal)
                )
                let maxAllowedHP = try AbsolutePressure.pascal(maxAllowedAbsPa).gauge(relativeTo: auto.atmosphericReference)

                if condGauge.absolute > maxAllowedHP.absolute {
                    trace.addBlocker(
                        code: "M13_HP_EXCEEDS_PS",
                        message: String(format: "Operating condensing pressure (%.2f bar(g)) exceeds equipment PS limit (%.2f bar(g)).", condGauge.value(in: .bar), maxAllowedHP.value(in: .bar)),
                        parameter: "condensingTemp"
                    )
                    return trace.build(output: nil)
                }

                if evapGauge.absolute > auto.compressorMaxLP.absolute {
                    trace.addBlocker(
                        code: "M13_LP_EXCEEDS_PS",
                        message: String(format: "Operating evaporating pressure (%.2f bar(g)) exceeds compressor LP standstill PS limit (%.2f bar(g)).", evapGauge.value(in: .bar), auto.compressorMaxLP.value(in: .bar)),
                        parameter: "evaporatingTemp"
                    )
                    return trace.build(output: nil)
                }

                if let proposed = auto.proposedHPCutout, proposed.absolute > maxAllowedHP.absolute {
                    trace.addBlocker(
                        code: "M13_HP_SETPOINT_EXCEEDS_LIMIT",
                        message: String(format: "Proposed HP cutout (%.2f bar(g)) exceeds max_hp / vessel PS limit (%.2f bar(g)).", proposed.value(in: .bar), maxAllowedHP.value(in: .bar)),
                        parameter: "proposedHPCutout"
                    )
                    return trace.build(output: nil)
                }

                let resolvedLPCutout: GaugePressure
                if let proposedLP = auto.proposedLPCutout {
                    if proposedLP.absolute > auto.compressorMaxLP.absolute {
                        trace.addBlocker(
                            code: "M13_LP_SETPOINT_EXCEEDS_LIMIT",
                            message: String(format: "Proposed LP cutout (%.2f bar(g)) exceeds compressor LP PS limit (%.2f bar(g)).", proposedLP.value(in: .bar), auto.compressorMaxLP.value(in: .bar)),
                            parameter: "proposedLPCutout"
                        )
                        return trace.build(output: nil)
                    }
                    if proposedLP.absolute > evapGauge.absolute {
                        trace.addBlocker(
                            code: "M13_LP_SETPOINT_ABOVE_OPERATING",
                            message: String(format: "Proposed LP cutout (%.2f bar(g)) cannot exceed operating evaporating pressure (%.2f bar(g)).", proposedLP.value(in: .bar), evapGauge.value(in: .bar)),
                            parameter: "proposedLPCutout"
                        )
                        return trace.build(output: nil)
                    }
                    resolvedLPCutout = proposedLP
                } else {
                    resolvedLPCutout = evapGauge
                }

                var modules = ["INT69 / SE-B Motor Protection", "HP/LP Pressure Switch"]
                if auto.oilPumpType == .gearPumpWithDeltaPII {
                    modules.append("Delta-P II Oil Differential Switch")
                }
                if auto.compressorSeriesFamily == .screwCSH && auto.condensingTemp.value(in: .celsius) > 80.0 {
                    modules.append("SE-i1 Discharge/Oil Protection (Tc > 80 °C)")
                    trace.addWarning(
                        code: "M13_SEI1_REQUIRED_HIGH_TC",
                        message: "BITZER CSH with Tc > 80 °C requires SE-i1 protection module (bitzer-csh-csw p.10).",
                        parameter: "condensingTemp"
                    )
                }

                pressureSetpoints = M13PressureSwitchSetpoints(
                    operatingEvapPressure: evapGauge,
                    operatingCondPressure: condGauge,
                    hpCutoutMaxAllowed: maxAllowedHP,
                    lpSafetyMinimum: resolvedLPCutout,
                    protectionModules: modules
                )
            } catch {
                trace.addBlocker(
                    code: "M13_THERMO_LOOKUP_FAILED",
                    message: "ThermoEngine lookup failed for pressure setpoints: \(error.localizedDescription)",
                    parameter: "automationPressure"
                )
                return trace.build(output: nil)
            }
        }

        // Siemens & ABB switchgear selection for all feeders (primary load + auxiliary panel loads)
        let loadSwitchgearSelections: [M13SwitchgearSelection] = zip(input.loads, loadResults).map { load, result in
            M13ElectricalApparatusSelector.select(
                load: load,
                result: result,
                phaseCount: input.supply.phaseCount
            )
        }
        let switchgearSelection = loadSwitchgearSelections.first
        trace.addSource(M13ElectricalApparatusCatalog.siemensMSPCitation)
        trace.addSource(M13ElectricalApparatusCatalog.siemensContactorCitation)
        trace.addSource(M13ElectricalApparatusCatalog.siemensRCBOCitation)
        trace.addSource(M13ElectricalApparatusCatalog.abbMSPCitation)
        trace.addSource(M13ElectricalApparatusCatalog.abbContactorCitation)
        trace.addSource(M13ElectricalApparatusCatalog.abbRCBOCitation)
        trace.addStep(
            id: "M13-SWITCHGEAR-SELECTION",
            description: "Siemens & ABB MSP, AC-3 contactor, and RCBO selection for \(loadSwitchgearSelections.count) feeder(s) (primary load '\(input.loads[0].id)')",
            equation: "MSP: I_min <= I_run <= I_max; Contactor: I_e(AC-3) >= I_cont_req; RCBO: Type A prohibited on VFD",
            result: String(
                format: "Siemens=%@/%@, ABB=%@/%@",
                switchgearSelection?.siemens.motorStarterProtector?.orderNumber ?? "n/a",
                switchgearSelection?.siemens.contactor?.orderNumber ?? "n/a",
                switchgearSelection?.abb.motorStarterProtector?.orderNumber ?? "n/a",
                switchgearSelection?.abb.contactor?.orderNumber ?? "n/a"
            ),
            sourceRef: "Siemens SIRIUS IC 10 / SENTRON LV 10; ABB MS / AF / DS"
        )

        trace.addStep(
            id: "M13-ELECTRICAL-SUMMARY",
            description: "Total electrical load, inrush, and cable/automation evaluation",
            equation: "I_tot = ΣI_i; I_LRA(U) = I_LRA(U_nom) · (U/U_nom); I_FLA = P / (√3·U·cosφ)",
            result: String(format: "I_run=%.2f A, P_tot=%.2f kW, I_peak=%.2f A", totalRunningA, totalPowerW / 1000.0, peakInrushA),
            sourceRef: "BITZER KP-101-2-RUS / PUE-7"
        )

        do {
            let output = M13Output(
                loadEvaluations: loadResults,
                totalRunningCurrent: try ElectricCurrent.amperes(totalRunningA),
                totalElectricalPower: try ElectricalPower(value: totalPowerW, unit: .watt),
                peakInrushCurrent: try ElectricCurrent.amperes(peakInrushA),
                cableResult: cableResult,
                pressureSetpoints: pressureSetpoints,
                switchgearSelection: switchgearSelection,
                loadSwitchgearSelections: loadSwitchgearSelections
            )
            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "M13_UNIT_ERROR", message: "CoreUnits validation error: \(error.localizedDescription)")
            return trace.build(output: nil)
        }
    }
}
