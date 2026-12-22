import CoreUnits
import EquipmentDatabase
import Foundation
import ThermoEngine

// MARK: - Request & Supporting Types (Zero Bare Double)

public struct PlantVesselsSpec: Sendable, Hashable {
    public let maxDesignTemp: Temperature
    public let maxFillFraction: Percentage?
    public let systemChargeOverride: Mass?

    public init(
        maxDesignTemp: Temperature,
        maxFillFraction: Percentage? = nil,
        systemChargeOverride: Mass? = nil
    ) {
        self.maxDesignTemp = maxDesignTemp
        self.maxFillFraction = maxFillFraction
        self.systemChargeOverride = systemChargeOverride
    }
}

public struct PlantComponentVolumes: Sendable, Hashable {
    public let evaporatorVolume: Volume
    public let condenserVolume: Volume
    public let receiverVolume: Volume
    public let liquidLineVolume: Volume
    public let suctionLineVolume: Volume

    public init(
        evaporatorVolume: Volume,
        condenserVolume: Volume,
        receiverVolume: Volume,
        liquidLineVolume: Volume,
        suctionLineVolume: Volume
    ) {
        self.evaporatorVolume = evaporatorVolume
        self.condenserVolume = condenserVolume
        self.receiverVolume = receiverVolume
        self.liquidLineVolume = liquidLineVolume
        self.suctionLineVolume = suctionLineVolume
    }
}

public struct PlantWorkflowRequest: Sendable {
    public let mode: CalculationMode
    public let projectId: String
    public let projectName: String
    public let language: M10ReportLanguage
    public let refrigerant: Refrigerant
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let tempReference: TemperatureReference?
    public let usefulSuperheat: TemperatureDelta
    public let subcooling: TemperatureDelta
    public let isentropicEfficiency: Percentage?
    public let electromechanicalEfficiency: Percentage?
    public let atmosphericReference: AtmosphericReference

    // Optional M02 driving Q0 into M01
    public let coldRoomInput: M02ColdRoomInput?
    public let fallbackCoolingCapacity: ThermalPower?

    // Optional M03 real BITZER rating grid
    public let bitzerGridEvaluator: BitzerRatingGridEvaluator?
    public let bitzerGridSupplyFrequency: Frequency?
    public let bitzerGridParallelCount: Int
    public let bitzerGridCandidateModels: [String]?

    // Optional M04 condenser
    public let condenserFluid: M04SecondaryFluidSpec?
    public let condenserCleanOverallU: HeatTransferCoeff?
    public let condenserFoulingFactor: ThermalResistance?

    // Optional M05 piping
    public let pipingLines: [M05LineSpec]

    // Optional M06 vessels
    public let vesselsSpec: PlantVesselsSpec?

    // Optional M08 charge & EN 378 safety
    public let chargeComponentVolumes: PlantComponentVolumes?
    public let chargeFillFractions: M08FillFractionSpec?
    public let chargeRoomSafety: M08RoomSafetyCheckInput?

    // Optional M13 BITZER electrical
    public let electricalCompressor: CompressorRecord?
    public let pue7Dataset: PUE7CopperCableDataset?
    public let electricalNominalVoltage: Voltage?
    public let electricalGridVoltage: Voltage?
    public let electricalFrequency: Frequency?
    public let electricalPowerFactor: PowerFactor?
    public let electricalStartingMethod: M13StartingMethod
    public let electricalCableLength: Length?

    // Optional M15 chiller secondary fluid
    public let chillerSecondaryFluid: M15SecondaryFluidInput?
    public let chillerHydraulicLoop: M15HydraulicLoopInput?
    public let chillerFreezeMargin: TemperatureDelta?

