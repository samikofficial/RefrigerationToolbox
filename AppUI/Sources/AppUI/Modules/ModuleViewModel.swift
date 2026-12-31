import CalculationCore
import CoreUnits
import EquipmentDatabase
import Foundation
import Observation
import ThermoEngine

/// Unified result payload for `ModuleWorkspaceView` so the view stays 100% logic-free.
public enum ModuleCalculatedPayload: Sendable {
    case m01(CalculationResult<M01CycleOutput>)
    case m02(CalculationResult<M02ColdRoomOutput>)
    case m03(CalculationResult<M03SelectionOutput>)
    case m03Grid(CalculationResult<M03BitzerGridSelectionOutput>)
    case m04(CalculationResult<M04HeatExchangerOutput>)
    case m05(CalculationResult<M05ExpansionAndPipingOutput>)
    case m06(CalculationResult<M06VesselsOutput>)
    case m07(CalculationResult<M07TwoStageOutput>)
    case m08(CalculationResult<M08Output>)
    case m09(CalculationResult<M09Output>)
    case m11(CalculationResult<M11Output>)
    case m12(CalculationResult<M12Output>)
    case m13(CalculationResult<M13Output>)
    case m14(CalculationResult<M14Output>)
    case m15(CalculationResult<M15Output>)

    public var trace: CalculationTrace {
        switch self {
        case .m01(let r): return r.trace
        case .m02(let r): return r.trace
        case .m03(let r): return r.trace
        case .m03Grid(let r): return r.trace
        case .m04(let r): return r.trace
        case .m05(let r): return r.trace
        case .m06(let r): return r.trace
        case .m07(let r): return r.trace
        case .m08(let r): return r.trace
        case .m09(let r): return r.trace
        case .m11(let r): return r.trace
        case .m12(let r): return r.trace
        case .m13(let r): return r.trace
        case .m14(let r): return r.trace
        case .m15(let r): return r.trace
        }
    }

    public var status: CalculationStatus {
        switch self {
        case .m01(let r): return r.status
        case .m02(let r): return r.status
        case .m03(let r): return r.status
        case .m03Grid(let r): return r.status
        case .m04(let r): return r.status
        case .m05(let r): return r.status
        case .m06(let r): return r.status
        case .m07(let r): return r.status
        case .m08(let r): return r.status
        case .m09(let r): return r.status
        case .m11(let r): return r.status
        case .m12(let r): return r.status
        case .m13(let r): return r.status
        case .m14(let r): return r.status
        case .m15(let r): return r.status
        }
    }

    public var hasOutput: Bool {
        switch self {
        case .m01(let r): return r.output != nil
        case .m02(let r): return r.output != nil
        case .m03(let r): return r.output != nil
        case .m03Grid(let r): return r.output != nil
        case .m04(let r): return r.output != nil
        case .m05(let r): return r.output != nil
        case .m06(let r): return r.output != nil
        case .m07(let r): return r.output != nil
        case .m08(let r): return r.output != nil
        case .m09(let r): return r.output != nil
        case .m11(let r): return r.output != nil
        case .m12(let r): return r.output != nil
        case .m13(let r): return r.output != nil
        case .m14(let r): return r.output != nil
        case .m15(let r): return r.output != nil
        }
    }
}

/// `@MainActor @Observable` coordinator for module inputs & background execution (`Task.detached`).
/// Contains ZERO engineering formulas; delegates 100% to `CalculationCore`.
@MainActor
@Observable
public final class ModuleWorkspaceViewModel {
    public var activeModule: ModuleID
    public var mode: CalculationMode = .fast
    public var isCalculating: Bool = false
    public var payload: ModuleCalculatedPayload?
    public var inputValidationMessage: String?

    // MARK: - M01 / M03 / M11 / M15 Shared Refrigerant & Saturation Drafts
    public var refrigerant: Refrigerant = .R404A
    public var tempReference: TemperatureReference = .dewPoint
    public var evapInputByPressure: Bool = false
    public var evapTempText: String = "-10.0"
    public var evapPressureText: String = "3.340"
    public var condInputByPressure: Bool = false
    public var condTempText: String = "40.0"
    public var condPressureText: String = "17.200"
    public var superheatText: String = "10.0"
    public var suctionLineSuperheatText: String = ""
    public var subcoolingText: String = "2.0"
    public var coolingCapacityText: String = "15.0"
    public var isentropicEffText: String = ""
    public var electromechanicalEffText: String = ""

    // MARK: - M02 Cold Room Drafts
    public var selectedRFCityRU: String = "Москва"
    public var roomLengthText: String = "6.0"
    public var roomWidthText: String = "4.0"
    public var roomHeightText: String = "3.2"
    public var chamberAirTempText: String = "0.0"
    public var chamberRHText: String = "85.0"
    public var ambientTempText: String = "32.0"
    public var ambientRHText: String = "60.0"
    public var insulationThicknessMMText: String = "100.0"
    public var insulationConductivityText: String = ""
    public var dailyTurnoverText: String = "1500.0"
    public var storedMassText: String = "8000.0"
    public var incomingTempText: String = "18.0"
    public var targetTempText: String = "0.0"
    public var lightingPowerText: String = "0.24"
    public var fanPowerText: String = "0.60"

    // MARK: - M03 Compressor Drafts
    public var frequencyHzText: String = "50.0"
    public var isVfdOperation: Bool = false
    public var parallelCount: Int = 1

    // MARK: - M04 Heat Exchanger Drafts
    public var m04Role: M04ExchangerRole = .condenser
    public var m04HeatDutyKWText: String = "20.0"
    public var m04SatTempText: String = "42.0"
    public var m04FluidInletTempText: String = "30.0"
    public var m04FluidOutletTempText: String = "36.0"
    public var m04CleanUText: String = "850.0"

    // MARK: - M05 Expansion & Piping Drafts
    public var m05MassFlowKgHText: String = "360.0"
    public var m05LineInnerDiaMMText: String = "22.0"
    public var m05LineLengthMText: String = "15.0"
    public var m05VerticalLiftMText: String = "3.0"
    public var m05PipeSizingRole: M05LineRole = .suction
    public var m05PipeSizingResult: CalculationResult<PipeSizingRecommendationOutput>?
    public var m05PipeSizingError: String?
    public var isRunningPipeSizing: Bool = false

    // MARK: - M06 Vessels Drafts
    public var m06SystemChargeKgText: String = "12.0"
    public var m06MaxDesignTempText: String = "50.0"

