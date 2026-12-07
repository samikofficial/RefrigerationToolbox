import CoreUnits
import Foundation

// MARK: - Input & Output Types

public struct M12RespirationRate: Sendable, Hashable, Codable {
    public let heatPower: ThermalPower
    public let referenceMass: Mass

    public init(heatPower: ThermalPower, referenceMass: Mass) {
        self.heatPower = heatPower
        self.referenceMass = referenceMass
    }
}

public struct M12VerifiedProductProperties: Sendable, Hashable, Codable {
    public let productId: String
    public let name: String
    public let cpAboveFreezing: SpecificHeatCapacity
    public let cpBelowFreezing: SpecificHeatCapacity?
    public let latentHeatOfFreezing: Enthalpy
    public let freezingTemp: Temperature
    public let respirationRate: M12RespirationRate?
    public let recommendedStorageTemp: Temperature?
    public let density: Density?
    public let thermalConductivityFrozen: ThermalConductivity?
    public let sourceCitation: SourceCitation

    public init(
        productId: String,
        name: String,
        cpAboveFreezing: SpecificHeatCapacity,
        cpBelowFreezing: SpecificHeatCapacity? = nil,
        latentHeatOfFreezing: Enthalpy,
        freezingTemp: Temperature,
        respirationRate: M12RespirationRate? = nil,
        recommendedStorageTemp: Temperature? = nil,
        density: Density? = nil,
        thermalConductivityFrozen: ThermalConductivity? = nil,
        sourceCitation: SourceCitation
    ) {
        self.productId = productId
        self.name = name
        self.cpAboveFreezing = cpAboveFreezing
        self.cpBelowFreezing = cpBelowFreezing
        self.latentHeatOfFreezing = latentHeatOfFreezing
        self.freezingTemp = freezingTemp
        self.respirationRate = respirationRate
        self.recommendedStorageTemp = recommendedStorageTemp
        self.density = density
        self.thermalConductivityFrozen = thermalConductivityFrozen
        self.sourceCitation = sourceCitation
    }
}

public struct M12CustomProductProperties: Sendable, Hashable, Codable {
    public let name: String
    public let cpAboveFreezing: SpecificHeatCapacity
    public let cpBelowFreezing: SpecificHeatCapacity?
    public let latentHeatOfFreezing: Enthalpy
    public let freezingTemp: Temperature
    public let respirationRate: M12RespirationRate?
    public let density: Density?
    public let thermalConductivityFrozen: ThermalConductivity?
    public let sourceNote: String

    public init(
        name: String,
        cpAboveFreezing: SpecificHeatCapacity,
        cpBelowFreezing: SpecificHeatCapacity? = nil,
        latentHeatOfFreezing: Enthalpy,
        freezingTemp: Temperature,
        respirationRate: M12RespirationRate? = nil,
        density: Density? = nil,
        thermalConductivityFrozen: ThermalConductivity? = nil,
        sourceNote: String
    ) {
        self.name = name
        self.cpAboveFreezing = cpAboveFreezing
        self.cpBelowFreezing = cpBelowFreezing
        self.latentHeatOfFreezing = latentHeatOfFreezing
        self.freezingTemp = freezingTemp
        self.respirationRate = respirationRate
        self.density = density
        self.thermalConductivityFrozen = thermalConductivityFrozen
        self.sourceNote = sourceNote
    }
}

public enum M12ProductPropertySource: Sendable, Hashable, Codable {
    case verified(M12VerifiedProductProperties)
    case userSupplied(M12CustomProductProperties)
}

public struct M12PackagingSpec: Sendable, Hashable, Codable {
    public let mass: Mass
    public let specificHeat: SpecificHeatCapacity
    public let thermalResistance: ThermalResistance?

    public init(
        mass: Mass,
        specificHeat: SpecificHeatCapacity,
        thermalResistance: ThermalResistance? = nil
    ) {
        self.mass = mass
        self.specificHeat = specificHeat
        self.thermalResistance = thermalResistance
    }
}

public enum M12PackagingOption: Sendable, Hashable, Codable {
    case unpackaged
    case packaged(M12PackagingSpec)
}