    public init(
        mode: CalculationMode,
        projectId: String,
        projectName: String,
        language: M10ReportLanguage = .ru,
        refrigerant: Refrigerant,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        tempReference: TemperatureReference? = nil,
        usefulSuperheat: TemperatureDelta,
        subcooling: TemperatureDelta,
        isentropicEfficiency: Percentage? = nil,
        electromechanicalEfficiency: Percentage? = nil,
        atmosphericReference: AtmosphericReference = .standardSeaLevel,
        coldRoomInput: M02ColdRoomInput? = nil,
        fallbackCoolingCapacity: ThermalPower? = nil,
        bitzerGridEvaluator: BitzerRatingGridEvaluator? = nil,
        bitzerGridSupplyFrequency: Frequency? = nil,
        bitzerGridParallelCount: Int = 1,
        bitzerGridCandidateModels: [String]? = nil,
        condenserFluid: M04SecondaryFluidSpec? = nil,
        condenserCleanOverallU: HeatTransferCoeff? = nil,
        condenserFoulingFactor: ThermalResistance? = nil,
        pipingLines: [M05LineSpec] = [],
        vesselsSpec: PlantVesselsSpec? = nil,
        chargeComponentVolumes: PlantComponentVolumes? = nil,
        chargeFillFractions: M08FillFractionSpec? = nil,
        chargeRoomSafety: M08RoomSafetyCheckInput? = nil,
        electricalCompressor: CompressorRecord? = nil,
        pue7Dataset: PUE7CopperCableDataset? = nil,
        electricalNominalVoltage: Voltage? = nil,
        electricalGridVoltage: Voltage? = nil,
        electricalFrequency: Frequency? = nil,
        electricalPowerFactor: PowerFactor? = nil,
        electricalStartingMethod: M13StartingMethod = .directOnLine,
        electricalCableLength: Length? = nil,
        chillerSecondaryFluid: M15SecondaryFluidInput? = nil,
        chillerHydraulicLoop: M15HydraulicLoopInput? = nil,
        chillerFreezeMargin: TemperatureDelta? = nil
    ) {
        self.mode = mode
        self.projectId = projectId
        self.projectName = projectName
        self.language = language
        self.refrigerant = refrigerant
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.tempReference = tempReference
        self.usefulSuperheat = usefulSuperheat
        self.subcooling = subcooling
        self.isentropicEfficiency = isentropicEfficiency
        self.electromechanicalEfficiency = electromechanicalEfficiency
        self.atmosphericReference = atmosphericReference
        self.coldRoomInput = coldRoomInput
        self.fallbackCoolingCapacity = fallbackCoolingCapacity
        self.bitzerGridEvaluator = bitzerGridEvaluator
        self.bitzerGridSupplyFrequency = bitzerGridSupplyFrequency
        self.bitzerGridParallelCount = bitzerGridParallelCount
        self.bitzerGridCandidateModels = bitzerGridCandidateModels
        self.condenserFluid = condenserFluid
        self.condenserCleanOverallU = condenserCleanOverallU
        self.condenserFoulingFactor = condenserFoulingFactor
        self.pipingLines = pipingLines
        self.vesselsSpec = vesselsSpec
        self.chargeComponentVolumes = chargeComponentVolumes
        self.chargeFillFractions = chargeFillFractions
        self.chargeRoomSafety = chargeRoomSafety
        self.electricalCompressor = electricalCompressor
        self.pue7Dataset = pue7Dataset
        self.electricalNominalVoltage = electricalNominalVoltage
        self.electricalGridVoltage = electricalGridVoltage
        self.electricalFrequency = electricalFrequency
        self.electricalPowerFactor = electricalPowerFactor
        self.electricalStartingMethod = electricalStartingMethod
        self.electricalCableLength = electricalCableLength
        self.chillerSecondaryFluid = chillerSecondaryFluid
        self.chillerHydraulicLoop = chillerHydraulicLoop
        self.chillerFreezeMargin = chillerFreezeMargin
    }
}

// MARK: - Output Envelope