    // MARK: - M07 Two-Stage / ECO Drafts
    public var m07Topology: M07Topology = .economizerSubcooler
    public var m07EvapTempText: String = "-35.0"
    public var m07CondTempText: String = "40.0"
    public var m07CoolingCapacityKWText: String = "25.0"

    // MARK: - M08 Charge & Retrofit Drafts
    public var m08EvapVolumeLText: String = "8.0"
    public var m08CondVolumeLText: String = "10.0"
    public var m08ReceiverVolumeLText: String = "15.0"
    public var m08LiquidLineVolumeLText: String = "2.5"
    public var m08SuctionLineVolumeLText: String = "6.0"

    // MARK: - M09 Annual Energy & Cost Drafts
    public var m09DesignLoadKWText: String = "15.0"
    public var m09RatedCompPowerKWText: String = "5.5"
    public var m09TariffRUBPerKWhText: String = "7.50"

    // MARK: - M11 P/T & SH/SC Drafts
    public var m11ModeIndex: Int = 0 // 0: P from T, 1: T from P, 2: Field SH/SC
    public var m11SuctionPressureText: String = "3.340"
    public var m11SuctionGasTempText: String = "2.0"
    public var m11LiquidPressureText: String = "17.200"
    public var m11LiquidTempText: String = "38.0"

    // MARK: - M12 Product Freezing Drafts
    public var selectedFoodProductId: String = "beef_lean"
    public var m12BatchMassText: String = "1000.0"
    public var m12InitialTempText: String = "15.0"
    public var m12TargetTempText: String = "-18.0"
    public var m12DurationHoursText: String = "12.0"
    public var m12ChamberAirTempText: String = "-28.0"

    // MARK: - M13 Electrical Drafts
    public var selectedM13CompressorId: String = ""
    public var m13StartingMethodIndex: Int = 0 // 0: DOL, 1: PW 50/50, 2: Y-Δ, 3: VFD
    public var m13GridVoltageText: String = "400.0"
    public var m13MotorNominalVoltageText: String = "400.0"
    public var m13MotorFLAText: String = "18.5"
    public var m13MotorMRAText: String = "22.0"
    public var m13MotorLRAText: String = "112.0"
    public var m13CableLengthText: String = "25.0"

    // MARK: - M14 Marine Drafts
    public var m14SeawaterTempText: String = "32.0"
    public var m14TubeMaterial: M14TubeMaterial = .cuNi90_10
    public var m14RollAngleText: String = "22.5"
    public var m14PitchAngleText: String = "10.0"
    public var m14StandbyCompressors: Int = 1

    // MARK: - M15 Chiller Drafts
    public var m15SecondaryFluidKind: SecondaryFluidCatalogKind = .water
    public var m15ConcentrationPercent: Double = 0.0
    public var m15CoolingDutyText: String = "80.0"
    public var m15FluidInletTempText: String = "12.0"
    public var m15FluidOutletTempText: String = "7.0"
    public var m15LoopPressureDropBarText: String = "0.8"

    private var activeTask: Task<Void, Never>?

    public init(activeModule: ModuleID) {
        self.activeModule = activeModule
    }

    public func cancelActiveCalculation() {
        activeTask?.cancel()
        activeTask = nil
    }

