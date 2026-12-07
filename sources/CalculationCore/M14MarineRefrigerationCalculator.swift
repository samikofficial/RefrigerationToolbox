import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Input & Output Types

public enum M14ClassificationProfile: String, Sendable, Hashable, Codable, CaseIterable {
    case rmrsPartXII = "RMRS_Part_XII"
    case dnv = "DNV"
    case lr = "LR"
    case bv = "BV"
}

public enum M14TubeMaterial: String, Sendable, Hashable, Codable, CaseIterable {
    case cuNi90_10 = "CuNi_90_10"
    case cuNi70_30 = "CuNi_70_30"
    case titanium = "Titanium"
    case copper = "Copper"
    case carbonSteel = "CarbonSteel"

    public var isSeawaterResistant: Bool {
        switch self {
        case .cuNi90_10, .cuNi70_30, .titanium:
            return true
        case .copper, .carbonSteel:
            return false
        }
    }
}

public struct M14VerifiedMarineLimits: Sendable, Hashable, Codable {
    public let profile: M14ClassificationProfile
    public let maxStaticList: Angle
    public let maxDynamicRoll: Angle
    public let maxStaticTrim: Angle
    public let maxDynamicPitch: Angle
    public let maxDesignSeawaterTemp: Temperature
    public let requiredStandbyCompressors: Int
    public let requiredStandbyPumps: Int
    public let defaultSeawaterFouling: ThermalResistance?
    public let sourceCitation: SourceCitation

    public init(
        profile: M14ClassificationProfile,
        maxStaticList: Angle,
        maxDynamicRoll: Angle,
        maxStaticTrim: Angle,
        maxDynamicPitch: Angle,
        maxDesignSeawaterTemp: Temperature,
        requiredStandbyCompressors: Int,
        requiredStandbyPumps: Int,
        defaultSeawaterFouling: ThermalResistance? = nil,
        sourceCitation: SourceCitation
    ) {
        self.profile = profile
        self.maxStaticList = maxStaticList
        self.maxDynamicRoll = maxDynamicRoll
        self.maxStaticTrim = maxStaticTrim
        self.maxDynamicPitch = maxDynamicPitch
        self.maxDesignSeawaterTemp = maxDesignSeawaterTemp
        self.requiredStandbyCompressors = requiredStandbyCompressors
        self.requiredStandbyPumps = requiredStandbyPumps
        self.defaultSeawaterFouling = defaultSeawaterFouling
        self.sourceCitation = sourceCitation
    }
}

public struct M14VesselDesignConditions: Sendable, Hashable, Codable {
    public let designSeawaterTemp: Temperature
    public let designCondensingTemp: Temperature?
    public let vesselStaticList: Angle
    public let vesselDynamicRoll: Angle
    public let vesselStaticTrim: Angle
    public let vesselDynamicPitch: Angle

    public init(
        designSeawaterTemp: Temperature,
        designCondensingTemp: Temperature? = nil,
        vesselStaticList: Angle,
        vesselDynamicRoll: Angle,
        vesselStaticTrim: Angle,
        vesselDynamicPitch: Angle
    ) {
        self.designSeawaterTemp = designSeawaterTemp
        self.designCondensingTemp = designCondensingTemp
        self.vesselStaticList = vesselStaticList
        self.vesselDynamicRoll = vesselDynamicRoll
        self.vesselStaticTrim = vesselStaticTrim
        self.vesselDynamicPitch = vesselDynamicPitch
    }
}

public struct M14EquipmentMarineCapability: Sendable, Hashable, Codable {
    public let isMarineCertifiedCompressor: Bool
    public let hasMarineOilManagement: Bool
    public let ratedMaxStaticList: Angle?
    public let ratedMaxDynamicRoll: Angle?
    public let ratedMaxStaticTrim: Angle?
    public let ratedMaxDynamicPitch: Angle?
    public let condenserTubeMaterial: M14TubeMaterial
    public let condenserFoulingFactor: ThermalResistance?
    public let installedCompressorCount: Int
    public let requiredOperatingCompressors: Int
    public let installedSeawaterPumpsCount: Int
    public let requiredOperatingSeawaterPumps: Int
    public let refrigerant: Refrigerant
    public let machineryRoomVentilationVerified: Bool
    public let unitCoolingCapacity: ThermalPower?