public enum M12ProductGeometry: Sendable, Hashable, Codable {
    case slab(thickness: Length)
    case cylinder(diameter: Length)
    case sphere(diameter: Length)

    internal var plankFactors: (p: Double, r: Double, characteristicDim: Length) {
        switch self {
        case .slab(let thickness):
            return (0.5, 0.125, thickness)
        case .cylinder(let diameter):
            return (0.25, 0.0625, diameter)
        case .sphere(let diameter):
            return (1.0 / 6.0, 1.0 / 24.0, diameter)
        }
    }
}

public struct M12Input: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let product: M12ProductPropertySource
    public let batchMass: Mass
    public let initialProductTemp: Temperature
    public let targetProductTemp: Temperature
    public let processDuration: TimeDuration
    public let packaging: M12PackagingOption?
    public let chamberAirTemp: Temperature
    public let airHeatTransferCoeff: HeatTransferCoeff?
    public let geometry: M12ProductGeometry?
    public let peakLoadFactor: DimensionlessRatio?

    public init(
        mode: CalculationMode,
        product: M12ProductPropertySource,
        batchMass: Mass,
        initialProductTemp: Temperature,
        targetProductTemp: Temperature,
        processDuration: TimeDuration,
        packaging: M12PackagingOption? = nil,
        chamberAirTemp: Temperature,
        airHeatTransferCoeff: HeatTransferCoeff? = nil,
        geometry: M12ProductGeometry? = nil,
        peakLoadFactor: DimensionlessRatio? = nil
    ) {
        self.mode = mode
        self.product = product
        self.batchMass = batchMass
        self.initialProductTemp = initialProductTemp
        self.targetProductTemp = targetProductTemp
        self.processDuration = processDuration
        self.packaging = packaging
        self.chamberAirTemp = chamberAirTemp
        self.airHeatTransferCoeff = airHeatTransferCoeff
        self.geometry = geometry
        self.peakLoadFactor = peakLoadFactor
    }
}

public struct M12Output: Sendable, Hashable, Codable {
    public let sensibleHeatAboveFreezing: ThermalEnergy
    public let latentHeatOfFreezing: ThermalEnergy
    public let sensibleHeatBelowFreezing: ThermalEnergy
    public let packagingHeat: ThermalEnergy
    public let respirationHeatPower: ThermalPower
    public let totalProductHeatEnergy: ThermalEnergy
    public let averageCoolingThermalPower: ThermalPower
    public let peakCoolingThermalPower: ThermalPower
    public let estimatedFreezingDuration: TimeDuration?
    public let biotNumber: DimensionlessRatio?
    public let frozenThermalDiffusivity: ThermalDiffusivity?

    public init(
        sensibleHeatAboveFreezing: ThermalEnergy,
        latentHeatOfFreezing: ThermalEnergy,
        sensibleHeatBelowFreezing: ThermalEnergy,
        packagingHeat: ThermalEnergy,
        respirationHeatPower: ThermalPower,
        totalProductHeatEnergy: ThermalEnergy,
        averageCoolingThermalPower: ThermalPower,
        peakCoolingThermalPower: ThermalPower,
        estimatedFreezingDuration: TimeDuration? = nil,
        biotNumber: DimensionlessRatio? = nil,
        frozenThermalDiffusivity: ThermalDiffusivity? = nil
    ) {
        self.sensibleHeatAboveFreezing = sensibleHeatAboveFreezing
        self.latentHeatOfFreezing = latentHeatOfFreezing
        self.sensibleHeatBelowFreezing = sensibleHeatBelowFreezing
        self.packagingHeat = packagingHeat
        self.respirationHeatPower = respirationHeatPower
        self.totalProductHeatEnergy = totalProductHeatEnergy
        self.averageCoolingThermalPower = averageCoolingThermalPower
        self.peakCoolingThermalPower = peakCoolingThermalPower
        self.estimatedFreezingDuration = estimatedFreezingDuration
        self.biotNumber = biotNumber
        self.frozenThermalDiffusivity = frozenThermalDiffusivity
    }
}

// MARK: - Calculator

