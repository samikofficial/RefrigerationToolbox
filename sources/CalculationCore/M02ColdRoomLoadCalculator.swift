import CoreUnits
import Foundation

/// Verified thermophysical properties of a stored/cooled product supplied by caller or `EquipmentDatabase`.
/// Zero fabricated product constants reside inside `CalculationCore` (AGENTS.md §2.1).
public struct ProductThermalSpec: Sendable, Hashable, Codable {
    public let name: String
    public let specificHeatAboveFreezing: SpecificHeatCapacity
    public let specificHeatBelowFreezing: SpecificHeatCapacity?
    public let freezingPoint: Temperature?
    public let latentHeatOfFreezing: Enthalpy?
    /// Metabolic respiration heat per 1 tonne (`1000 kg`) of stored product (W per tonne -> `ThermalPower`).
    public let respirationHeatPerTonne: ThermalPower?
    public let sourceId: String

    public init(
        name: String,
        specificHeatAboveFreezing: SpecificHeatCapacity,
        specificHeatBelowFreezing: SpecificHeatCapacity? = nil,
        freezingPoint: Temperature? = nil,
        latentHeatOfFreezing: Enthalpy? = nil,
        respirationHeatPerTonne: ThermalPower? = nil,
        sourceId: String
    ) {
        self.name = name
        self.specificHeatAboveFreezing = specificHeatAboveFreezing
        self.specificHeatBelowFreezing = specificHeatBelowFreezing
        self.freezingPoint = freezingPoint
        self.latentHeatOfFreezing = latentHeatOfFreezing
        self.respirationHeatPerTonne = respirationHeatPerTonne
        self.sourceId = sourceId
    }
}

/// Explicitly typed doorway infiltration parameters for ASHRAE Handbook — Refrigeration Ch. 24
/// (Gosney & Olama 1975) air-exchange calculation across an open cold-room door.
public struct M02DoorInfiltrationSpec: Sendable, Hashable, Codable {
    public let doorHeight: Length
    public let doorWidth: Length
    public let openDurationPerDay: TimeDuration
    public let curtainEffectiveness: Percentage

    public init(
        doorHeight: Length,
        doorWidth: Length,
        openDurationPerDay: TimeDuration,
        curtainEffectiveness: Percentage
    ) {
        self.doorHeight = doorHeight
        self.doorWidth = doorWidth
        self.openDurationPerDay = openDurationPerDay
        self.curtainEffectiveness = curtainEffectiveness
    }
}

/// Explicitly typed envelope surface for per-element Q1 transmission heat load
/// (SP 109.13330 / ASHRAE Handbook — Refrigeration Ch. 24: walls, roof, floor).
public struct M02EnvelopeSurfaceSpec: Sendable, Hashable, Codable {
    public let label: String
    public let area: Area
    public let uValue: HeatTransferCoeff
    public let outsideTemp: Temperature
    public let solarFactor: DimensionlessRatio

    public init(
        label: String,
        area: Area,
        uValue: HeatTransferCoeff,
        outsideTemp: Temperature,
        solarFactor: DimensionlessRatio
    ) {
        self.label = label
        self.area = area
        self.uValue = uValue
        self.outsideTemp = outsideTemp
        self.solarFactor = solarFactor
    }
}