public struct PlantWorkflowResult: Sendable {
    public let m02ColdRoom: CalculationResult<M02ColdRoomOutput>?
    public let m01Cycle: CalculationResult<M01CycleOutput>?
    public let m03BitzerGrid: CalculationResult<M03BitzerGridSelectionOutput>?
    public let m04Condenser: CalculationResult<M04HeatExchangerOutput>?
    public let m05Piping: CalculationResult<M05ExpansionAndPipingOutput>?
    public let m06Vessels: CalculationResult<M06VesselsOutput>?
    public let m08Charge: CalculationResult<M08Output>?
    public let m13Electrical: CalculationResult<M13Output>?
    public let m15Chiller: CalculationResult<M15Output>?
    public let m10Composition: CalculationResult<M10ProjectOutput>?
    public let blockedStage: ModuleID?
    public let blockers: [CalculationWarning]
    public let status: CalculationStatus

    public var isValid: Bool {
        status != .blocked && blockedStage == nil
    }
}

// MARK: - Pure Deterministic Orchestrator

/// Pure, `Sendable`, end-to-end plant pipeline connecting `M02 -> M01 -> M03 -> M04 -> M05 -> M06 -> M08 -> M13 -> M15 -> M10`.
/// Propagates typed `CoreUnits` ports and halts immediately when any upstream stage is `.blocked` (zero fallback defaults).
public struct PlantWorkflowOrchestrator: Sendable {
    public init() {}