/// `M12`: Thermophysical Product Cooling & Freezing Load + Plank Freezing Time Solver.
public struct M12ProductCoolingFreezingCalculator: Sendable {
    public init() {}

    public func calculate(input: M12Input) -> CalculationResult<M12Output> {
        var trace = TraceBuilder(moduleId: .m12, mode: input.mode)

        let props = extractProperties(from: input.product, trace: &trace)
        trace.addInput("product", label: "Product", value: props.name)
        trace.addInput("batchMass", label: "Batch Mass", value: String(format: "%.2f kg", input.batchMass.value(in: .kilogram)))
        trace.addInput("initialProductTemp", label: "Initial Temp", value: String(format: "%.2f °C", input.initialProductTemp.value(in: .celsius)))
        trace.addInput("targetProductTemp", label: "Target Temp", value: String(format: "%.2f °C", input.targetProductTemp.value(in: .celsius)))
        trace.addInput("chamberAirTemp", label: "Chamber Air Temp", value: String(format: "%.2f °C", input.chamberAirTemp.value(in: .celsius)))
        trace.addInput("processDuration", label: "Process Duration", value: String(format: "%.2f h", input.processDuration.value(in: .hour)))

        guard input.batchMass.value(in: .kilogram) > 0.0 else {
            trace.addBlocker(code: "M12_INVALID_BATCH_MASS", message: "Batch mass must be > 0 kg.", parameter: "batchMass")
            return trace.build(output: nil)
        }
        guard input.processDuration.value(in: .second) > 0.0 else {
            trace.addBlocker(code: "M12_INVALID_DURATION", message: "Process duration must be > 0 s.", parameter: "processDuration")
            return trace.build(output: nil)
        }
        guard input.targetProductTemp <= input.initialProductTemp else {
            trace.addBlocker(
                code: "M12_INVALID_TEMP_DIRECTION",
                message: "Target product temperature must be <= initial product temperature for cooling/freezing.",
                parameter: "targetProductTemp"
            )
            return trace.build(output: nil)
        }
        // 2nd Law of Thermodynamics: product cannot be cooled below chamber air temperature.
        guard input.targetProductTemp >= input.chamberAirTemp else {
            trace.addBlocker(
                code: "M12_SECOND_LAW_VIOLATION",
                message: String(format: "Target product temperature (%.2f °C) cannot be lower than chamber air temperature (%.2f °C) — 2nd Law of Thermodynamics.", input.targetProductTemp.value(in: .celsius), input.chamberAirTemp.value(in: .celsius)),
                parameter: "targetProductTemp"
            )
            return trace.build(output: nil)
        }

        if let recTemp = props.recommendedStorageTemp {
            let diff = abs(input.chamberAirTemp.value(in: .celsius) - recTemp.value(in: .celsius))
            if diff > 2.0 {
                trace.addWarning(
                    code: "M12_STORAGE_TEMP_MISMATCH",
                    message: String(format: "Chamber air temperature (%.1f °C) differs from recommended storage temperature (%.1f °C) by %.1f ΔK.", input.chamberAirTemp.value(in: .celsius), recTemp.value(in: .celsius), diff),
                    parameter: "chamberAirTemp"
                )
            }
        }

        // Resolve packaging
        let resolvedPackaging: M12PackagingOption
        if let pkg = input.packaging {
            resolvedPackaging = pkg
        } else if input.mode == .fast {
            trace.addAssumption(
                parameter: "packaging",
                value: "unpackaged (0 kg)",
                justification: "Packaging thermal mass neglected in .fast mode.",
                normativeBasis: "VNIKhI / RD Cooling Load Practice"
            )
            resolvedPackaging = .unpackaged
        } else {
            trace.addBlocker(
                code: "M12_MISSING_PACKAGING_SPEC",
                message: "Explicit packaging specification (.unpackaged or .packaged) is required in .detailed mode.",
                parameter: "packaging"
            )
            return trace.build(output: nil)
        }

        // Resolve peak load factor
        let resolvedPeakFactor: DimensionlessRatio
        if let factor = input.peakLoadFactor {
            guard factor.rawRatio >= 1.0 else {
                trace.addBlocker(
                    code: "M12_INVALID_PEAK_LOAD_FACTOR",
                    message: "Peak load unevenness factor must be >= 1.0.",
                    parameter: "peakLoadFactor"
                )
                return trace.build(output: nil)
            }
            resolvedPeakFactor = factor
        } else if input.mode == .fast {
            trace.addAssumption(
                parameter: "peakLoadFactor",
                value: "1.0",
                justification: "Uniform cooling rate averaged over process duration in .fast mode.",
                normativeBasis: "VNIKhI / RD Cooling Load Practice"
            )
            resolvedPeakFactor = (try? DimensionlessRatio(rawRatio: 1.0))!
        } else {
            trace.addBlocker(
                code: "M12_MISSING_PEAK_LOAD_FACTOR",
                message: "Explicit hourly peak load factor (>= 1.0) is required in .detailed mode.",
                parameter: "peakLoadFactor"
            )
            return trace.build(output: nil)
        }

        // Compute 3 thermal intervals around cryoscopic freezingTemp
        let mKg = input.batchMass.value(in: .kilogram)
        let tInitC = input.initialProductTemp.value(in: .celsius)
        let tTargetC = input.targetProductTemp.value(in: .celsius)
        let tFreezeC = props.freezingTemp.value(in: .celsius)
        let cpAboveJ = props.cpAboveFreezing.value(in: .joulePerKgK)
        let latentJPerKg = props.latentHeatOfFreezing.value(in: .joulePerKg)

        let deltaTAbove: Double
        if tInitC > tFreezeC {
            deltaTAbove = tInitC - max(tTargetC, tFreezeC)
        } else {
            deltaTAbove = 0.0
        }

        let crossesFreezing = (tInitC > tFreezeC) && (tTargetC < tFreezeC)
        let latentJ = crossesFreezing ? (mKg * latentJPerKg) : 0.0

        let deltaTBelow: Double
        if tTargetC < tFreezeC {
            if props.cpBelowFreezing == nil {
                trace.addBlocker(
                    code: "M12_MISSING_BELOW_FREEZING_CP",
                    message: "Product is cooled below cryoscopic temperature (\(String(format: "%.2f °C", tFreezeC))), but cpBelowFreezing is missing.",
                    parameter: "product"
                )
                return trace.build(output: nil)
            }
            deltaTBelow = min(tInitC, tFreezeC) - tTargetC
        } else {
            deltaTBelow = 0.0
        }

        let cpBelowJ = props.cpBelowFreezing?.value(in: .joulePerKgK) ?? 0.0

        let qAboveJ = mKg * cpAboveJ * deltaTAbove
        let qBelowJ = mKg * cpBelowJ * deltaTBelow

        let qPackagingJ: Double
        let packagingR: Double
        switch resolvedPackaging {
        case .unpackaged:
            qPackagingJ = 0.0
            packagingR = 0.0
        case .packaged(let spec):
            qPackagingJ = spec.mass.value(in: .kilogram) * spec.specificHeat.value(in: .joulePerKgK) * (tInitC - tTargetC)
            packagingR = spec.thermalResistance?.value(in: .squareMeterKelvinPerWatt) ?? 0.0
        }

        let totalJ = qAboveJ + latentJ + qBelowJ + qPackagingJ
        let durationSec = input.processDuration.value(in: .second)
        let avgPowerW = totalJ / durationSec
        let peakPowerW = avgPowerW * resolvedPeakFactor.rawRatio

        let respPowerW: Double
        if let resp = props.respirationRate, resp.referenceMass.value(in: .kilogram) > 0.0 {
            respPowerW = resp.heatPower.value(in: .watt) * (mKg / resp.referenceMass.value(in: .kilogram))
        } else {
            respPowerW = 0.0
        }

        // Plank freezing time & Biot number when freezing occurs and geometry/detailed is requested
        var estimatedFreezingDuration: TimeDuration? = nil
        var biotNumber: DimensionlessRatio? = nil
        var frozenDiffusivity: ThermalDiffusivity? = nil

        let shouldEvaluatePlank = crossesFreezing && (input.geometry != nil || input.mode == .detailed)
        if shouldEvaluatePlank {
            guard let geometry = input.geometry else {
                trace.addBlocker(
                    code: "M12_MISSING_GEOMETRY",
                    message: "Product geometry is required in .detailed mode for Plank freezing time calculation.",
                    parameter: "geometry"
                )
                return trace.build(output: nil)
            }
            guard let alphaAir = input.airHeatTransferCoeff, alphaAir.value(in: .wPerM2K) > 0.0 else {
                trace.addBlocker(
                    code: "M12_INVALID_HEAT_TRANSFER_COEFF",
                    message: "Convective air heat transfer coefficient > 0 W/(m²·K) is required for Plank freezing time.",
                    parameter: "airHeatTransferCoeff"
                )
                return trace.build(output: nil)
            }
            guard input.chamberAirTemp < props.freezingTemp else {
                trace.addBlocker(
                    code: "M12_FREEZING_IMPOSSIBLE_AIR_TEMP",
                    message: String(format: "Chamber air temperature (%.2f °C) must be strictly below product freezing temperature (%.2f °C).", input.chamberAirTemp.value(in: .celsius), tFreezeC),
                    parameter: "chamberAirTemp"
                )
                return trace.build(output: nil)
            }
            guard let density = props.density, let kFrozen = props.thermalConductivityFrozen else {
                trace.addBlocker(
                    code: "M12_MISSING_PLANK_PROPERTIES",
                    message: "Product density and frozen thermal conductivity are required for Plank freezing time.",
                    parameter: "product"
                )
                return trace.build(output: nil)
            }

            let hEff = 1.0 / ((1.0 / alphaAir.value(in: .wPerM2K)) + packagingR)
            let (pFactor, rFactor, dim) = geometry.plankFactors
            let dMeters = dim.value(in: .meter)
            guard dMeters > 0.0 else {
                trace.addBlocker(
                    code: "M12_INVALID_GEOMETRY",
                    message: "Product geometry characteristic dimension (thickness/diameter) must be > 0 m.",
                    parameter: "geometry"
                )
                return trace.build(output: nil)
            }
            let rho = density.value(in: .kgPerCubicMeter)
            let kVal = kFrozen.value(in: .wPerMK)
            guard kVal > 0.0, latentJPerKg > 0.0 else {
                trace.addBlocker(
                    code: "M12_INVALID_PLANK_PROPERTIES",
                    message: "Frozen thermal conductivity (> 0 W/(m·K)) and latent heat (> 0 J/kg) are required for Plank freezing time.",
                    parameter: "product"
                )
                return trace.build(output: nil)
            }
            let deltaTFreeze = tFreezeC - input.chamberAirTemp.value(in: .celsius)

            let plankSec = (rho * latentJPerKg / deltaTFreeze) * ((pFactor * dMeters / hEff) + (rFactor * dMeters * dMeters / kVal))
            let biVal = (hEff * dMeters) / kVal

            do {
                estimatedFreezingDuration = try TimeDuration.seconds(plankSec)
                biotNumber = try DimensionlessRatio(rawRatio: biVal)
                if let cpBelow = props.cpBelowFreezing, cpBelow.value(in: .joulePerKgK) > 0.0 {
                    frozenDiffusivity = try ThermalDiffusivity.from(
                        thermalConductivity: kFrozen,
                        density: density,
                        specificHeatCapacity: cpBelow
                    )
                }
            } catch {
                trace.addBlocker(
                    code: "M12_INVALID_PLANK_PROPERTIES",
                    message: "Plank freezing calculation produced invalid physical quantity: \(error.localizedDescription)",
                    parameter: "geometry"
                )
                return trace.build(output: nil)
            }

            trace.addStep(
                id: "M12-PLANK-FREEZE",
                description: "Plank freezing time and Biot number",
                equation: "τ_f = (ρ·r / (T_cr - T_air)) · (P·d/h_eff + R·d²/k_frozen)",
                result: String(format: "τ_f = %.2f h, Bi = %.3f", plankSec / 3600.0, biVal),
                sourceRef: "Plank (VNIKhI / ASHRAE)"
            )
        }

        trace.addStep(
            id: "M12-HEAT-LOAD",
            description: "Product cooling/freezing enthalpy balance",
            equation: "Q_total = m·(cp1·ΔT1 + r + cp2·ΔT2) + m_pkg·cp_pkg·ΔT",
            result: String(format: "E_total = %.2f kJ, Q_avg = %.3f kW, Q_peak = %.3f kW", totalJ / 1000.0, avgPowerW / 1000.0, peakPowerW / 1000.0),
            sourceRef: props.sourceRef
        )

        do {
            let output = M12Output(
                sensibleHeatAboveFreezing: try ThermalEnergy(value: qAboveJ, unit: .joule),
                latentHeatOfFreezing: try ThermalEnergy(value: latentJ, unit: .joule),
                sensibleHeatBelowFreezing: try ThermalEnergy(value: qBelowJ, unit: .joule),
                packagingHeat: try ThermalEnergy(value: qPackagingJ, unit: .joule),
                respirationHeatPower: try ThermalPower(value: respPowerW, unit: .watt),
                totalProductHeatEnergy: try ThermalEnergy(value: totalJ, unit: .joule),
                averageCoolingThermalPower: try ThermalPower(value: avgPowerW, unit: .watt),
                peakCoolingThermalPower: try ThermalPower(value: peakPowerW, unit: .watt),
                estimatedFreezingDuration: estimatedFreezingDuration,
                biotNumber: biotNumber,
                frozenThermalDiffusivity: frozenDiffusivity
            )
            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "M12_UNIT_ERROR", message: "CoreUnits validation error: \(error.localizedDescription)")
            return trace.build(output: nil)
        }
    }

    // MARK: - Helpers

    private struct ResolvedProductProperties {
        let name: String
        let cpAboveFreezing: SpecificHeatCapacity
        let cpBelowFreezing: SpecificHeatCapacity?
        let latentHeatOfFreezing: Enthalpy
        let freezingTemp: Temperature
        let respirationRate: M12RespirationRate?
        let recommendedStorageTemp: Temperature?
        let density: Density?
        let thermalConductivityFrozen: ThermalConductivity?
        let sourceRef: String
    }

    private func extractProperties(from source: M12ProductPropertySource, trace: inout TraceBuilder) -> ResolvedProductProperties {
        switch source {
        case .verified(let v):
            trace.addSource(v.sourceCitation)
            return ResolvedProductProperties(
                name: v.name,
                cpAboveFreezing: v.cpAboveFreezing,
                cpBelowFreezing: v.cpBelowFreezing,
                latentHeatOfFreezing: v.latentHeatOfFreezing,
                freezingTemp: v.freezingTemp,
                respirationRate: v.respirationRate,
                recommendedStorageTemp: v.recommendedStorageTemp,
                density: v.density,
                thermalConductivityFrozen: v.thermalConductivityFrozen,
                sourceRef: v.sourceCitation.documentCode
            )
        case .userSupplied(let u):
            if u.sourceNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                trace.addBlocker(
                    code: "M12_MISSING_USER_SOURCE_NOTE",
                    message: "User-supplied product properties require a non-empty sourceNote.",
                    parameter: "product"
                )
            } else {
                trace.addWarning(
                    code: "M12_UNVERIFIED_PRODUCT_DATA",
                    message: "Using user-supplied product properties (\(u.sourceNote)); not a verified catalog record.",
                    parameter: "product"
                )
                trace.addSource(SourceCitation(sourceId: "user-supplied-product", documentCode: u.sourceNote))
            }
            return ResolvedProductProperties(
                name: u.name,
                cpAboveFreezing: u.cpAboveFreezing,
                cpBelowFreezing: u.cpBelowFreezing,
                latentHeatOfFreezing: u.latentHeatOfFreezing,
                freezingTemp: u.freezingTemp,
                respirationRate: u.respirationRate,
                recommendedStorageTemp: nil,
                density: u.density,
                thermalConductivityFrozen: u.thermalConductivityFrozen,
                sourceRef: u.sourceNote
            )
        }
    }
}