/// Strictly typed inputs for `M02` Cold Room Heat Load (RF profile: SP 109.13330 / SP 131.13330).
public struct M02ColdRoomInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let length: Length
    public let width: Length
    public let height: Length
    public let chamberAirTemp: Temperature
    public let chamberRelativeHumidity: Percentage
    public let ambientTemp: Temperature
    public let ambientRelativeHumidity: Percentage
    public let floorAmbientTemp: Temperature?
    public let insulatedFloor: Bool
    public let insulationThickness: Length
    public let insulationThermalConductivity: ThermalConductivity?
    public let surfaceFilmResistanceCoeff: HeatTransferCoeff?
    public let solarRadiationFactor: DimensionlessRatio?
    public let envelopeSurfaces: [M02EnvelopeSurfaceSpec]?

    public let productDailyTurnover: Mass
    public let storedProductMass: Mass
    public let productIncomingTemp: Temperature
    public let productTargetTemp: Temperature
    public let productCoolingTime: TimeDuration?
    public let productSpec: ProductThermalSpec

    public let airChangesPerDay: AirChangeRate?
    public let doorInfiltration: M02DoorInfiltrationSpec?
    public let atmosphericReference: AtmosphericReference

    public let lightingPower: ElectricalPower
    public let lightingHoursPerDay: TimeDuration?
    public let evaporatorFanPower: ElectricalPower
    public let peopleCount: Int
    public let peopleHoursPerDay: TimeDuration?
    public let heatPerPerson: ThermalPower?

    public let defrostPower: ElectricalPower?
    public let defrostCyclesPerDay: Int?
    public let defrostDurationPerCycle: TimeDuration?
    public let defrostHeatFractionToRoom: Percentage?

    public let compressorRuntimeHoursPerDay: TimeDuration?
    public let safetyFactor: Percentage?
    public let allowWinterHeatLossCredit: Bool

    public init(
        mode: CalculationMode,
        length: Length,
        width: Length,
        height: Length,
        chamberAirTemp: Temperature,
        chamberRelativeHumidity: Percentage,
        ambientTemp: Temperature,
        ambientRelativeHumidity: Percentage,
        floorAmbientTemp: Temperature? = nil,
        insulatedFloor: Bool = true,
        insulationThickness: Length,
        insulationThermalConductivity: ThermalConductivity? = nil,
        surfaceFilmResistanceCoeff: HeatTransferCoeff? = nil,
        solarRadiationFactor: DimensionlessRatio? = nil,
        envelopeSurfaces: [M02EnvelopeSurfaceSpec]? = nil,
        productDailyTurnover: Mass,
        storedProductMass: Mass,
        productIncomingTemp: Temperature,
        productTargetTemp: Temperature,
        productCoolingTime: TimeDuration? = nil,
        productSpec: ProductThermalSpec,
        airChangesPerDay: AirChangeRate? = nil,
        doorInfiltration: M02DoorInfiltrationSpec? = nil,
        atmosphericReference: AtmosphericReference = .standardSeaLevel,
        lightingPower: ElectricalPower,
        lightingHoursPerDay: TimeDuration? = nil,
        evaporatorFanPower: ElectricalPower,
        peopleCount: Int = 0,
        peopleHoursPerDay: TimeDuration? = nil,
        heatPerPerson: ThermalPower? = nil,
        defrostPower: ElectricalPower? = nil,
        defrostCyclesPerDay: Int? = nil,
        defrostDurationPerCycle: TimeDuration? = nil,
        defrostHeatFractionToRoom: Percentage? = nil,
        compressorRuntimeHoursPerDay: TimeDuration? = nil,
        safetyFactor: Percentage? = nil,
        allowWinterHeatLossCredit: Bool = false
    ) {
        self.mode = mode
        self.length = length
        self.width = width
        self.height = height
        self.chamberAirTemp = chamberAirTemp
        self.chamberRelativeHumidity = chamberRelativeHumidity
        self.ambientTemp = ambientTemp
        self.ambientRelativeHumidity = ambientRelativeHumidity
        self.floorAmbientTemp = floorAmbientTemp
        self.insulatedFloor = insulatedFloor
        self.insulationThickness = insulationThickness
        self.insulationThermalConductivity = insulationThermalConductivity
        self.surfaceFilmResistanceCoeff = surfaceFilmResistanceCoeff
        self.solarRadiationFactor = solarRadiationFactor
        self.envelopeSurfaces = envelopeSurfaces
        self.productDailyTurnover = productDailyTurnover
        self.storedProductMass = storedProductMass
        self.productIncomingTemp = productIncomingTemp
        self.productTargetTemp = productTargetTemp
        self.productCoolingTime = productCoolingTime
        self.productSpec = productSpec
        self.airChangesPerDay = airChangesPerDay
        self.doorInfiltration = doorInfiltration
        self.atmosphericReference = atmosphericReference
        self.lightingPower = lightingPower
        self.lightingHoursPerDay = lightingHoursPerDay
        self.evaporatorFanPower = evaporatorFanPower
        self.peopleCount = peopleCount
        self.peopleHoursPerDay = peopleHoursPerDay
        self.heatPerPerson = heatPerPerson
        self.defrostPower = defrostPower
        self.defrostCyclesPerDay = defrostCyclesPerDay
        self.defrostDurationPerCycle = defrostDurationPerCycle
        self.defrostHeatFractionToRoom = defrostHeatFractionToRoom
        self.compressorRuntimeHoursPerDay = compressorRuntimeHoursPerDay
        self.safetyFactor = safetyFactor
        self.allowWinterHeatLossCredit = allowWinterHeatLossCredit
    }
}

/// Strictly typed outputs of `M02` Cold Room Heat Load.
public struct M02ColdRoomOutput: Sendable, Hashable, Codable {
    public let chamberVolume: Volume
    public let floorArea: Area
    public let envelopeArea: Area
    public let wallUValue: HeatTransferCoeff

    /// Raw algebraic transmission heat flow (`< 0` in winter when ambient < chamberAirTemp).
    public let q1RawTransmission: ThermalPower
    /// Design transmission load used in equipment sizing (`>= 0` unless `allowWinterHeatLossCredit == true`).
    public let q1Transmission: ThermalPower
    public let q2ProductCooling: ThermalPower
    public let q2Respiration: ThermalPower
    public let q3Infiltration: ThermalPower
    public let q4Operational: ThermalPower
    public let q5Defrost: ThermalPower

    public let totalChamberHeatLoad: ThermalPower
    public let runtimeRatioKrv: DimensionlessRatio
    public let requiredEquipmentCapacity: ThermalPower