    public init(
        isMarineCertifiedCompressor: Bool,
        hasMarineOilManagement: Bool,
        ratedMaxStaticList: Angle? = nil,
        ratedMaxDynamicRoll: Angle? = nil,
        ratedMaxStaticTrim: Angle? = nil,
        ratedMaxDynamicPitch: Angle? = nil,
        condenserTubeMaterial: M14TubeMaterial,
        condenserFoulingFactor: ThermalResistance? = nil,
        installedCompressorCount: Int,
        requiredOperatingCompressors: Int,
        installedSeawaterPumpsCount: Int,
        requiredOperatingSeawaterPumps: Int = 1,
        refrigerant: Refrigerant,
        machineryRoomVentilationVerified: Bool,
        unitCoolingCapacity: ThermalPower? = nil
    ) {
        self.isMarineCertifiedCompressor = isMarineCertifiedCompressor
        self.hasMarineOilManagement = hasMarineOilManagement
        self.ratedMaxStaticList = ratedMaxStaticList
        self.ratedMaxDynamicRoll = ratedMaxDynamicRoll
        self.ratedMaxStaticTrim = ratedMaxStaticTrim
        self.ratedMaxDynamicPitch = ratedMaxDynamicPitch
        self.condenserTubeMaterial = condenserTubeMaterial
        self.condenserFoulingFactor = condenserFoulingFactor
        self.installedCompressorCount = installedCompressorCount
        self.requiredOperatingCompressors = requiredOperatingCompressors
        self.installedSeawaterPumpsCount = installedSeawaterPumpsCount
        self.requiredOperatingSeawaterPumps = requiredOperatingSeawaterPumps
        self.refrigerant = refrigerant
        self.machineryRoomVentilationVerified = machineryRoomVentilationVerified
        self.unitCoolingCapacity = unitCoolingCapacity
    }
}

public struct M14Input: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let classificationProfile: M14ClassificationProfile
    public let verifiedMarineLimits: M14VerifiedMarineLimits?
    public let vesselConditions: M14VesselDesignConditions
    public let equipment: M14EquipmentMarineCapability
    public let cargoHoldLoadLink: ThermalPower?

    public init(
        mode: CalculationMode,
        classificationProfile: M14ClassificationProfile,
        verifiedMarineLimits: M14VerifiedMarineLimits?,
        vesselConditions: M14VesselDesignConditions,
        equipment: M14EquipmentMarineCapability,
        cargoHoldLoadLink: ThermalPower? = nil
    ) {
        self.mode = mode
        self.classificationProfile = classificationProfile
        self.verifiedMarineLimits = verifiedMarineLimits
        self.vesselConditions = vesselConditions
        self.equipment = equipment
        self.cargoHoldLoadLink = cargoHoldLoadLink
    }
}

public struct M14SeawaterCondensingCheck: Sendable, Hashable, Codable {
    public let designSeawaterTemp: Temperature
    public let approachToCondensing: TemperatureDelta?
    public let tubeMaterial: M14TubeMaterial
    public let isTubeMaterialCompliant: Bool
    public let appliedFoulingFactor: ThermalResistance?

    public init(
        designSeawaterTemp: Temperature,
        approachToCondensing: TemperatureDelta?,
        tubeMaterial: M14TubeMaterial,
        isTubeMaterialCompliant: Bool,
        appliedFoulingFactor: ThermalResistance?
    ) {
        self.designSeawaterTemp = designSeawaterTemp
        self.approachToCondensing = approachToCondensing
        self.tubeMaterial = tubeMaterial
        self.isTubeMaterialCompliant = isTubeMaterialCompliant
        self.appliedFoulingFactor = appliedFoulingFactor
    }
}