    public func runCalculation(env: AppEnvironment) {
        cancelActiveCalculation()
        inputValidationMessage = nil

        let module = activeModule
        let currentMode = mode
        let thermo = env.thermo
        let secondaryFluidCatalog = env.secondaryFluidCatalog
        let bitzerR410AEvaluator = env.bitzerR410AEvaluator
        let pue7Dataset = env.pue7CablesDataset
        let foodDataset = env.foodPropertiesDataset
        let rmrsDataset = env.rmrsMarineLimitsDataset
        let compressorQueryService = env.compressorQueryService
        let atm = env.unitPreferences.atmosphericReference
        let scale = env.unitPreferences.pressureScale
        let snapshot = captureSnapshot()

        isCalculating = true

        activeTask = Task { [weak self] in
            guard let self else { return }
            let computed: Result<ModuleCalculatedPayload, Error> = await Task.detached(priority: .userInitiated) {
                try Self.executeModule(
                    module: module,
                    mode: currentMode,
                    thermo: thermo,
                    secondaryFluidCatalog: secondaryFluidCatalog,
                    bitzerR410AEvaluator: bitzerR410AEvaluator,
                    pue7Dataset: pue7Dataset,
                    foodDataset: foodDataset,
                    rmrsDataset: rmrsDataset,
                    compressorQueryService: compressorQueryService,
                    atm: atm,
                    scale: scale,
                    snapshot: snapshot
                )
            }.result

            if Task.isCancelled { return }
            self.isCalculating = false
            switch computed {
            case .success(let payload):
                self.payload = payload
            case .failure(let error):
                self.inputValidationMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Snapshot & Execution

    private struct InputSnapshot: Sendable {
        let refrigerant: Refrigerant
        let tempReference: TemperatureReference
        let evapInputByPressure: Bool
        let evapTempText: String
        let evapPressureText: String
        let condInputByPressure: Bool
        let condTempText: String
        let condPressureText: String
        let superheatText: String
        let suctionLineSuperheatText: String
        let subcoolingText: String
        let coolingCapacityText: String
        let isentropicEffText: String
        let electromechanicalEffText: String

        let roomLengthText: String
        let roomWidthText: String
        let roomHeightText: String
        let chamberAirTempText: String
        let chamberRHText: String
        let ambientTempText: String
        let ambientRHText: String
        let insulationThicknessMMText: String
        let insulationConductivityText: String
        let dailyTurnoverText: String
        let storedMassText: String
        let incomingTempText: String
        let targetTempText: String
        let lightingPowerText: String
        let fanPowerText: String

        let frequencyHzText: String
        let isVfdOperation: Bool
        let parallelCount: Int

        let m04Role: M04ExchangerRole
        let m04HeatDutyKWText: String
        let m04SatTempText: String
        let m04FluidInletTempText: String
        let m04FluidOutletTempText: String
        let m04CleanUText: String

        let m05MassFlowKgHText: String
        let m05LineInnerDiaMMText: String
        let m05LineLengthMText: String
        let m05VerticalLiftMText: String

        let m06SystemChargeKgText: String
        let m06MaxDesignTempText: String

        let m07Topology: M07Topology
        let m07EvapTempText: String
        let m07CondTempText: String
        let m07CoolingCapacityKWText: String

        let m08EvapVolumeLText: String
        let m08CondVolumeLText: String
        let m08ReceiverVolumeLText: String
        let m08LiquidLineVolumeLText: String
        let m08SuctionLineVolumeLText: String

        let m09DesignLoadKWText: String
        let m09RatedCompPowerKWText: String
        let m09TariffRUBPerKWhText: String

        let m11ModeIndex: Int
        let m11SuctionPressureText: String
        let m11SuctionGasTempText: String
        let m11LiquidPressureText: String
        let m11LiquidTempText: String

        let selectedFoodProductId: String
        let m12BatchMassText: String
        let m12InitialTempText: String
        let m12TargetTempText: String
        let m12DurationHoursText: String
        let m12ChamberAirTempText: String

        let selectedM13CompressorId: String
        let m13StartingMethodIndex: Int
        let m13GridVoltageText: String
        let m13MotorNominalVoltageText: String
        let m13MotorFLAText: String
        let m13MotorMRAText: String
        let m13MotorLRAText: String
        let m13CableLengthText: String

        let m14SeawaterTempText: String
        let m14TubeMaterial: M14TubeMaterial
        let m14RollAngleText: String
        let m14PitchAngleText: String
        let m14StandbyCompressors: Int

        let m15SecondaryFluidKind: SecondaryFluidCatalogKind
        let m15ConcentrationPercent: Double
        let m15CoolingDutyText: String
        let m15FluidInletTempText: String
        let m15FluidOutletTempText: String
        let m15LoopPressureDropBarText: String
    }

    private func captureSnapshot() -> InputSnapshot {
        InputSnapshot(
            refrigerant: refrigerant,
            tempReference: tempReference,
            evapInputByPressure: evapInputByPressure,
            evapTempText: evapTempText,
            evapPressureText: evapPressureText,
            condInputByPressure: condInputByPressure,
            condTempText: condTempText,
            condPressureText: condPressureText,
            superheatText: superheatText,
            suctionLineSuperheatText: suctionLineSuperheatText,
            subcoolingText: subcoolingText,
            coolingCapacityText: coolingCapacityText,
            isentropicEffText: isentropicEffText,
            electromechanicalEffText: electromechanicalEffText,
            roomLengthText: roomLengthText,
            roomWidthText: roomWidthText,
            roomHeightText: roomHeightText,
            chamberAirTempText: chamberAirTempText,
            chamberRHText: chamberRHText,
            ambientTempText: ambientTempText,
            ambientRHText: ambientRHText,
            insulationThicknessMMText: insulationThicknessMMText,
            insulationConductivityText: insulationConductivityText,
            dailyTurnoverText: dailyTurnoverText,
            storedMassText: storedMassText,
            incomingTempText: incomingTempText,
            targetTempText: targetTempText,
            lightingPowerText: lightingPowerText,
            fanPowerText: fanPowerText,
            frequencyHzText: frequencyHzText,
            isVfdOperation: isVfdOperation,
            parallelCount: parallelCount,
            m04Role: m04Role,
            m04HeatDutyKWText: m04HeatDutyKWText,
            m04SatTempText: m04SatTempText,
            m04FluidInletTempText: m04FluidInletTempText,
            m04FluidOutletTempText: m04FluidOutletTempText,
            m04CleanUText: m04CleanUText,
            m05MassFlowKgHText: m05MassFlowKgHText,
            m05LineInnerDiaMMText: m05LineInnerDiaMMText,
            m05LineLengthMText: m05LineLengthMText,
            m05VerticalLiftMText: m05VerticalLiftMText,
            m06SystemChargeKgText: m06SystemChargeKgText,
            m06MaxDesignTempText: m06MaxDesignTempText,
            m07Topology: m07Topology,
            m07EvapTempText: m07EvapTempText,
            m07CondTempText: m07CondTempText,
            m07CoolingCapacityKWText: m07CoolingCapacityKWText,
            m08EvapVolumeLText: m08EvapVolumeLText,
            m08CondVolumeLText: m08CondVolumeLText,
            m08ReceiverVolumeLText: m08ReceiverVolumeLText,
            m08LiquidLineVolumeLText: m08LiquidLineVolumeLText,
            m08SuctionLineVolumeLText: m08SuctionLineVolumeLText,
            m09DesignLoadKWText: m09DesignLoadKWText,
            m09RatedCompPowerKWText: m09RatedCompPowerKWText,
            m09TariffRUBPerKWhText: m09TariffRUBPerKWhText,
            m11ModeIndex: m11ModeIndex,
            m11SuctionPressureText: m11SuctionPressureText,
            m11SuctionGasTempText: m11SuctionGasTempText,
            m11LiquidPressureText: m11LiquidPressureText,
            m11LiquidTempText: m11LiquidTempText,
            selectedFoodProductId: selectedFoodProductId,
            m12BatchMassText: m12BatchMassText,
            m12InitialTempText: m12InitialTempText,
            m12TargetTempText: m12TargetTempText,
            m12DurationHoursText: m12DurationHoursText,
            m12ChamberAirTempText: m12ChamberAirTempText,
            selectedM13CompressorId: selectedM13CompressorId,
            m13StartingMethodIndex: m13StartingMethodIndex,
            m13GridVoltageText: m13GridVoltageText,
            m13MotorNominalVoltageText: m13MotorNominalVoltageText,
            m13MotorFLAText: m13MotorFLAText,
            m13MotorMRAText: m13MotorMRAText,
            m13MotorLRAText: m13MotorLRAText,
            m13CableLengthText: m13CableLengthText,
            m14SeawaterTempText: m14SeawaterTempText,
            m14TubeMaterial: m14TubeMaterial,
            m14RollAngleText: m14RollAngleText,
            m14PitchAngleText: m14PitchAngleText,
            m14StandbyCompressors: m14StandbyCompressors,
            m15SecondaryFluidKind: m15SecondaryFluidKind,
            m15ConcentrationPercent: m15ConcentrationPercent,
            m15CoolingDutyText: m15CoolingDutyText,
            m15FluidInletTempText: m15FluidInletTempText,
            m15FluidOutletTempText: m15FluidOutletTempText,
            m15LoopPressureDropBarText: m15LoopPressureDropBarText
        )
    }

    private nonisolated static func parseDouble(_ s: String) -> Double? {
        Double(s.replacingOccurrences(of: ",", with: "."))
    }

    private nonisolated static func parsePressure(
        _ s: String,
        scale: PressureDisplayScale,
        atm: AtmosphericReference
    ) throws -> Pressure {
        guard let v = parseDouble(s), v.isFinite else {
            throw UnitError.nonFiniteValue(quantity: "Pressure")
        }
        switch scale {
        case .absoluteBar:
            return .absolute(try AbsolutePressure.bar(v))
        case .gaugeBar:
            return .gauge(try GaugePressure(value: v, unit: .bar, reference: atm))
        }
    }

    private nonisolated static func executeModule(
        module: ModuleID,
        mode: CalculationMode,
        thermo: any ThermoProvider,
        secondaryFluidCatalog: SecondaryFluidCatalogLoader?,
        bitzerR410AEvaluator: BitzerRatingGridEvaluator?,
        pue7Dataset: PUE7CopperCableDataset?,
        foodDataset: FoodThermalPropertiesDataset?,
        rmrsDataset: RMRSMarineLimitsDataset?,
        compressorQueryService: CompressorCatalogQueryService?,
        atm: AtmosphericReference,
        scale: PressureDisplayScale,
        snapshot: InputSnapshot
    ) throws -> ModuleCalculatedPayload {
        switch module {
        case .m01:
            let evapSpec: SaturationSpec
            if snapshot.evapInputByPressure {
                evapSpec = .pressure(try parsePressure(snapshot.evapPressureText, scale: scale, atm: atm))
            } else {
                let t0 = try Temperature.celsius(parseDouble(snapshot.evapTempText) ?? -10.0)
                evapSpec = .temperature(t0, reference: mode == .detailed ? snapshot.tempReference : nil)
            }
            let condSpec: SaturationSpec
            if snapshot.condInputByPressure {
                condSpec = .pressure(try parsePressure(snapshot.condPressureText, scale: scale, atm: atm))
            } else {
                let tc = try Temperature.celsius(parseDouble(snapshot.condTempText) ?? 40.0)
                condSpec = .temperature(tc, reference: mode == .detailed ? snapshot.tempReference : nil)
            }
            let sh = try TemperatureDelta.kelvinDelta(parseDouble(snapshot.superheatText) ?? 10.0)
            let slSh = try parseDouble(snapshot.suctionLineSuperheatText).map { try TemperatureDelta.kelvinDelta($0) }
            let sc = try TemperatureDelta.kelvinDelta(parseDouble(snapshot.subcoolingText) ?? 2.0)
            let q0 = try parseDouble(snapshot.coolingCapacityText).map { try ThermalPower.kW($0) }
            let etaI = try parseDouble(snapshot.isentropicEffText).map { try Percentage(percent: $0) }
            let etaEM = try parseDouble(snapshot.electromechanicalEffText).map { try Percentage(percent: $0) }

            let input = M01CycleInput(
                mode: mode,
                refrigerant: snapshot.refrigerant,
                evaporationSpec: evapSpec,
                condensationSpec: condSpec,
                usefulSuperheat: sh,
                suctionLineSuperheat: slSh,
                subcooling: sc,
                targetCoolingCapacity: q0,
                isentropicEfficiency: etaI,
                electromechanicalEfficiency: etaEM,
                atmosphericReference: atm
            )
            return .m01(M01CycleCalculator.calculate(input: input, thermo: thermo))

        case .m02:
            let length = try Length.meter(parseDouble(snapshot.roomLengthText) ?? 6.0)
            let width = try Length.meter(parseDouble(snapshot.roomWidthText) ?? 4.0)
            let height = try Length.meter(parseDouble(snapshot.roomHeightText) ?? 3.2)
            let tChamber = try Temperature.celsius(parseDouble(snapshot.chamberAirTempText) ?? 0.0)
            let rhChamber = try Percentage(percent: parseDouble(snapshot.chamberRHText) ?? 85.0)
            let tAmbient = try Temperature.celsius(parseDouble(snapshot.ambientTempText) ?? 32.0)
            let rhAmbient = try Percentage(percent: parseDouble(snapshot.ambientRHText) ?? 60.0)
            let insul = try Length.millimeter(parseDouble(snapshot.insulationThicknessMMText) ?? 100.0)
            let lambda = try parseDouble(snapshot.insulationConductivityText).map { try ThermalConductivity.wPerMK($0) }
            let turnover = try Mass.kg(parseDouble(snapshot.dailyTurnoverText) ?? 1500.0)
            let stored = try Mass.kg(parseDouble(snapshot.storedMassText) ?? 8000.0)
            let tIn = try Temperature.celsius(parseDouble(snapshot.incomingTempText) ?? 18.0)
            let tOut = try Temperature.celsius(parseDouble(snapshot.targetTempText) ?? 0.0)
            let lightP = try ElectricalPower.kW(parseDouble(snapshot.lightingPowerText) ?? 0.24)
            let fanP = try ElectricalPower.kW(parseDouble(snapshot.fanPowerText) ?? 0.60)

            guard let foodDataset,
                  let food = foodDataset.products.first(where: { $0.productId == snapshot.selectedFoodProductId }) ?? foodDataset.products.first else {
                throw UnitError.nonFiniteValue(quantity: "Food thermal properties dataset is unavailable.")
            }
            let productSpec = ProductThermalSpec(
                name: food.nameRU,
                specificHeatAboveFreezing: food.cpAboveFreezing,
                specificHeatBelowFreezing: food.cpBelowFreezing,
                freezingPoint: food.cryoscopicTemp,
                latentHeatOfFreezing: food.latentHeat,
                respirationHeatPerTonne: nil,
                sourceId: foodDataset.header.sourceId
            )
            let input = M02ColdRoomInput(
                mode: mode,
                length: length,
                width: width,
                height: height,
                chamberAirTemp: tChamber,
                chamberRelativeHumidity: rhChamber,
                ambientTemp: tAmbient,
                ambientRelativeHumidity: rhAmbient,
                insulationThickness: insul,
                insulationThermalConductivity: lambda,
                productDailyTurnover: turnover,
                storedProductMass: stored,
                productIncomingTemp: tIn,
                productTargetTemp: tOut,
                productSpec: productSpec,
                atmosphericReference: atm,
                lightingPower: lightP,
                evaporatorFanPower: fanP
            )
            return .m02(M02ColdRoomLoadCalculator.calculate(input: input))

        case .m03:
            let tEvap = try Temperature.celsius(parseDouble(snapshot.evapTempText) ?? -10.0)
            let tCond = try Temperature.celsius(parseDouble(snapshot.condTempText) ?? 40.0)
            let sh = try TemperatureDelta.kelvinDelta(parseDouble(snapshot.superheatText) ?? 10.0)
            let sc = try TemperatureDelta.kelvinDelta(parseDouble(snapshot.subcoolingText) ?? 2.0)
            let freq = try Frequency.hz(parseDouble(snapshot.frequencyHzText) ?? 50.0)
            let reqQ = try parseDouble(snapshot.coolingCapacityText).map { try ThermalPower.kW($0) }

            if snapshot.refrigerant == .R410A, let evaluator = bitzerR410AEvaluator {
                let request = M03BitzerGridRequest(
                    mode: mode,
                    refrigerant: .r410A,
                    evaporatingTemp: tEvap,
                    condensingTemp: tCond,
                    supplyFrequency: freq,
                    requiredCapacity: reqQ,
                    parallelCount: snapshot.parallelCount
                )
                return .m03Grid(M03BitzerGridAdapter.select(request: request, evaluator: evaluator))
            }

            let input = M03SelectionInput(
                mode: mode,
                refrigerant: snapshot.refrigerant,
                evaporatingTemp: tEvap,
                evapTempReference: mode == .detailed ? snapshot.tempReference : nil,
                condensingTemp: tCond,
                condTempReference: mode == .detailed ? snapshot.tempReference : nil,
                suctionCondition: .superheat(useful: sh, suctionLine: .zero),
                subcooling: sc,
                requiredCapacity: reqQ,
                supplyFrequency: freq,
                isVfdOperation: snapshot.isVfdOperation,
                parallelCount: snapshot.parallelCount,
                atmosphericReference: atm,
                candidates: []
            )
            return .m03(M03CompressorSelector.select(input: input, thermo: thermo))

        case .m11:
            let operation: M11Operation
            switch snapshot.m11ModeIndex {
            case 1:
                let p = try parsePressure(snapshot.evapPressureText, scale: scale, atm: atm)
                operation = .temperatureFromPressure(pressure: p, atmosphericReference: atm)
            case 2:
                let pSuc = try parsePressure(snapshot.m11SuctionPressureText, scale: scale, atm: atm)
                let tSuc = try Temperature.celsius(parseDouble(snapshot.m11SuctionGasTempText) ?? 2.0)
                let pLiq = try parsePressure(snapshot.m11LiquidPressureText, scale: scale, atm: atm)
                let tLiq = try Temperature.celsius(parseDouble(snapshot.m11LiquidTempText) ?? 38.0)
                operation = .fieldSuperheatAndSubcooling(
                    suctionPressure: pSuc,
                    suctionGasTemp: tSuc,
                    liquidPressure: pLiq,
                    liquidTemp: tLiq,
                    atmosphericReference: atm
                )
            default:
                let t = try Temperature.celsius(parseDouble(snapshot.evapTempText) ?? -10.0)
                operation = .pressureFromTemperature(
                    temperature: t,
                    reference: mode == .detailed ? snapshot.tempReference : nil,
                    atmosphericReference: atm
                )
            }
            let input = M11Input(mode: mode, refrigerant: snapshot.refrigerant, operation: operation)
            return .m11(M11RefrigerantPTCalculator().calculate(input: input, thermo: thermo))

        case .m12:
            guard let dataset = foodDataset,
                  let record = dataset.products.first(where: { $0.productId == snapshot.selectedFoodProductId }) ?? dataset.products.first else {
                throw EquipmentDatabaseError.invalidRecord(
                    "Bundled food_thermal_properties_v1.json is not loaded; refusing to substitute hardcoded food properties."
                )
            }
            let product = M12VerifiedProductProperties(
                productId: record.productId,
                name: record.nameEN,
                cpAboveFreezing: record.cpAboveFreezing,
                cpBelowFreezing: record.cpBelowFreezing,
                latentHeatOfFreezing: record.latentHeat,
                freezingTemp: record.cryoscopicTemp,
                sourceCitation: SourceCitation(
                    sourceId: dataset.header.sourceId,
                    documentCode: "\(record.sourceCitation) [\(dataset.header.verificationStatus)]"
                )
            )
            let input = M12Input(
                mode: mode,
                product: .verified(product),
                batchMass: try Mass.kg(parseDouble(snapshot.m12BatchMassText) ?? 1000.0),
                initialProductTemp: try Temperature.celsius(parseDouble(snapshot.m12InitialTempText) ?? 15.0),
                targetProductTemp: try Temperature.celsius(parseDouble(snapshot.m12TargetTempText) ?? -18.0),
                processDuration: try TimeDuration.hours(parseDouble(snapshot.m12DurationHoursText) ?? 12.0),
                chamberAirTemp: try Temperature.celsius(parseDouble(snapshot.m12ChamberAirTempText) ?? -28.0)
            )
            return .m12(M12ProductCoolingFreezingCalculator().calculate(input: input))

        case .m13:
            guard let pue7 = pue7Dataset else {
                throw EquipmentDatabaseError.invalidRecord(
                    "Bundled rf_pue7_copper_cables_v1.json is not loaded; refusing to substitute hardcoded PUE-7 cable tables."
                )
            }
            let startingMethod: M13StartingMethod
            switch snapshot.m13StartingMethodIndex {
            case 1: startingMethod = .partWinding50_50(lraFraction: nil)
            case 2: startingMethod = .starDelta
            case 3: startingMethod = .externalVFD(minHz: try Frequency.hz(25.0), maxHz: try Frequency.hz(60.0))
            default: startingMethod = .directOnLine
            }

            if !snapshot.selectedM13CompressorId.isEmpty,
               let comp = compressorQueryService?.records.first(where: { $0.compressorId == snapshot.selectedM13CompressorId }) {
                let req = M13BitzerElectricalRequest(
                    mode: mode,
                    compressor: comp,
                    lockedRotorCurrentLRA: try parseDouble(snapshot.m13MotorLRAText).flatMap { $0 > 0 ? try ElectricCurrent.amperes($0) : nil },
                    motorNominalVoltage: try Voltage.volts(parseDouble(snapshot.m13MotorNominalVoltageText) ?? 400.0),
                    gridVoltage: try Voltage.volts(parseDouble(snapshot.m13GridVoltageText) ?? 400.0),
                    supplyFrequency: try Frequency.hz(parseDouble(snapshot.frequencyHzText) ?? 50.0),
                    powerFactor: try PowerFactor(rawValue: 0.85),
                    startingMethod: startingMethod,
                    cableLineLength: try Length.meter(parseDouble(snapshot.m13CableLengthText) ?? 25.0),
                    pue7Dataset: pue7,
                    maxAllowedVoltageDrop: try Percentage(percent: 5.0),
                    ambientTempForCable: try Temperature.celsius(25.0)
                )
                return .m13(M13BitzerElectricalAdapter().calculate(request: req))
            }

            let supply = M13SupplySpec(
                phaseCount: .threePhase,
                motorNominalVoltage: try Voltage.volts(parseDouble(snapshot.m13MotorNominalVoltageText) ?? 400.0),
                gridVoltage: try Voltage.volts(parseDouble(snapshot.m13GridVoltageText) ?? 400.0),
                supplyFrequency: try Frequency.hz(parseDouble(snapshot.frequencyHzText) ?? 50.0),
                powerFactor: try PowerFactor(rawValue: 0.85)
            )
            let load = M13ElectricalLoadItem(
                id: "comp-1",
                category: .compressor,
                maxOperatingCurrentMRA: try ElectricCurrent.amperes(parseDouble(snapshot.m13MotorMRAText) ?? 22.0),
                lockedRotorCurrentLRA: try ElectricCurrent.amperes(parseDouble(snapshot.m13MotorLRAText) ?? 112.0),
                powerFactor: try PowerFactor(rawValue: 0.85),
                startingMethod: startingMethod
            )
            let conductorRows = pue7.cables.map { entry in
                M13VerifiedConductorRow(
                    crossSection: entry.crossSection,
                    material: .copper,
                    maxAmpacity: entry.maxContinuousCurrent,
                    resistivity: pue7.copperResistivity20C,
                    sourceCitation: SourceCitation(
                        sourceId: pue7.header.sourceId,
                        documentCode: "\(entry.sourceCitation) / \(pue7.resistivityStandard) [\(pue7.header.verificationStatus)]"
                    )
                )
            }
            let cable = M13CableSizingSpec(
                lineLength: try Length.meter(parseDouble(snapshot.m13CableLengthText) ?? 25.0),
                material: .copper,
                maxAllowedVoltageDrop: try Percentage(percent: 5.0),
                ambientTemp: try Temperature.celsius(25.0),
                verifiedConductorTable: conductorRows
            )
            let input = M13Input(
                mode: mode,
                supply: supply,
                loads: [load],
                cableSizing: cable
            )
            return .m13(M13ElectricalAndAutomationCalculator().calculate(input: input, thermo: thermo))

        case .m14:
            guard let rmrs = rmrsDataset else {
                throw EquipmentDatabaseError.invalidRecord(
                    "Bundled rmrs_marine_limits_v1.json is not loaded; refusing to substitute hardcoded RMRS limits."
                )
            }
            let limits = M14VerifiedMarineLimits(
                profile: .rmrsPartXII,
                maxStaticList: rmrs.rollStatic,
                maxDynamicRoll: rmrs.rollDynamic,
                maxStaticTrim: rmrs.trimStatic,
                maxDynamicPitch: rmrs.trimDynamic,
                maxDesignSeawaterTemp: rmrs.seawaterStandardTemp,
                requiredStandbyCompressors: rmrs.minStandbyCompressors,
                requiredStandbyPumps: rmrs.minStandbySeawaterPumps,
                sourceCitation: SourceCitation(
                    sourceId: rmrs.header.sourceId,
                    documentCode: "\(rmrs.sourceCitation) [\(rmrs.header.verificationStatus)]"
                )
            )
            let roll = try Angle.degrees(parseDouble(snapshot.m14RollAngleText) ?? 22.5)
            let pitch = try Angle.degrees(parseDouble(snapshot.m14PitchAngleText) ?? 7.5)
            let vessel = M14VesselDesignConditions(
                designSeawaterTemp: try Temperature.celsius(parseDouble(snapshot.m14SeawaterTempText) ?? 32.0),
                designCondensingTemp: try Temperature.celsius(42.0),
                vesselStaticList: roll,
                vesselDynamicRoll: roll,
                vesselStaticTrim: pitch,
                vesselDynamicPitch: pitch
            )
            let equip = M14EquipmentMarineCapability(
                isMarineCertifiedCompressor: true,
                hasMarineOilManagement: true,
                ratedMaxStaticList: rmrs.rollStatic,
                ratedMaxDynamicRoll: rmrs.rollDynamic,
                ratedMaxStaticTrim: rmrs.trimStatic,
                ratedMaxDynamicPitch: rmrs.trimDynamic,
                condenserTubeMaterial: snapshot.m14TubeMaterial,
                installedCompressorCount: 2,
                requiredOperatingCompressors: max(1, 2 - snapshot.m14StandbyCompressors),
                installedSeawaterPumpsCount: 2,
                requiredOperatingSeawaterPumps: 1,
                refrigerant: snapshot.refrigerant,
                machineryRoomVentilationVerified: true
            )
            let input = M14Input(
                mode: mode,
                classificationProfile: .rmrsPartXII,
                verifiedMarineLimits: limits,
                vesselConditions: vessel,
                equipment: equip
            )
            return .m14(M14MarineRefrigerationCalculator().calculate(input: input))

        case .m15:
            guard let catalog = secondaryFluidCatalog else {
                throw EquipmentDatabaseError.invalidRecord(
                    "Bundled secondary_fluids_coolprop_v1.json is not loaded; refusing to substitute hardcoded fluid properties."
                )
            }
            let tInC = parseDouble(snapshot.m15FluidInletTempText) ?? 12.0
            let tOutC = parseDouble(snapshot.m15FluidOutletTempText) ?? 7.0
            let tMean = try Temperature.celsius(0.5 * (tInC + tOutC))
            let concPct = snapshot.m15SecondaryFluidKind == .water ? 0.0 : snapshot.m15ConcentrationPercent
            let eval = try catalog.evaluate(
                fluidKind: snapshot.m15SecondaryFluidKind,
                concentration: try Percentage(percent: concPct),
                temperature: tMean
            )
            let mappedKind: M15SecondaryFluidKind
            switch eval.fluidKind {
            case .water: mappedKind = .water
            case .meg: mappedKind = .ethyleneGlycol
            case .mpg: mappedKind = .propyleneGlycol
            }
            let fluidProps = M15VerifiedSecondaryFluidPoint(
                fluidKind: mappedKind,
                concentration: eval.concentration,
                density: eval.density,
                specificHeatCapacity: eval.specificHeatCapacity,
                dynamicViscosity: eval.dynamicViscosity,
                thermalConductivity: eval.thermalConductivity,
                freezeTemp: eval.freezeTemp,
                minValidTemp: eval.minValidTemp,
                maxValidTemp: eval.maxValidTemp,
                sourceCitation: SourceCitation(
                    sourceId: eval.provenance.sourceId,
                    documentCode: eval.provenance.documentCode
                )
            )
            let input = M15Input(
                mode: mode,
                refrigerant: snapshot.refrigerant,
                evaporatingTemp: try Temperature.celsius(parseDouble(snapshot.evapTempText) ?? 2.0),
                condensingTemp: try Temperature.celsius(parseDouble(snapshot.condTempText) ?? 40.0),
                tempReference: mode == .detailed ? snapshot.tempReference : nil,
                evaporatorMaterial: .stainlessSteel,
                secondaryFluid: M15SecondaryFluidInput(
                    inletTemp: try Temperature.celsius(tInC),
                    outletTemp: try Temperature.celsius(tOutC),
                    verifiedProperties: fluidProps
                ),
                coolingDuty: try ThermalPower.kW(parseDouble(snapshot.m15CoolingDutyText) ?? 80.0),
                hydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta.bar(0.35),
                    externalLoopPressureDrop: try PressureDelta.bar(parseDouble(snapshot.m15LoopPressureDropBarText) ?? 0.8),
                    pumpEfficiency: mode == .detailed ? try Percentage(percent: 72.0) : nil,
                    motorEfficiency: mode == .detailed ? try Percentage(percent: 90.0) : nil
                )
            )
            return .m15(M15ChillerAndIndustrialCalculator().calculate(input: input, thermo: thermo))

        case .m04:
            let input = M04HeatExchangerInput(
                mode: mode,
                role: snapshot.m04Role,
                refrigerant: snapshot.refrigerant,
                saturationTemp: try Temperature.celsius(parseDouble(snapshot.m04SatTempText) ?? 42.0),
                tempReference: mode == .detailed ? snapshot.tempReference : nil,
                heatDuty: .direct(try ThermalPower.kW(parseDouble(snapshot.m04HeatDutyKWText) ?? 20.0)),
                secondaryFluid: M04SecondaryFluidSpec(
                    inletTemp: try Temperature.celsius(parseDouble(snapshot.m04FluidInletTempText) ?? 30.0),
                    outletTemp: try Temperature.celsius(parseDouble(snapshot.m04FluidOutletTempText) ?? 36.0)
                ),
                cleanOverallU: try parseDouble(snapshot.m04CleanUText).map { try HeatTransferCoeff.wPerM2K($0) }
            )
            return .m04(M04HeatExchangerCalculator.calculate(input: input, thermo: thermo))

        case .m05:
            let t0 = try Temperature.celsius(parseDouble(snapshot.evapTempText) ?? -10.0)
            let tc = try Temperature.celsius(parseDouble(snapshot.condTempText) ?? 40.0)
            let sh = try TemperatureDelta.kelvinDelta(parseDouble(snapshot.superheatText) ?? 10.0)
            let sc = try TemperatureDelta.kelvinDelta(parseDouble(snapshot.subcoolingText) ?? 2.0)
            let suction = try thermo.suctionVaporState(
                refrigerant: snapshot.refrigerant,
                evaporatingTemp: t0,
                reference: snapshot.tempReference,
                superheat: sh
            )
            let condSat = try thermo.saturationPressures(
                refrigerant: snapshot.refrigerant,
                at: tc,
                reference: snapshot.tempReference
            )
            let discharge = try thermo.isentropicCompression(
                refrigerant: snapshot.refrigerant,
                suctionState: suction,
                dischargePressure: condSat.pressure
            )
            let liquid = try thermo.subcooledLiquidState(
                refrigerant: snapshot.refrigerant,
                condensingTemp: tc,
                reference: snapshot.tempReference,
                subcooling: sc
            )
            let line = M05LineSpec(
                id: "suction-main",
                role: .suction,
                material: snapshot.refrigerant.isCopperCompatible ? .copper : .steel,
                innerDiameter: try Length.millimeter(parseDouble(snapshot.m05LineInnerDiaMMText) ?? 22.0),
                straightLength: try Length.meter(parseDouble(snapshot.m05LineLengthMText) ?? 15.0),
                verticalLift: try Length.meter(parseDouble(snapshot.m05VerticalLiftMText) ?? 3.0)
            )
            let input = M05ExpansionAndPipingInput(
                mode: mode,
                refrigerant: snapshot.refrigerant,
                massFlow: try MassFlow.kgPerHour(parseDouble(snapshot.m05MassFlowKgHText) ?? 360.0),
                suctionState: suction,
                dischargeState: discharge,
                liquidState: liquid,
                lines: [line]
            )
            return .m05(M05ExpansionAndPipingCalculator.calculate(input: input, thermo: thermo))

        case .m06:
            let input = M06VesselsInput(
                mode: mode,
                refrigerant: snapshot.refrigerant,
                systemRefrigerantCharge: try Mass.kg(parseDouble(snapshot.m06SystemChargeKgText) ?? 12.0),
                maxDesignTemp: try Temperature.celsius(parseDouble(snapshot.m06MaxDesignTempText) ?? 50.0),
                atmosphericReference: atm
            )
            return .m06(M06VesselsAndOilCalculator.calculate(input: input, thermo: thermo))

        case .m07:
            let input = M07TwoStageInput(
                mode: mode,
                topology: snapshot.m07Topology,
                refrigerant: snapshot.refrigerant,
                evaporatingTemp: try Temperature.celsius(parseDouble(snapshot.m07EvapTempText) ?? -35.0),
                evapTempReference: mode == .detailed ? snapshot.tempReference : nil,
                condensingTemp: try Temperature.celsius(parseDouble(snapshot.m07CondTempText) ?? 40.0),
                condTempReference: mode == .detailed ? snapshot.tempReference : nil,
                usefulSuperheat: try TemperatureDelta.kelvinDelta(parseDouble(snapshot.superheatText) ?? 10.0),
                condenserSubcooling: try TemperatureDelta.kelvinDelta(parseDouble(snapshot.subcoolingText) ?? 2.0),
                targetCoolingCapacity: try ThermalPower.kW(parseDouble(snapshot.m07CoolingCapacityKWText) ?? 25.0)
            )
            return .m07(M07TwoStageAndEcoCalculator.calculate(input: input, thermo: thermo))

        case .m08:
            let charge = M08ChargeSpec(
                refrigerant: snapshot.refrigerant,
                evaporatingTemp: try Temperature.celsius(parseDouble(snapshot.evapTempText) ?? -10.0),
                condensingTemp: try Temperature.celsius(parseDouble(snapshot.condTempText) ?? 40.0),
                evapTempReference: mode == .detailed ? snapshot.tempReference : nil,
                condTempReference: mode == .detailed ? snapshot.tempReference : nil,
                usefulSuperheat: try TemperatureDelta.kelvinDelta(parseDouble(snapshot.superheatText) ?? 10.0),
                subcooling: try TemperatureDelta.kelvinDelta(parseDouble(snapshot.subcoolingText) ?? 2.0),
                evaporatorVolume: try Volume.liter(parseDouble(snapshot.m08EvapVolumeLText) ?? 8.0),
                condenserVolume: try Volume.liter(parseDouble(snapshot.m08CondVolumeLText) ?? 10.0),
                receiverVolume: try Volume.liter(parseDouble(snapshot.m08ReceiverVolumeLText) ?? 15.0),
                liquidLineVolume: try Volume.liter(parseDouble(snapshot.m08LiquidLineVolumeLText) ?? 2.5),
                suctionLineVolume: try Volume.liter(parseDouble(snapshot.m08SuctionLineVolumeLText) ?? 6.0)
            )
            let input = M08Input(mode: mode, chargeSpec: charge)
            return .m08(M08ChargeAndRetrofitCalculator.calculate(input: input, thermo: thermo))

        case .m09:
            let bins = [
                M09TemperatureBin(id: "winter", label: "Winter", ambientTemp: try Temperature.celsius(-10.0), duration: try TimeDuration.hours(2200.0)),
                M09TemperatureBin(id: "shoulder", label: "Spring/Autumn", ambientTemp: try Temperature.celsius(10.0), duration: try TimeDuration.hours(4360.0)),
                M09TemperatureBin(id: "summer", label: "Summer", ambientTemp: try Temperature.celsius(28.0), duration: try TimeDuration.hours(2200.0))
            ]
            let load = M09CoolingLoadProfile.constant(try ThermalPower.kW(parseDouble(snapshot.m09DesignLoadKWText) ?? 15.0))
            let comp = M09CompressorSystemSpec.parametricEnvelope(
                ratedCoolingCapacity: try ThermalPower.kW((parseDouble(snapshot.m09DesignLoadKWText) ?? 15.0) * 1.15),
                ratedCompressorPower: try ElectricalPower.kW(parseDouble(snapshot.m09RatedCompPowerKWText) ?? 5.5),
                condenserApproachDT: try TemperatureDelta.kelvinDelta(10.0),
                minAllowedCondensingTemp: try Temperature.celsius(20.0),
                maxAllowedCondensingTemp: try Temperature.celsius(55.0),
                hasHeadPressureControl: true,
                minControlledCondensingTemp: try Temperature.celsius(25.0)
            )
            let tariff = M09ElectricityTariff.flat(
                rate: try EnergyCostRate(perKWh: parseDouble(snapshot.m09TariffRUBPerKWhText) ?? 7.50, currency: .rub)
            )
            let input = M09Input(
                mode: mode,
                bins: bins,
                loadProfile: load,
                compressorSystem: comp,
                tariff: tariff,
                expectedAnnualHours: try TimeDuration.hours(8760.0)
            )
            return .m09(M09EnergyAndCostCalculator.calculate(input: input, thermo: thermo))

        case .m10:
            throw UnitError.nonFiniteValue(quantity: "Use Projects tab for M10 BOM composition.")
        }
    }

    // MARK: - M05 EN 12735-1 Copper Pipe Auto-Sizing Advisor

    private struct PipeSizingSnapshot: Sendable {
        let mode: CalculationMode
        let refrigerant: Refrigerant
        let role: M05LineRole
        let tempReference: TemperatureReference
        let evapTempText: String
        let condTempText: String
        let superheatText: String
        let subcoolingText: String
        let massFlowKgHText: String
        let lineLengthMText: String
        let verticalLiftMText: String
    }

    public func runPipeSizingAdvisor(env: AppEnvironment) {
        m05PipeSizingError = nil
        m05PipeSizingResult = nil

        let thermo = env.thermo
        let snapshot = PipeSizingSnapshot(
            mode: mode,
            refrigerant: refrigerant,
            role: m05PipeSizingRole,
            tempReference: tempReference,
            evapTempText: evapTempText,
            condTempText: condTempText,
            superheatText: superheatText,
            subcoolingText: subcoolingText,
            massFlowKgHText: m05MassFlowKgHText,
            lineLengthMText: m05LineLengthMText,
            verticalLiftMText: m05VerticalLiftMText
        )

        isRunningPipeSizing = true
        Task { [weak self] in
            guard let self else { return }
            let outcome: Result<CalculationResult<PipeSizingRecommendationOutput>, Error> = await Task.detached(priority: .userInitiated) {
                guard let t0Val = Self.parseDouble(snapshot.evapTempText),
                      let tcVal = Self.parseDouble(snapshot.condTempText),
                      let shVal = Self.parseDouble(snapshot.superheatText),
                      let scVal = Self.parseDouble(snapshot.subcoolingText),
                      let mfVal = Self.parseDouble(snapshot.massFlowKgHText),
                      let lenVal = Self.parseDouble(snapshot.lineLengthMText),
                      let liftVal = Self.parseDouble(snapshot.verticalLiftMText) else {
                    throw UnitError.nonFiniteValue(quantity: "M05 Pipe Sizing parameters")
                }

                let t0 = try Temperature.celsius(t0Val)
                let tc = try Temperature.celsius(tcVal)
                let sh = try TemperatureDelta.kelvinDelta(shVal)
                let sc = try TemperatureDelta.kelvinDelta(scVal)
                let suction = try thermo.suctionVaporState(
                    refrigerant: snapshot.refrigerant,
                    evaporatingTemp: t0,
                    reference: snapshot.tempReference,
                    superheat: sh
                )
                let condSat = try thermo.saturationPressures(
                    refrigerant: snapshot.refrigerant,
                    at: tc,
                    reference: snapshot.tempReference
                )
                let discharge = try thermo.isentropicCompression(
                    refrigerant: snapshot.refrigerant,
                    suctionState: suction,
                    dischargePressure: condSat.pressure
                )
                let liquid = try thermo.subcooledLiquidState(
                    refrigerant: snapshot.refrigerant,
                    condensingTemp: tc,
                    reference: snapshot.tempReference,
                    subcooling: sc
                )
                let req = PipeSizingRequest(
                    mode: snapshot.mode,
                    refrigerant: snapshot.refrigerant,
                    role: snapshot.role,
                    massFlow: try MassFlow.kgPerHour(mfVal),
                    suctionState: suction,
                    dischargeState: discharge,
                    liquidState: liquid,
                    straightLength: try Length.meter(lenVal),
                    verticalLift: try Length.meter(liftVal)
                )
                return PipeSizingAdvisor.recommendStandardCopperPipe(request: req, thermo: thermo)
            }.result

            self.isRunningPipeSizing = false
            switch outcome {
            case .success(let res):
                self.m05PipeSizingResult = res
                if res.status != .blocked, let rec = res.output {
                    self.m05LineInnerDiaMMText = String(format: "%.2f", rec.recommendedSize.innerDiameter.value(in: .millimeter))
                }
            case .failure(let err):
                self.m05PipeSizingError = err.localizedDescription
            }
        }
    }
}