    public init(
        chamberVolume: Volume,
        floorArea: Area,
        envelopeArea: Area,
        wallUValue: HeatTransferCoeff,
        q1RawTransmission: ThermalPower,
        q1Transmission: ThermalPower,
        q2ProductCooling: ThermalPower,
        q2Respiration: ThermalPower,
        q3Infiltration: ThermalPower,
        q4Operational: ThermalPower,
        q5Defrost: ThermalPower,
        totalChamberHeatLoad: ThermalPower,
        runtimeRatioKrv: DimensionlessRatio,
        requiredEquipmentCapacity: ThermalPower
    ) {
        self.chamberVolume = chamberVolume
        self.floorArea = floorArea
        self.envelopeArea = envelopeArea
        self.wallUValue = wallUValue
        self.q1RawTransmission = q1RawTransmission
        self.q1Transmission = q1Transmission
        self.q2ProductCooling = q2ProductCooling
        self.q2Respiration = q2Respiration
        self.q3Infiltration = q3Infiltration
        self.q4Operational = q4Operational
        self.q5Defrost = q5Defrost
        self.totalChamberHeatLoad = totalChamberHeatLoad
        self.runtimeRatioKrv = runtimeRatioKrv
        self.requiredEquipmentCapacity = requiredEquipmentCapacity
    }
}