public struct M14RedundancyCompliance: Sendable, Hashable, Codable {
    public let isRedundant: Bool
    public let availableStandbyCompressors: Int
    public let availableStandbyPumps: Int
    public let effectiveInstalledCapacityRatio: DimensionlessRatio?

    public init(
        isRedundant: Bool,
        availableStandbyCompressors: Int,
        availableStandbyPumps: Int,
        effectiveInstalledCapacityRatio: DimensionlessRatio? = nil
    ) {
        self.isRedundant = isRedundant
        self.availableStandbyCompressors = availableStandbyCompressors
        self.availableStandbyPumps = availableStandbyPumps
        self.effectiveInstalledCapacityRatio = effectiveInstalledCapacityRatio
    }
}

public enum M14ComplianceStatus: String, Sendable, Hashable, Codable {
    case compliant
    case compliantWithConditions = "compliant_with_conditions"
    case nonCompliant = "non_compliant"
}

public struct M14Output: Sendable, Hashable, Codable {
    public let inclinationCheckPassed: Bool
    public let seawaterCondensingCheck: M14SeawaterCondensingCheck
    public let redundancyCompliance: M14RedundancyCompliance
    public let classificationComplianceStatus: M14ComplianceStatus
    public let requiredMarineKitChecklist: [String]

    public init(
        inclinationCheckPassed: Bool,
        seawaterCondensingCheck: M14SeawaterCondensingCheck,
        redundancyCompliance: M14RedundancyCompliance,
        classificationComplianceStatus: M14ComplianceStatus,
        requiredMarineKitChecklist: [String]
    ) {
        self.inclinationCheckPassed = inclinationCheckPassed
        self.seawaterCondensingCheck = seawaterCondensingCheck
        self.redundancyCompliance = redundancyCompliance
        self.classificationComplianceStatus = classificationComplianceStatus
        self.requiredMarineKitChecklist = requiredMarineKitChecklist
    }
}

// MARK: - Calculator

/// `M14`: Marine Refrigeration Systems (RMRS Part XII / BITZER Marine).
public struct M14MarineRefrigerationCalculator: Sendable {
    public init() {}