    public func execute(
        request: PlantWorkflowRequest,
        thermo: ThermoProvider
    ) -> PlantWorkflowResult {
        var m02Res: CalculationResult<M02ColdRoomOutput>? = nil
        var m01Res: CalculationResult<M01CycleOutput>? = nil
        var m03Res: CalculationResult<M03BitzerGridSelectionOutput>? = nil
        var m04Res: CalculationResult<M04HeatExchangerOutput>? = nil
        var m05Res: CalculationResult<M05ExpansionAndPipingOutput>? = nil
        var m06Res: CalculationResult<M06VesselsOutput>? = nil
        var m08Res: CalculationResult<M08Output>? = nil
        var m13Res: CalculationResult<M13Output>? = nil
        var m15Res: CalculationResult<M15Output>? = nil

        func blocked(at stage: ModuleID, blockers: [CalculationWarning]) -> PlantWorkflowResult {
            PlantWorkflowResult(
                m02ColdRoom: m02Res,
                m01Cycle: m01Res,
                m03BitzerGrid: m03Res,
                m04Condenser: m04Res,
                m05Piping: m05Res,
                m06Vessels: m06Res,
                m08Charge: m08Res,
                m13Electrical: m13Res,
                m15Chiller: m15Res,
                m10Composition: nil,
                blockedStage: stage,
                blockers: blockers,
                status: .blocked
            )
        }

        // 1. M02 Cold Room Load (optional driver of Q0)
        var targetQ0 = request.fallbackCoolingCapacity
        if let m02Input = request.coldRoomInput {
            let res = M02ColdRoomLoadCalculator.calculate(input: m02Input)
            m02Res = res
            if res.status == .blocked {
                return blocked(at: .m02, blockers: res.blockers)
            }
            targetQ0 = res.output?.requiredEquipmentCapacity
        }

        // 2. M01 Single-Stage Thermodynamic Cycle
        let m01Input = M01CycleInput(
            mode: request.mode,
            refrigerant: request.refrigerant,
            evaporationSpec: .temperature(request.evaporatingTemp, reference: request.tempReference),
            condensationSpec: .temperature(request.condensingTemp, reference: request.tempReference),
            usefulSuperheat: request.usefulSuperheat,
            subcooling: request.subcooling,
            targetCoolingCapacity: targetQ0,
            isentropicEfficiency: request.isentropicEfficiency,
            electromechanicalEfficiency: request.electromechanicalEfficiency,
            atmosphericReference: request.atmosphericReference
        )
        let cycleRes = M01CycleCalculator.calculate(input: m01Input, thermo: thermo)
        m01Res = cycleRes
        if cycleRes.status == .blocked {
            return blocked(at: .m01, blockers: cycleRes.blockers)
        }
        guard let m01Out = cycleRes.output else {
            return blocked(at: .m01, blockers: [
                CalculationWarning(severity: .blocker, code: "WF_M01_EMPTY_OUTPUT", message: "M01 returned no output.")
            ])
        }

        // 3. M03 Real BITZER Rating Grid (optional)
        if let evaluator = request.bitzerGridEvaluator,
           let hz = request.bitzerGridSupplyFrequency,
           let catRef = CatalogRefrigerant(rawValue: request.refrigerant.rawValue) {
            let res = M03BitzerGridAdapter.select(
                request: M03BitzerGridRequest(
                    mode: request.mode,
                    refrigerant: catRef,
                    evaporatingTemp: request.evaporatingTemp,
                    condensingTemp: request.condensingTemp,
                    supplyFrequency: hz,
                    requiredCapacity: targetQ0,
                    parallelCount: request.bitzerGridParallelCount,
                    candidateModels: request.bitzerGridCandidateModels
                ),
                evaluator: evaluator
            )
            m03Res = res
            if res.status == .blocked {
                return blocked(at: .m03, blockers: res.blockers)
            }
        }

        // 4. M04 Condenser (optional, driven by M01 Qk)
        if let condFluid = request.condenserFluid, let qk = m01Out.condenserHeatRejection {
            let res = M04HeatExchangerCalculator.calculate(
                input: M04HeatExchangerInput(
                    mode: request.mode,
                    role: .condenser,
                    refrigerant: request.refrigerant,
                    saturationTemp: request.condensingTemp,
                    tempReference: request.tempReference,
                    heatDuty: .direct(qk),
                    secondaryFluid: condFluid,
                    cleanOverallU: request.condenserCleanOverallU,
                    foulingFactor: request.condenserFoulingFactor
                ),
                thermo: thermo
            )
            m04Res = res
            if res.status == .blocked {
                return blocked(at: .m04, blockers: res.blockers)
            }
        }

        // 5. M05 Piping (optional, driven by M01 massFlow & states)
        if !request.pipingLines.isEmpty, let mDot = m01Out.massFlow {
            let res = M05ExpansionAndPipingCalculator.calculate(
                input: M05ExpansionAndPipingInput(
                    mode: request.mode,
                    refrigerant: request.refrigerant,
                    massFlow: mDot,
                    suctionState: m01Out.compressorSuctionState,
                    dischargeState: m01Out.actualDischargeState,
                    liquidState: m01Out.condenserOutletState,
                    lines: request.pipingLines
                ),
                thermo: thermo
            )
            m05Res = res
            if res.status == .blocked {
                return blocked(at: .m05, blockers: res.blockers)
            }
        }

        // 6. M08 Charge & EN 378 Safety (optional)
        var computedCharge: Mass? = nil
        if let vols = request.chargeComponentVolumes {
            let res = M08ChargeAndRetrofitCalculator.calculate(
                input: M08Input(
                    mode: request.mode,
                    chargeSpec: M08ChargeSpec(
                        refrigerant: request.refrigerant,
                        evaporatingTemp: request.evaporatingTemp,
                        condensingTemp: request.condensingTemp,
                        evapTempReference: request.tempReference,
                        condTempReference: request.tempReference,
                        usefulSuperheat: request.usefulSuperheat,
                        subcooling: request.subcooling,
                        evaporatorVolume: vols.evaporatorVolume,
                        condenserVolume: vols.condenserVolume,
                        receiverVolume: vols.receiverVolume,
                        liquidLineVolume: vols.liquidLineVolume,
                        suctionLineVolume: vols.suctionLineVolume,
                        fillFractions: request.chargeFillFractions,
                        roomSafetyCheck: request.chargeRoomSafety
                    )
                ),
                thermo: thermo
            )
            m08Res = res
            if res.status == .blocked {
                return blocked(at: .m08, blockers: res.blockers)
            }
            computedCharge = res.output?.charge?.totalCharge
        }

        // 7. M06 Vessels & TR TS 032 (optional, driven by M08 charge or explicit override)
        if let vSpec = request.vesselsSpec, let chargeMass = vSpec.systemChargeOverride ?? computedCharge {
            let res = M06VesselsAndOilCalculator.calculate(
                input: M06VesselsInput(
                    mode: request.mode,
                    refrigerant: request.refrigerant,
                    systemRefrigerantCharge: chargeMass,
                    maxDesignTemp: vSpec.maxDesignTemp,
                    maxFillFraction: vSpec.maxFillFraction,
                    atmosphericReference: request.atmosphericReference
                ),
                thermo: thermo
            )
            m06Res = res
            if res.status == .blocked {
                return blocked(at: .m06, blockers: res.blockers)
            }
        }

        // 8. M13 BITZER Electrical (optional)
        if let comp = request.electricalCompressor,
           let pue7 = request.pue7Dataset,
           let uNom = request.electricalNominalVoltage,
           let uGrid = request.electricalGridVoltage,
           let freq = request.electricalFrequency,
           let length = request.electricalCableLength {
            let res = M13BitzerElectricalAdapter().calculate(
                request: M13BitzerElectricalRequest(
                    mode: request.mode,
                    compressor: comp,
                    motorNominalVoltage: uNom,
                    gridVoltage: uGrid,
                    supplyFrequency: freq,
                    powerFactor: request.electricalPowerFactor,
                    startingMethod: request.electricalStartingMethod,
                    cableLineLength: length,
                    pue7Dataset: pue7
                )
            )
            m13Res = res
            if res.status == .blocked {
                return blocked(at: .m13, blockers: res.blockers)
            }
        }

        // 9. M15 Chiller & Secondary Fluid (optional, driven by targetQ0)
        if let fluid = request.chillerSecondaryFluid,
           let loop = request.chillerHydraulicLoop,
           let duty = targetQ0 {
            let res = M15ChillerAndIndustrialCalculator().calculate(
                input: M15Input(
                    mode: request.mode,
                    refrigerant: request.refrigerant,
                    evaporatingTemp: request.evaporatingTemp,
                    condensingTemp: request.condensingTemp,
                    tempReference: request.tempReference,
                    secondaryFluid: fluid,
                    requiredFreezeMargin: request.chillerFreezeMargin,
                    coolingDuty: duty,
                    hydraulicLoop: loop
                ),
                thermo: thermo
            )
            m15Res = res
            if res.status == .blocked {
                return blocked(at: .m15, blockers: res.blockers)
            }
        }

        // 10. M10 Project Composition
        let m10Res = M10ProjectComposer.compose(
            input: M10Input(
                mode: request.mode,
                projectId: request.projectId,
                projectName: request.projectName,
                language: request.language,
                m02ColdRoom: m02Res.map { M10StageEnvelope(result: $0) },
                m01Cycle: m01Res.map { M10StageEnvelope(result: $0) },
                m04Condenser: m04Res.map { M10StageEnvelope(result: $0) },
                m05PipingAndValve: m05Res.map { M10StageEnvelope(result: $0) },
                m06Vessels: m06Res.map { M10StageEnvelope(result: $0) },
                m08ChargeAndRetrofit: m08Res.map { M10StageEnvelope(result: $0) }
            )
        )
        if m10Res.status == .blocked {
            return blocked(at: .m10, blockers: m10Res.blockers)
        }

        let hasWarning = [
            m02Res?.status, m01Res?.status, m03Res?.status, m04Res?.status,
            m05Res?.status, m06Res?.status, m08Res?.status, m13Res?.status,
            m15Res?.status, m10Res.status
        ].contains(.warning)

        return PlantWorkflowResult(
            m02ColdRoom: m02Res,
            m01Cycle: m01Res,
            m03BitzerGrid: m03Res,
            m04Condenser: m04Res,
            m05Piping: m05Res,
            m06Vessels: m06Res,
            m08Charge: m08Res,
            m13Electrical: m13Res,
            m15Chiller: m15Res,
            m10Composition: m10Res,
            blockedStage: nil,
            blockers: [],
            status: hasWarning ? .warning : .valid
        )
    }
}