/// `M02` Cold Room Heat Load Calculator (RF profile).
public enum M02ColdRoomLoadCalculator {
    public static func calculate(input: M02ColdRoomInput) -> CalculationResult<M02ColdRoomOutput> {
        var trace = TraceBuilder(moduleId: .m02, mode: input.mode)

        trace.addInput("dimensions", label: "Chamber L × W × H", value: "\(input.length.value(in: .meter)) × \(input.width.value(in: .meter)) × \(input.height.value(in: .meter)) m")
        trace.addInput("chamberAirTemp", label: "Chamber air temperature", value: "\(input.chamberAirTemp.value(in: .celsius)) °C")
        trace.addInput("ambientTemp", label: "Ambient temperature", value: "\(input.ambientTemp.value(in: .celsius)) °C")
        trace.addInput("product", label: "Product", value: input.productSpec.name)
        trace.addInput("productDailyTurnover", label: "Daily turnover", value: "\(input.productDailyTurnover.value(in: .kilogram)) kg/day")

        trace.addSource(
            SourceCitation(
                sourceId: input.productSpec.sourceId,
                documentCode: "Product thermal properties (\(input.productSpec.name))"
            )
        )
        trace.addSource(
            SourceCitation(
                sourceId: "rf-sp109-sp131-methodology",
                documentCode: "СП 109.13330 / СП 131.13330 (Q1..Q5 heat balance methodology)",
                sectionOrPage: "01-ten-modules-spec.md §2"
            )
        )

        // 1. Validate geometric and domain invariants
        let lM = input.length.value(in: .meter)
        let wM = input.width.value(in: .meter)
        let hM = input.height.value(in: .meter)
        if lM <= 0.0 || wM <= 0.0 || hM <= 0.0 {
            trace.addBlocker(code: "M02_INVALID_DIMENSIONS", message: "Chamber length, width, and height must all be > 0 m.")
        }
        if input.insulationThickness.value(in: .meter) <= 0.0 {
            trace.addBlocker(code: "M02_INVALID_INSULATION", message: "insulationThickness must be > 0 m.", parameter: "insulationThickness")
        }
        if input.peopleCount < 0 {
            trace.addBlocker(code: "M02_NEGATIVE_PEOPLE", message: "peopleCount cannot be negative.", parameter: "peopleCount")
        }
        if input.productDailyTurnover.value(in: .kilogram) > 0.0 && input.productIncomingTemp < input.productTargetTemp {
            trace.addBlocker(
                code: "M02_INVALID_PRODUCT_TEMPS",
                message: "productIncomingTemp (\(input.productIncomingTemp.value(in: .celsius)) °C) cannot be lower than productTargetTemp (\(input.productTargetTemp.value(in: .celsius)) °C) during cooling.",
                parameter: "productIncomingTemp"
            )
        }

        // 2. Resolve Fast Mode explicit assumptions vs Detailed Mode required parameters
        let resolvedFloorTemp: Temperature
        let resolvedLambda: ThermalConductivity
        let resolvedCoolingTime: TimeDuration
        let resolvedAirChanges: AirChangeRate
        let resolvedLightingHours: TimeDuration
        let resolvedPeopleHours: TimeDuration
        let resolvedHeatPerPerson: ThermalPower
        let resolvedRuntimeHours: TimeDuration
        let resolvedSafetyPct: Percentage

        do {
            let volM3 = lM * wM * hM

            if let tFloor = input.floorAmbientTemp {
                resolvedFloorTemp = tFloor
            } else if input.mode == .fast {
                resolvedFloorTemp = try Temperature.celsius(10.0)
                trace.addAssumption(
                    parameter: "floorAmbientTemp",
                    value: "10.0 °C",
                    justification: "Standard sub-floor / ground temperature under insulated cold-room floor in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §2 / Coolselector Cold Room baseline"
                )
            } else {
                resolvedFloorTemp = input.ambientTemp
                trace.addBlocker(code: "M02_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit floorAmbientTemp.", parameter: "floorAmbientTemp")
            }

            if let lam = input.insulationThermalConductivity {
                resolvedLambda = lam
            } else if input.mode == .fast {
                resolvedLambda = try ThermalConductivity.wPerMK(0.022)
                trace.addAssumption(
                    parameter: "insulationThermalConductivity",
                    value: "0.022 W/(m·K)",
                    justification: "Standard polyurethane (PUR/PIR) sandwich panel thermal conductivity in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §2"
                )
            } else {
                resolvedLambda = try ThermalConductivity.wPerMK(0.022)
                trace.addBlocker(code: "M02_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit insulationThermalConductivity.", parameter: "insulationThermalConductivity")
            }

            if let cTime = input.productCoolingTime {
                resolvedCoolingTime = cTime
            } else if input.mode == .fast {
                resolvedCoolingTime = try TimeDuration.hours(24.0)
                trace.addAssumption(
                    parameter: "productCoolingTime",
                    value: "24.0 h",
                    justification: "Daily turnover averaged over 24 h cooling period in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §2"
                )
            } else {
                resolvedCoolingTime = try TimeDuration.hours(24.0)
                trace.addBlocker(code: "M02_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit productCoolingTime.", parameter: "productCoolingTime")
            }
            if resolvedCoolingTime.value(in: .second) <= 0.0 {
                trace.addBlocker(code: "M02_NON_POSITIVE_COOLING_TIME", message: "productCoolingTime must be > 0.", parameter: "productCoolingTime")
            }

            if let door = input.doorInfiltration {
                let dH = door.doorHeight.value(in: .meter)
                let dW = door.doorWidth.value(in: .meter)
                let openH = door.openDurationPerDay.value(in: .hour)
                let effPct = door.curtainEffectiveness.percent
                if !(dH.isFinite && dH > 0.0 && dW.isFinite && dW > 0.0) {
                    trace.addBlocker(code: "M02_INVALID_DOOR_GEOMETRY", message: "doorInfiltration height and width must be > 0 m.", parameter: "doorInfiltration")
                }
                if !(openH.isFinite && openH >= 0.0 && openH <= 24.0) {
                    trace.addBlocker(code: "M02_INVALID_DOOR_OPEN_TIME", message: "doorInfiltration openDurationPerDay must be in 0...24 h.", parameter: "doorInfiltration")
                }
                if !(effPct.isFinite && effPct >= 0.0 && effPct <= 95.0) {
                    trace.addBlocker(code: "M02_INVALID_CURTAIN_EFFECTIVENESS", message: "doorInfiltration curtainEffectiveness must be in 0...95 %.", parameter: "doorInfiltration")
                }
                resolvedAirChanges = try input.airChangesPerDay ?? AirChangeRate.perDay(0.0)
            } else if let ach = input.airChangesPerDay {
                resolvedAirChanges = ach
            } else if input.mode == .fast {
                let ratePerDay: Double
                if volM3 <= 20.0 {
                    ratePerDay = 12.0
                } else if volM3 <= 100.0 {
                    ratePerDay = 8.0
                } else {
                    ratePerDay = 5.0
                }
                resolvedAirChanges = try AirChangeRate.perDay(ratePerDay)
                trace.addAssumption(
                    parameter: "airChangesPerDay",
                    value: "\(ratePerDay) 1/day",
                    justification: "3-tier volume-based infiltration table (<=20 m³: 12/day, <=100 m³: 8/day, >100 m³: 5/day) in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §2"
                )
            } else {
                resolvedAirChanges = try AirChangeRate.perDay(0.0)
                trace.addBlocker(code: "M02_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit airChangesPerDay.", parameter: "airChangesPerDay")
            }

            if let lHours = input.lightingHoursPerDay {
                resolvedLightingHours = lHours
            } else if input.mode == .fast {
                resolvedLightingHours = try TimeDuration.hours(2.0)
                trace.addAssumption(
                    parameter: "lightingHoursPerDay",
                    value: "2.0 h/day",
                    justification: "Standard cold-room operational lighting duration (2 h/day) in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §2"
                )
            } else {
                resolvedLightingHours = try TimeDuration.hours(0.0)
                trace.addBlocker(code: "M02_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit lightingHoursPerDay.", parameter: "lightingHoursPerDay")
            }

            if input.peopleCount > 0 {
                if let pHours = input.peopleHoursPerDay {
                    resolvedPeopleHours = pHours
                } else if input.mode == .fast {
                    resolvedPeopleHours = try TimeDuration.hours(2.0)
                    trace.addAssumption(
                        parameter: "peopleHoursPerDay",
                        value: "2.0 h/day",
                        justification: "Standard personnel presence inside chamber (2 h/day) in Fast Mode.",
                        normativeBasis: "01-ten-modules-spec.md §2"
                    )
                } else {
                    resolvedPeopleHours = try TimeDuration.hours(0.0)
                    trace.addBlocker(code: "M02_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit peopleHoursPerDay when peopleCount > 0.", parameter: "peopleHoursPerDay")
                }

                if let hPerson = input.heatPerPerson {
                    resolvedHeatPerPerson = hPerson
                } else if input.mode == .fast {
                    resolvedHeatPerPerson = try ThermalPower.watt(270.0)
                    trace.addAssumption(
                        parameter: "heatPerPerson",
                        value: "270 W/person",
                        justification: "Standard metabolic heat dissipation per worker in refrigerated space in Fast Mode.",
                        normativeBasis: "01-ten-modules-spec.md §2"
                    )
                } else {
                    resolvedHeatPerPerson = .zero
                    trace.addBlocker(code: "M02_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit heatPerPerson when peopleCount > 0.", parameter: "heatPerPerson")
                }
            } else {
                resolvedPeopleHours = try TimeDuration.hours(0.0)
                resolvedHeatPerPerson = .zero
            }

            if let rt = input.compressorRuntimeHoursPerDay {
                resolvedRuntimeHours = rt
            } else if input.mode == .fast {
                let defaultHours = input.chamberAirTemp.value(in: .celsius) >= 0.0 ? 18.0 : 20.0
                resolvedRuntimeHours = try TimeDuration.hours(defaultHours)
                trace.addAssumption(
                    parameter: "compressorRuntimeHoursPerDay",
                    value: "\(defaultHours) h/day",
                    justification: "Standard compressor runtime (18 h/day medium temp >= 0 °C, 20 h/day low temp < 0 °C) in Fast Mode.",
                    normativeBasis: "01-ten-modules-spec.md §2"
                )
            } else {
                resolvedRuntimeHours = try TimeDuration.hours(18.0)
                trace.addBlocker(code: "M02_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit compressorRuntimeHoursPerDay.", parameter: "compressorRuntimeHoursPerDay")
            }

            let rtHours = resolvedRuntimeHours.value(in: .hour)
            if rtHours <= 0.0 || rtHours > 24.0 {
                trace.addBlocker(
                    code: "M02_INVALID_RUNTIME_HOURS",
                    message: "compressorRuntimeHoursPerDay (\(rtHours) h) must be within (0, 24] h.",
                    parameter: "compressorRuntimeHoursPerDay"
                )
            }

            if let sf = input.safetyFactor {
                resolvedSafetyPct = sf
            } else if input.mode == .fast {
                resolvedSafetyPct = try Percentage(percent: 0.0)
                trace.addAssumption(
                    parameter: "safetyFactor",
                    value: "0 %",
                    justification: "No hidden margin added in Fast Mode unless requested explicitly.",
                    normativeBasis: "AGENTS.md §2.1"
                )
            } else {
                resolvedSafetyPct = try Percentage(percent: 0.0)
                trace.addBlocker(code: "M02_MISSING_DETAILED_PARAM", message: "Detailed mode requires explicit safetyFactor.", parameter: "safetyFactor")
            }

            if resolvedLambda.value(in: .wPerMK) <= 0.0 {
                trace.addBlocker(code: "M02_NON_POSITIVE_LAMBDA", message: "insulationThermalConductivity must be > 0.", parameter: "insulationThermalConductivity")
            }

            let rSurface: Double
            if let surfCoeff = input.surfaceFilmResistanceCoeff {
                guard surfCoeff.value(in: .wPerM2K) > 0.0 else {
                    trace.addBlocker(
                        code: "M02_NON_POSITIVE_SURFACE_COEFF",
                        message: "surfaceFilmResistanceCoeff must be > 0 W/(m²·K).",
                        parameter: "surfaceFilmResistanceCoeff"
                    )
                    return trace.build(output: nil)
                }
                rSurface = 1.0 / surfCoeff.value(in: .wPerM2K)
            } else if input.mode == .fast {
                rSurface = 0.17
                trace.addAssumption(
                    parameter: "surfaceFilmResistance",
                    value: "0.17 (m²·K)/W",
                    justification: "Standard combined internal/external surface heat transfer resistance (1/alpha_i + 1/alpha_e).",
                    normativeBasis: "СП 50.13330 / СП 109.13330"
                )
            } else {
                rSurface = 0.17
                trace.addBlocker(
                    code: "M02_MISSING_DETAILED_PARAM",
                    message: "Detailed mode requires explicit surfaceFilmResistanceCoeff.",
                    parameter: "surfaceFilmResistanceCoeff"
                )
            }

            if let xiSpec = input.solarRadiationFactor {
                let xiVal = xiSpec.rawRatio
                if !(xiVal.isFinite && xiVal >= 1.0 && xiVal <= 1.5) {
                    trace.addBlocker(
                        code: "M02_INVALID_SOLAR_FACTOR",
                        message: "solarRadiationFactor ξ must be in 1.0...1.5.",
                        parameter: "solarRadiationFactor"
                    )
                }
            }

            if let surfaces = input.envelopeSurfaces {
                if surfaces.isEmpty {
                    trace.addBlocker(
                        code: "M02_EMPTY_ENVELOPE_SURFACES",
                        message: "envelopeSurfaces cannot be empty when specified.",
                        parameter: "envelopeSurfaces"
                    )
                } else {
                    for s in surfaces {
                        if !(s.area.value(in: .squareMeter).isFinite && s.area.value(in: .squareMeter) > 0.0) {
                            trace.addBlocker(
                                code: "M02_INVALID_SURFACE_AREA",
                                message: "Surface '\(s.label)' area must be > 0 m².",
                                parameter: "envelopeSurfaces"
                            )
                        }
                        if !(s.uValue.value(in: .wPerM2K).isFinite && s.uValue.value(in: .wPerM2K) > 0.0) {
                            trace.addBlocker(
                                code: "M02_INVALID_SURFACE_U",
                                message: "Surface '\(s.label)' U-value must be > 0 W/(m²·K).",
                                parameter: "envelopeSurfaces"
                            )
                        }
                        let sXi = s.solarFactor.rawRatio
                        if !(sXi.isFinite && sXi >= 1.0 && sXi <= 1.5) {
                            trace.addBlocker(
                                code: "M02_INVALID_SOLAR_FACTOR",
                                message: "Surface '\(s.label)' solarFactor ξ must be in 1.0...1.5.",
                                parameter: "envelopeSurfaces"
                            )
                        }
                    }
                }
            }

            if !trace.blockers.isEmpty {
                return trace.build(output: nil)
            }

            // 3. Geometry & Q1 Transmission
            let floorAreaVal = lM * wM
            let floorArea = try Area.squareMeter(floorAreaVal)
            let chamberVolume = try Volume.cubicMeter(volM3)

            let totalEnvAreaVal: Double
            let uWallVal: Double
            let q1RawW: Double

            if let surfaces = input.envelopeSurfaces {
                totalEnvAreaVal = surfaces.reduce(0.0) { $0 + $1.area.value(in: .squareMeter) }
                let weightedUSum = surfaces.reduce(0.0) { $0 + $1.uValue.value(in: .wPerM2K) * $1.area.value(in: .squareMeter) }
                uWallVal = weightedUSum / totalEnvAreaVal
                q1RawW = surfaces.reduce(0.0) { acc, s in
                    acc + s.uValue.value(in: .wPerM2K)
                        * s.area.value(in: .squareMeter)
                        * (s.outsideTemp - input.chamberAirTemp).value(in: .kelvinDelta)
                        * s.solarFactor.rawRatio
                }
                trace.addSource(SourceCitation(
                    sourceId: "sp-109-ashrae-envelope-surfaces",
                    documentCode: "СП 109.13330 / ASHRAE Ch. 24 (поэлементный расчёт ограждений Q1)"
                ))
                trace.addStep(
                    id: "m02-q1-custom-surfaces",
                    description: "Computed per-surface Q1 transmission across walls, roof, and floor",
                    equation: "Q1 = Σ (U_i · A_i · (T_out,i − T_room) · ξ_i)",
                    result: String(format: "n=%d, A=%.1f m², U_avg=%.3f W/(m²·K), Q1_raw=%.1f W", surfaces.count, totalEnvAreaVal, uWallVal, q1RawW),
                    sourceRef: "sp-109-ashrae-envelope-surfaces"
                )
            } else {
                let wallAndCeilingAreaVal = 2.0 * (lM + wM) * hM + floorAreaVal
                totalEnvAreaVal = wallAndCeilingAreaVal + floorAreaVal
                uWallVal = 1.0 / (input.insulationThickness.value(in: .meter) / resolvedLambda.value(in: .wPerMK) + rSurface)

                let solarXi = input.solarRadiationFactor?.rawRatio ?? 1.0
                let q1WallsCeilingW = uWallVal * wallAndCeilingAreaVal * (input.ambientTemp - input.chamberAirTemp).value(in: .kelvinDelta) * solarXi
                if input.solarRadiationFactor != nil {
                    trace.addSource(SourceCitation(
                        sourceId: "sp-109-kurylev-solar-xi",
                        documentCode: "SP 109.13330 / Kurylev solar factor ξ"
                    ))
                    trace.addStep(
                        id: "m02-q1-solar-factor",
                        description: "Applied solar radiation factor ξ to walls and ceiling transmission load",
                        equation: "Q1_wc = U * A_wc * (T_amb - T_room) * ξ",
                        result: String(format: "ξ=%.2f, Q1_wc=%.1f W", solarXi, q1WallsCeilingW),
                        sourceRef: "sp-109-kurylev-solar-xi"
                    )
                }
                let q1FloorW: Double
                if input.insulatedFloor {
                    q1FloorW = uWallVal * floorAreaVal * (resolvedFloorTemp - input.chamberAirTemp).value(in: .kelvinDelta)
                } else {
                    // Uninsulated floor uses floor surface heat transfer without panel thickness credit.
                    let uUninsulatedFloor = 1.0 / max(rSurface, 0.17)
                    q1FloorW = uUninsulatedFloor * floorAreaVal * (resolvedFloorTemp - input.chamberAirTemp).value(in: .kelvinDelta)
                    trace.addWarning(
                        code: "M02_UNINSULATED_FLOOR",
                        message: "Uninsulated floor increases transmission load and ground freezing risk."
                    )
                }
                q1RawW = q1WallsCeilingW + q1FloorW
            }

            let envelopeArea = try Area.squareMeter(totalEnvAreaVal)
            let wallU = try HeatTransferCoeff.wPerM2K(uWallVal)
            let q1Raw = try ThermalPower.watt(q1RawW)
            let q1DesignW: Double
            let isWinterNonOffset = (input.envelopeSurfaces != nil)
                ? (q1RawW < 0.0)
                : (input.ambientTemp <= input.chamberAirTemp || q1RawW < 0.0)
            if isWinterNonOffset {
                trace.addWarning(
                    code: "M02_WINTER_NON_OFFSET",
                    message: "Ambient temperature <= chamber air temperature (raw Q1 = \(q1RawW / 1000.0) kW). Negative transmission does not offset product cooling load Q2; check product freezing/overcooling protection.",
                    parameter: "ambientTemp"
                )
                q1DesignW = input.allowWinterHeatLossCredit ? q1RawW : max(0.0, q1RawW)
            } else {
                q1DesignW = q1RawW
            }
            let q1Design = try ThermalPower.watt(q1DesignW)

            // 4. Q2 Product Cooling + Freezing Latent Heat + Respiration
            var q2ProductJ: Double = 0.0
            let turnoverKg = input.productDailyTurnover.value(in: .kilogram)
            if turnoverKg > 0.0 {
                let tInC = input.productIncomingTemp.value(in: .celsius)
                let tOutC = input.productTargetTemp.value(in: .celsius)
                let cpAbove = input.productSpec.specificHeatAboveFreezing.value(in: .joulePerKgK)

                if let tFreeze = input.productSpec.freezingPoint,
                   tInC > tFreeze.value(in: .celsius),
                   tOutC < tFreeze.value(in: .celsius) {
                    guard let cpBelow = input.productSpec.specificHeatBelowFreezing,
                          let latent = input.productSpec.latentHeatOfFreezing else {
                        trace.addBlocker(
                            code: "M02_MISSING_FREEZING_DATA",
                            message: "Product crosses freezing point (\(tFreeze.value(in: .celsius)) °C) without verified specificHeatBelowFreezing and latentHeatOfFreezing.",
                            parameter: "productSpec"
                        )
                        return trace.build(output: nil)
                    }
                    let tfC = tFreeze.value(in: .celsius)
                    q2ProductJ = turnoverKg * (
                        cpAbove * (tInC - tfC) +
                        latent.value(in: .joulePerKg) +
                        cpBelow.value(in: .joulePerKgK) * (tfC - tOutC)
                    )
                } else if let tFreeze = input.productSpec.freezingPoint,
                          tInC <= tFreeze.value(in: .celsius) {
                    guard let cpBelow = input.productSpec.specificHeatBelowFreezing else {
                        trace.addBlocker(
                            code: "M02_MISSING_BELOW_FREEZING_CP",
                            message: "Product enters at or below freezing point (\(tFreeze.value(in: .celsius)) °C) without verified specificHeatBelowFreezing; cannot substitute specificHeatAboveFreezing.",
                            parameter: "productSpec.specificHeatBelowFreezing"
                        )
                        return trace.build(output: nil)
                    }
                    q2ProductJ = turnoverKg * cpBelow.value(in: .joulePerKgK) * (tInC - tOutC)
                } else {
                    q2ProductJ = turnoverKg * cpAbove * (tInC - tOutC)
                }
            }
            let q2Cooling = try ThermalPower.watt(q2ProductJ / resolvedCoolingTime.value(in: .second))

            let storedTonnes = input.storedProductMass.value(in: .tonne)
            let q2RespW = storedTonnes * (input.productSpec.respirationHeatPerTonne?.value(in: .watt) ?? 0.0)
            let q2Respiration = try ThermalPower.watt(q2RespW)

            // 5. Q3 Infiltration (moist air enthalpy difference using Magnus saturation vapor pressure)
            let hAmb = moistAirEnthalpyJPerKg(
                tempC: input.ambientTemp.value(in: .celsius),
                rhFraction: input.ambientRelativeHumidity.fraction,
                pAtmPa: input.atmosphericReference.pressure.value(in: .pascal)
            )
            let hRoom = moistAirEnthalpyJPerKg(
                tempC: input.chamberAirTemp.value(in: .celsius),
                rhFraction: input.chamberRelativeHumidity.fraction,
                pAtmPa: input.atmosphericReference.pressure.value(in: .pascal)
            )
            let rhoRoomAir = input.atmosphericReference.pressure.value(in: .pascal) /
                (287.058 * input.chamberAirTemp.value(in: .kelvin))
            let q3W: Double
            if let door = input.doorInfiltration {
                let rhoAmbAir = input.atmosphericReference.pressure.value(in: .pascal) /
                    (287.058 * input.ambientTemp.value(in: .kelvin))
                if hAmb > hRoom && rhoRoomAir > rhoAmbAir {
                    let dH = door.doorHeight.value(in: .meter)
                    let dW = door.doorWidth.value(in: .meter)
                    let openHours = door.openDurationPerDay.value(in: .hour)
                    let densityRatio = rhoRoomAir / rhoAmbAir
                    let fm = pow(2.0 / (1.0 + pow(densityRatio, 1.0 / 3.0)), 1.5)
                    let aDoor = dH * dW
                    let qDoorFullOpenW = 0.221 * aDoor * (hAmb - hRoom) * rhoRoomAir *
                        sqrt(1.0 - rhoAmbAir / rhoRoomAir) *
                        sqrt(9.80665 * dH) * fm
                    q3W = qDoorFullOpenW * (1.0 - door.curtainEffectiveness.fraction) * (openHours / 24.0)
                } else {
                    q3W = 0.0
                }
                trace.addSource(SourceCitation(
                    sourceId: "ashrae-ch24-gosney-olama",
                    documentCode: "ASHRAE Handbook — Refrigeration, Ch. 24 (Gosney & Olama 1975)"
                ))
                trace.addStep(
                    id: "m02-q3-gosney-olama",
                    description: "Doorway infiltration load per Gosney–Olama (1975) / ASHRAE Ch. 24",
                    equation: "Q3 = 0.221 * A_d * (h_a - h_r) * ρ_r * √(1 - ρ_a/ρ_r) * √(g*H) * F_m * (1 - E) * (t_open / 24)",
                    result: String(format: "Q3=%.1f W (curtain %.0f%%)", q3W, door.curtainEffectiveness.percent),
                    sourceRef: "ashrae-ch24-gosney-olama"
                )
            } else {
                q3W = max(0.0, volM3 * resolvedAirChanges.value(in: .perSecond) * rhoRoomAir * (hAmb - hRoom))
            }
            let q3Infiltration = try ThermalPower.watt(q3W)

            // 6. Q4 Operational (Lighting + Evaporator Fans + Personnel)
            let q4LightW = input.lightingPower.value(in: .watt) * (resolvedLightingHours.value(in: .hour) / 24.0)
            let q4FansW = input.evaporatorFanPower.value(in: .watt) * (rtHours / 24.0)
            let q4PeopleW = Double(input.peopleCount) * resolvedHeatPerPerson.value(in: .watt) * (resolvedPeopleHours.value(in: .hour) / 24.0)
            let q4Operational = try ThermalPower.watt(q4LightW + q4FansW + q4PeopleW)

            // 7. Q5 Defrost
            let q5Defrost: ThermalPower
            let hasAnyDefrostInput = input.defrostPower != nil ||
                input.defrostCyclesPerDay != nil ||
                input.defrostDurationPerCycle != nil
            if hasAnyDefrostInput {
                guard let defPower = input.defrostPower,
                      let cycles = input.defrostCyclesPerDay,
                      let duration = input.defrostDurationPerCycle,
                      cycles > 0,
                      duration.value(in: .second) > 0.0 else {
                    trace.addBlocker(
                        code: "M02_INCOMPLETE_DEFROST_CONFIG",
                        message: "Partial or invalid defrost configuration: defrostPower, defrostCyclesPerDay (> 0), and defrostDurationPerCycle (> 0) must all be provided together.",
                        parameter: "defrostPower"
                    )
                    return trace.build(output: nil)
                }
                let frac: Double
                if let f = input.defrostHeatFractionToRoom {
                    frac = f.fraction
                } else if input.mode == .fast {
                    frac = 0.20
                    trace.addAssumption(
                        parameter: "defrostHeatFractionToRoom",
                        value: "20 %",
                        justification: "Standard fraction of electric defrost heat entering cold room air in Fast Mode.",
                        normativeBasis: "01-ten-modules-spec.md §2"
                    )
                } else {
                    trace.addBlocker(
                        code: "M02_MISSING_DETAILED_PARAM",
                        message: "Detailed mode requires explicit defrostHeatFractionToRoom when defrostPower is supplied.",
                        parameter: "defrostHeatFractionToRoom"
                    )
                    return trace.build(output: nil)
                }
                let q5W = defPower.value(in: .watt) * Double(cycles) * (duration.value(in: .hour) / 24.0) * frac
                q5Defrost = try ThermalPower.watt(q5W)
            } else {
                q5Defrost = .zero
            }

            // 8. Total & Required Equipment Capacity
            let totalChamber = q1Design + q2Cooling + q2Respiration + q3Infiltration + q4Operational + q5Defrost
            let krv = try DimensionlessRatio(rawRatio: rtHours / 24.0)
            let reqEquipW = (totalChamber.value(in: .watt) / krv.rawRatio) * (1.0 + resolvedSafetyPct.fraction)
            let requiredEquipmentCapacity = try ThermalPower.watt(reqEquipW)

            trace.addStep(
                id: "M02_HEAT_BALANCE",
                description: "Total chamber heat load Q_cam and equipment sizing Q_equip",
                equation: "Q_cam = Q1 + Q2_cool + Q2_resp + Q3 + Q4 + Q5; Q_equip = (Q_cam / K_rv) * (1 + safety)",
                result: "Q_cam=\(totalChamber.value(in: .kilowatt)) kW, K_rv=\(krv.rawRatio), Q_equip=\(requiredEquipmentCapacity.value(in: .kilowatt)) kW"
            )

            let output = M02ColdRoomOutput(
                chamberVolume: chamberVolume,
                floorArea: floorArea,
                envelopeArea: envelopeArea,
                wallUValue: wallU,
                q1RawTransmission: q1Raw,
                q1Transmission: q1Design,
                q2ProductCooling: q2Cooling,
                q2Respiration: q2Respiration,
                q3Infiltration: q3Infiltration,
                q4Operational: q4Operational,
                q5Defrost: q5Defrost,
                totalChamberHeatLoad: totalChamber,
                runtimeRatioKrv: krv,
                requiredEquipmentCapacity: requiredEquipmentCapacity
            )
            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "M02_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }

    private static func moistAirEnthalpyJPerKg(tempC: Double, rhFraction: Double, pAtmPa: Double) -> Double {
        // Magnus formula over water (>= 0 °C) / ice (< 0 °C) for moist-air humidity ratio W
        let pSatPa: Double
        if tempC >= 0.0 {
            pSatPa = 610.94 * exp((17.625 * tempC) / (tempC + 243.04))
        } else {
            pSatPa = 611.21 * exp((22.587 * tempC) / (tempC + 273.86))
        }
        let pv = min(rhFraction * pSatPa, 0.99 * pAtmPa)
        let w = 0.62198 * pv / max(1.0, pAtmPa - pv)
        return (1_006.0 * tempC + w * (2_501_000.0 + 1_860.0 * tempC))
    }
}