    public func calculate(input: M14Input) -> CalculationResult<M14Output> {
        var trace = TraceBuilder(moduleId: .m14, mode: input.mode)
        trace.addInput("classificationProfile", label: "Class Profile", value: input.classificationProfile.rawValue)
        trace.addInput("refrigerant", label: "Refrigerant", value: input.equipment.refrigerant.rawValue)
        trace.addInput("designSeawaterTemp", label: "Seawater Temp", value: String(format: "%.1f °C", input.vesselConditions.designSeawaterTemp.value(in: .celsius)))

        guard let limits = input.verifiedMarineLimits else {
            trace.addBlocker(
                code: "M14_MISSING_VERIFIED_MARINE_LIMITS",
                message: "Verified marine classification limits (RMRS/DNV/LR/BV) with SourceCitation are required; inventing normative angles or seawater temperatures is prohibited.",
                parameter: "verifiedMarineLimits"
            )
            return trace.build(output: nil)
        }
        trace.addSource(limits.sourceCitation)

        guard limits.profile == input.classificationProfile else {
            trace.addBlocker(
                code: "M14_PROFILE_MISMATCH",
                message: "Verified marine limits profile (\(limits.profile.rawValue)) does not match requested classificationProfile (\(input.classificationProfile.rawValue)).",
                parameter: "classificationProfile"
            )
            return trace.build(output: nil)
        }

        guard input.equipment.installedCompressorCount >= 1,
              input.equipment.requiredOperatingCompressors >= 1,
              input.equipment.installedSeawaterPumpsCount >= 1,
              input.equipment.requiredOperatingSeawaterPumps >= 1,
              limits.requiredStandbyCompressors >= 0,
              limits.requiredStandbyPumps >= 0 else {
            trace.addBlocker(
                code: "M14_INVALID_EQUIPMENT_COUNTS",
                message: "Installed/operating compressor and seawater pump counts must be >= 1, and required standby counts >= 0.",
                parameter: "installedCompressorCount"
            )
            return trace.build(output: nil)
        }

        if let condTemp = input.vesselConditions.designCondensingTemp,
           condTemp <= input.vesselConditions.designSeawaterTemp {
            trace.addBlocker(
                code: "M14_INVALID_CONDENSING_APPROACH",
                message: String(format: "Design condensing temperature (%.1f °C) must be strictly greater than design seawater temperature (%.1f °C) — 2nd Law of Thermodynamics.", condTemp.value(in: .celsius), input.vesselConditions.designSeawaterTemp.value(in: .celsius)),
                parameter: "designCondensingTemp"
            )
            return trace.build(output: nil)
        }

        // Seawater tube material check
        guard input.equipment.condenserTubeMaterial.isSeawaterResistant else {
            trace.addBlocker(
                code: "M14_CORROSIVE_TUBE_MATERIAL",
                message: "Tube material '\(input.equipment.condenserTubeMaterial.rawValue)' is prohibited on direct seawater; use CuNi 90/10, CuNi 70/30, or Titanium.",
                parameter: "condenserTubeMaterial"
            )
            return trace.build(output: nil)
        }

        // Seawater temperature check
        if input.vesselConditions.designSeawaterTemp > limits.maxDesignSeawaterTemp {
            trace.addBlocker(
                code: "M14_SEAWATER_TEMP_EXCEEDS_LIMIT",
                message: String(format: "Design seawater temperature (%.1f °C) exceeds class limit (%.1f °C).", input.vesselConditions.designSeawaterTemp.value(in: .celsius), limits.maxDesignSeawaterTemp.value(in: .celsius)),
                parameter: "designSeawaterTemp"
            )
            return trace.build(output: nil)
        }

        // Marine certification & oil management for inclined operation
        let hasNonZeroInclination =
            input.vesselConditions.vesselStaticList > .zero ||
            input.vesselConditions.vesselDynamicRoll > .zero ||
            input.vesselConditions.vesselStaticTrim > .zero ||
            input.vesselConditions.vesselDynamicPitch > .zero

        if hasNonZeroInclination && (!input.equipment.isMarineCertifiedCompressor || !input.equipment.hasMarineOilManagement) {
            trace.addBlocker(
                code: "M14_MARINE_OIL_MANAGEMENT_REQUIRED",
                message: "Marine-certified compressor and marine oil management (special sump/oil pump) are required for inclined vessel operation (BITZER KP-180 p.35).",
                parameter: "hasMarineOilManagement"
            )
            return trace.build(output: nil)
        }

        // Inclination check: max(vesselAngle, requiredClassLimit) <= equipmentRatedLimit
        let ratedStaticList = input.equipment.ratedMaxStaticList
        let ratedDynamicRoll = input.equipment.ratedMaxDynamicRoll
        let ratedStaticTrim = input.equipment.ratedMaxStaticTrim
        let ratedDynamicPitch = input.equipment.ratedMaxDynamicPitch

        if input.mode == .detailed {
            if ratedStaticList == nil || ratedDynamicRoll == nil || ratedStaticTrim == nil || ratedDynamicPitch == nil {
                trace.addBlocker(
                    code: "M14_MISSING_EQUIPMENT_INCLINATION_LIMITS",
                    message: "All 4 equipment-rated inclination limits (list/roll/trim/pitch) are required in .detailed mode.",
                    parameter: "equipment"
                )
                return trace.build(output: nil)
            }
        }

        let axes: [(String, Angle, Angle, Angle?)] = [
            ("staticList", input.vesselConditions.vesselStaticList, limits.maxStaticList, ratedStaticList),
            ("dynamicRoll", input.vesselConditions.vesselDynamicRoll, limits.maxDynamicRoll, ratedDynamicRoll),
            ("staticTrim", input.vesselConditions.vesselStaticTrim, limits.maxStaticTrim, ratedStaticTrim),
            ("dynamicPitch", input.vesselConditions.vesselDynamicPitch, limits.maxDynamicPitch, ratedDynamicPitch)
        ]

        for (axisName, vesselAngle, classRequired, equipmentRated) in axes {
            let requiredEnvelope = max(vesselAngle, classRequired)
            if let rated = equipmentRated {
                if requiredEnvelope > rated {
                    trace.addBlocker(
                        code: "M14_INCLINATION_LIMIT_EXCEEDED",
                        message: String(format: "Equipment %@ rating (%.1f°) is below required max(vessel=%.1f°, class=%.1f°) = %.1f°.", axisName, rated.value(in: .degree), vesselAngle.value(in: .degree), classRequired.value(in: .degree), requiredEnvelope.value(in: .degree)),
                        parameter: axisName
                    )
                    return trace.build(output: nil)
                }
            } else if vesselAngle > classRequired {
                trace.addBlocker(
                    code: "M14_INCLINATION_LIMIT_EXCEEDED",
                    message: String(format: "Vessel %@ (%.1f°) exceeds class limit (%.1f°) and no higher equipment rating is provided.", axisName, vesselAngle.value(in: .degree), classRequired.value(in: .degree)),
                    parameter: axisName
                )
                return trace.build(output: nil)
            }
        }

        // Fouling factor check (freshwater clean assumption prohibited!)
        let resolvedFouling: ThermalResistance?
        if let fouling = input.equipment.condenserFoulingFactor {
            resolvedFouling = fouling
        } else if input.mode == .fast {
            if let verifiedDefault = limits.defaultSeawaterFouling {
                resolvedFouling = verifiedDefault
                trace.addAssumption(
                    parameter: "condenserFoulingFactor",
                    value: String(format: "%.6f m²·K/W", verifiedDefault.value(in: .squareMeterKelvinPerWatt)),
                    justification: "Using verified marine seawater fouling factor from classification/manufacturer record.",
                    normativeBasis: limits.sourceCitation.documentCode
                )
            } else {
                resolvedFouling = nil
                trace.addWarning(
                    code: "M14_NO_SEAWATER_FOULING_SPECIFIED",
                    message: "Seawater condenser fouling factor not specified; freshwater clean assumption is prohibited for marine condensers.",
                    parameter: "condenserFoulingFactor"
                )
            }
        } else {
            trace.addBlocker(
                code: "M14_MISSING_SEAWATER_FOULING",
                message: "Explicit seawater condenser fouling factor (ThermalResistance) is required in .detailed mode.",
                parameter: "condenserFoulingFactor"
            )
            return trace.build(output: nil)
        }

        // Redundancy checks
        let standbyCompressors = input.equipment.installedCompressorCount - input.equipment.requiredOperatingCompressors
        let standbyPumps = input.equipment.installedSeawaterPumpsCount - input.equipment.requiredOperatingSeawaterPumps

        guard standbyCompressors >= limits.requiredStandbyCompressors else {
            trace.addBlocker(
                code: "M14_INSUFFICIENT_COMPRESSOR_REDUNDANCY",
                message: "Available standby compressors (\(standbyCompressors)) is below class requirement (\(limits.requiredStandbyCompressors)).",
                parameter: "installedCompressorCount"
            )
            return trace.build(output: nil)
        }
        guard standbyPumps >= limits.requiredStandbyPumps else {
            trace.addBlocker(
                code: "M14_INSUFFICIENT_PUMP_REDUNDANCY",
                message: "Available standby seawater pumps (\(standbyPumps)) is below class requirement (\(limits.requiredStandbyPumps)).",
                parameter: "installedSeawaterPumpsCount"
            )
            return trace.build(output: nil)
        }

        var capacityRatio: DimensionlessRatio? = nil
        if let cargoLoad = input.cargoHoldLoadLink, cargoLoad.value(in: .watt) > 0.0,
           let unitCap = input.equipment.unitCoolingCapacity {
            let activeCount = max(0, input.equipment.installedCompressorCount - limits.requiredStandbyCompressors)
            let effectiveCapW = Double(activeCount) * unitCap.value(in: .watt)
            let ratio = effectiveCapW / cargoLoad.value(in: .watt)
            capacityRatio = try? DimensionlessRatio(rawRatio: ratio)
            if effectiveCapW < cargoLoad.value(in: .watt) {
                trace.addBlocker(
                    code: "M14_INSUFFICIENT_REDUNDANT_CAPACITY",
                    message: String(format: "Redundant cooling capacity (%.2f kW with %d active units) is below cargo/provision load (%.2f kW).", effectiveCapW / 1000.0, activeCount, cargoLoad.value(in: .kilowatt)),
                    parameter: "cargoHoldLoadLink"
                )
                return trace.build(output: nil)
            }
        }

        // Refrigerant & ventilation checks
        let safetyClass = input.equipment.refrigerant.ashraeSafetyClass
        if safetyClass != .a1 {
            if !input.equipment.machineryRoomVentilationVerified {
                trace.addBlocker(
                    code: "M14_UNVENTILATED_HAZARDOUS_REFRIGERANT",
                    message: "Refrigerant \(input.equipment.refrigerant.rawValue) (\(safetyClass.rawValue)) is prohibited in an unventilated marine machinery room.",
                    parameter: "machineryRoomVentilationVerified"
                )
                return trace.build(output: nil)
            }
            trace.addWarning(
                code: "M14_HAZARDOUS_REFRIGERANT_CLASS_APPROVAL",
                message: "Refrigerant \(input.equipment.refrigerant.rawValue) (\(safetyClass.rawValue)) requires dedicated machinery room safety arrangement and classification society approval.",
                parameter: "refrigerant"
            )
        }
        if input.equipment.refrigerant == .R448A || input.equipment.refrigerant == .R449A {
            trace.addWarning(
                code: "M14_PORT_AVAILABILITY_AND_GLIDE",
                message: "Verify \(input.equipment.refrigerant.rawValue) bunkering availability at ports of call and apply dew-point SH / bubble-point SC.",
                parameter: "refrigerant"
            )
        }

        let approach: TemperatureDelta? = input.vesselConditions.designCondensingTemp.map { $0 - input.vesselConditions.designSeawaterTemp }

        let hasWarnings = trace.warnings.contains { $0.severity == .warning }
        let complianceStatus: M14ComplianceStatus = hasWarnings ? .compliantWithConditions : .compliant

        let checklist = [
            "Marine-certified compressor with marine oil management (KP-180 p.35)",
            "Seawater condenser with \(input.equipment.condenserTubeMaterial.rawValue) tubes",
            "Standby redundancy: \(standbyCompressors) compressor(s), \(standbyPumps) seawater pump(s)",
            "Marine corrosion-resistant coating, shut-off valves, and machinery room ventilation/alarms"
        ]

        trace.addStep(
            id: "M14-MARINE-COMPLIANCE",
            description: "Marine inclination, seawater corrosion, and redundancy verification",
            equation: "max(vessel_angle, class_limit) <= equipment_rated; standby >= class_min",
            result: "status=\(complianceStatus.rawValue), standbyComp=\(standbyCompressors), standbyPump=\(standbyPumps)",
            sourceRef: limits.sourceCitation.documentCode
        )

        let output = M14Output(
            inclinationCheckPassed: true,
            seawaterCondensingCheck: M14SeawaterCondensingCheck(
                designSeawaterTemp: input.vesselConditions.designSeawaterTemp,
                approachToCondensing: approach,
                tubeMaterial: input.equipment.condenserTubeMaterial,
                isTubeMaterialCompliant: true,
                appliedFoulingFactor: resolvedFouling
            ),
            redundancyCompliance: M14RedundancyCompliance(
                isRedundant: true,
                availableStandbyCompressors: standbyCompressors,
                availableStandbyPumps: standbyPumps,
                effectiveInstalledCapacityRatio: capacityRatio
            ),
            classificationComplianceStatus: complianceStatus,
            requiredMarineKitChecklist: checklist
        )
        return trace.build(output: output)
    }
}
