import CoreUnits
import Foundation

// MARK: - Public Secondary Fluid Catalog Types (Zero Bare Double)

public enum SecondaryFluidCatalogKind: String, Sendable, Hashable, Codable, CaseIterable {
    case water
    case meg
    case mpg
}

public struct SecondaryFluidSourceProvenance: Sendable, Hashable, Codable {
    public let sourceId: String
    public let documentCode: String
    public let coolpropVersion: String
    public let backend: String
    public let coolpropFluidString: String
    public let referencePressure: AbsolutePressure

    public init(
        sourceId: String,
        documentCode: String,
        coolpropVersion: String,
        backend: String,
        coolpropFluidString: String,
        referencePressure: AbsolutePressure
    ) {
        self.sourceId = sourceId
        self.documentCode = documentCode
        self.coolpropVersion = coolpropVersion
        self.backend = backend
        self.coolpropFluidString = coolpropFluidString
        self.referencePressure = referencePressure
    }
}

public struct SecondaryFluidGridPoint: Sendable, Hashable, Codable {
    public let temperature: Temperature
    public let density: Density
    public let specificHeatCapacity: SpecificHeatCapacity
    public let dynamicViscosity: DynamicViscosity
    public let thermalConductivity: ThermalConductivity

    public init(
        temperature: Temperature,
        density: Density,
        specificHeatCapacity: SpecificHeatCapacity,
        dynamicViscosity: DynamicViscosity,
        thermalConductivity: ThermalConductivity
    ) {
        self.temperature = temperature
        self.density = density
        self.specificHeatCapacity = specificHeatCapacity
        self.dynamicViscosity = dynamicViscosity
        self.thermalConductivity = thermalConductivity
    }
}

public struct SecondaryFluidTable: Sendable, Hashable, Codable {
    public let fluidKind: SecondaryFluidCatalogKind
    public let coolpropFluidString: String
    public let concentration: Percentage
    public let referencePressure: AbsolutePressure
    public let freezeTemp: Temperature
    public let minValidTemp: Temperature
    public let maxValidTemp: Temperature
    public let points: [SecondaryFluidGridPoint]

    public init(
        fluidKind: SecondaryFluidCatalogKind,
        coolpropFluidString: String,
        concentration: Percentage,
        referencePressure: AbsolutePressure,
        freezeTemp: Temperature,
        minValidTemp: Temperature,
        maxValidTemp: Temperature,
        points: [SecondaryFluidGridPoint]
    ) {
        self.fluidKind = fluidKind
        self.coolpropFluidString = coolpropFluidString
        self.concentration = concentration
        self.referencePressure = referencePressure
        self.freezeTemp = freezeTemp
        self.minValidTemp = minValidTemp
        self.maxValidTemp = maxValidTemp
        self.points = points
    }
}

public struct SecondaryFluidEvaluationResult: Sendable, Hashable, Codable {
    public let fluidKind: SecondaryFluidCatalogKind
    public let concentration: Percentage
    public let temperature: Temperature
    public let density: Density
    public let specificHeatCapacity: SpecificHeatCapacity
    public let dynamicViscosity: DynamicViscosity
    public let thermalConductivity: ThermalConductivity
    public let freezeTemp: Temperature
    public let minValidTemp: Temperature
    public let maxValidTemp: Temperature
    public let provenance: SecondaryFluidSourceProvenance

    public init(
        fluidKind: SecondaryFluidCatalogKind,
        concentration: Percentage,
        temperature: Temperature,
        density: Density,
        specificHeatCapacity: SpecificHeatCapacity,
        dynamicViscosity: DynamicViscosity,
        thermalConductivity: ThermalConductivity,
        freezeTemp: Temperature,
        minValidTemp: Temperature,
        maxValidTemp: Temperature,
        provenance: SecondaryFluidSourceProvenance
    ) {
        self.fluidKind = fluidKind
        self.concentration = concentration
        self.temperature = temperature
        self.density = density
        self.specificHeatCapacity = specificHeatCapacity
        self.dynamicViscosity = dynamicViscosity
        self.thermalConductivity = thermalConductivity
        self.freezeTemp = freezeTemp
        self.minValidTemp = minValidTemp
        self.maxValidTemp = maxValidTemp
        self.provenance = provenance
    }
}

// MARK: - Private JSON DTOs

private struct SecondaryFluidPointDTO: Codable {
    let tK: Double
    let densityKgM3: Double
    let cpJKgK: Double
    let viscosityPaS: Double
    let conductivityWMK: Double

    private enum CodingKeys: String, CodingKey {
        case tK = "T_K"
        case densityKgM3 = "density_kg_m3"
        case cpJKgK = "cp_J_kgK"
        case viscosityPaS = "viscosity_Pa_s"
        case conductivityWMK = "conductivity_W_mK"
    }
}

private struct SecondaryFluidTableDTO: Codable {
    let fluidKind: String
    let coolpropFluidString: String
    let concentrationMassFraction: Double
    let referencePressurePa: Double
    let tFreezeK: Double
    let tMinValidK: Double
    let tMaxValidK: Double
    let pointCount: Int
    let points: [SecondaryFluidPointDTO]

    private enum CodingKeys: String, CodingKey {
        case fluidKind = "fluid_kind"
        case coolpropFluidString = "coolprop_fluid_string"
        case concentrationMassFraction = "concentration_mass_fraction"
        case referencePressurePa = "reference_pressure_Pa"
        case tFreezeK = "t_freeze_K"
        case tMinValidK = "t_min_valid_K"
        case tMaxValidK = "t_max_valid_K"
        case pointCount = "point_count"
        case points
    }
}

private struct SecondaryFluidBundleDTO: Codable {
    let schemaVersion: String
    let status: String
    let coolpropVersion: String
    let backend: String
    let totalFluids: Int
    let totalPoints: Int
    let fluids: [SecondaryFluidTableDTO]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case status
        case coolpropVersion = "coolprop_version"
        case backend
        case totalFluids = "total_fluids"
        case totalPoints = "total_points"
        case fluids
    }
}

// MARK: - Loader & Zero-Extrapolation Evaluator

/// Loads verified CoolProp INCOMP secondary-fluid tables (`secondary_fluids_coolprop_v1.json`).
/// Enforces exact `(fluidKind, concentration)` matching and linear interpolation strictly within each fluid's tabulated temperature grid.
public final class SecondaryFluidCatalogLoader: Sendable {
    public let coolpropVersion: String
    public let backend: String
    public let tables: [SecondaryFluidTable]

    public init(jsonData: Data) throws {
        let dto: SecondaryFluidBundleDTO
        do {
            dto = try JSONDecoder().decode(SecondaryFluidBundleDTO.self, from: jsonData)
        } catch {
            throw EquipmentDatabaseError.invalidRecord("Failed to decode secondary fluids JSON: \(error.localizedDescription)")
        }

        guard dto.fluids.count == dto.totalFluids, !dto.fluids.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("Secondary fluids bundle fluid count mismatch.")
        }

        var loadedTables: [SecondaryFluidTable] = []
        var totalPts = 0

        for f in dto.fluids {
            guard let kind = SecondaryFluidCatalogKind(rawValue: f.fluidKind) else {
                throw EquipmentDatabaseError.invalidRecord("Unsupported secondary fluid kind: \(f.fluidKind)")
            }
            guard f.points.count == f.pointCount, f.points.count >= 2 else {
                throw EquipmentDatabaseError.invalidRecord("Invalid point count for \(f.coolpropFluidString).")
            }

            let conc = try Percentage(percent: f.concentrationMassFraction * 100.0)
            let pRef = try AbsolutePressure.pascal(f.referencePressurePa)
            let tFreeze = try Temperature.kelvin(f.tFreezeK)
            let tMin = try Temperature.kelvin(f.tMinValidK)
            let tMax = try Temperature.kelvin(f.tMaxValidK)

            let sortedPoints = try f.points.map { pt -> SecondaryFluidGridPoint in
                guard pt.tK.isFinite,
                      pt.densityKgM3.isFinite, pt.densityKgM3 > 0,
                      pt.cpJKgK.isFinite, pt.cpJKgK > 0,
                      pt.viscosityPaS.isFinite, pt.viscosityPaS > 0,
                      pt.conductivityWMK.isFinite, pt.conductivityWMK > 0
                else {
                    throw EquipmentDatabaseError.invalidRecord("Non-finite or non-positive property in \(f.coolpropFluidString).")
                }
                return SecondaryFluidGridPoint(
                    temperature: try Temperature.kelvin(pt.tK),
                    density: try Density.kgPerM3(pt.densityKgM3),
                    specificHeatCapacity: try SpecificHeatCapacity(value: pt.cpJKgK, unit: .joulePerKgK),
                    dynamicViscosity: try DynamicViscosity(value: pt.viscosityPaS, unit: .pascalSecond),
                    thermalConductivity: try ThermalConductivity.wPerMK(pt.conductivityWMK)
                )
            }.sorted { $0.temperature < $1.temperature }

            totalPts += sortedPoints.count
            loadedTables.append(
                SecondaryFluidTable(
                    fluidKind: kind,
                    coolpropFluidString: f.coolpropFluidString,
                    concentration: conc,
                    referencePressure: pRef,
                    freezeTemp: tFreeze,
                    minValidTemp: tMin,
                    maxValidTemp: tMax,
                    points: sortedPoints
                )
            )
        }

        guard totalPts == dto.totalPoints else {
            throw EquipmentDatabaseError.invalidRecord("Secondary fluids bundle total point count mismatch.")
        }

        self.coolpropVersion = dto.coolpropVersion
        self.backend = dto.backend
        self.tables = loadedTables
    }

    public convenience init(fileURL: URL) throws {
        let data = try Data(contentsOf: fileURL)
        try self.init(jsonData: data)
    }

    /// Evaluates verified secondary fluid properties strictly inside the tabulated grid for an exact `(fluidKind, concentration)`.
    /// Zero extrapolation is performed; unknown concentrations and out-of-range temperatures throw explicit errors.
    public func evaluate(
        fluidKind: SecondaryFluidCatalogKind,
        concentration: Percentage,
        temperature: Temperature
    ) throws -> SecondaryFluidEvaluationResult {
        let reqPct = concentration.percent
        guard let table = tables.first(where: {
            $0.fluidKind == fluidKind && abs($0.concentration.percent - reqPct) <= 1e-4
        }) else {
            throw EquipmentDatabaseError.envelopeMismatch(
                "No verified CoolProp table for fluid '\(fluidKind.rawValue)' at \(reqPct)% mass concentration (substitution/interpolation across concentrations is prohibited)."
            )
        }

        let pts = table.points
        let tK = temperature.value(in: .kelvin)
        let tMinK = pts.first!.temperature.value(in: .kelvin)
        let tMaxK = pts.last!.temperature.value(in: .kelvin)

        if tK < tMinK - 1e-6 || tK > tMaxK + 1e-6 {
            throw EquipmentDatabaseError.invalidRecord(
                "Temperature \(String(format: "%.2f", temperature.value(in: .celsius))) °C is outside verified range [\(String(format: "%.2f", tMinK - 273.15))..\(String(format: "%.2f", tMaxK - 273.15)) °C] for \(table.coolpropFluidString); extrapolation is prohibited."
            )
        }

        let clampedTK = max(tMinK, min(tMaxK, tK))
        var upper = 1
        while upper < pts.count - 1 && pts[upper].temperature.value(in: .kelvin) < clampedTK {
            upper += 1
        }
        let lo = pts[upper - 1]
        let hi = pts[upper]
        let t0 = lo.temperature.value(in: .kelvin)
        let t1 = hi.temperature.value(in: .kelvin)
        let alpha = (t1 > t0) ? (clampedTK - t0) / (t1 - t0) : 0.0

        func lerp(_ a: Double, _ b: Double) -> Double { a + alpha * (b - a) }

        let rho = lerp(lo.density.value(in: .kgPerCubicMeter), hi.density.value(in: .kgPerCubicMeter))
        let cp = lerp(lo.specificHeatCapacity.value(in: .joulePerKgK), hi.specificHeatCapacity.value(in: .joulePerKgK))
        let mu = lerp(lo.dynamicViscosity.value(in: .pascalSecond), hi.dynamicViscosity.value(in: .pascalSecond))
        let k = lerp(lo.thermalConductivity.value(in: .wPerMK), hi.thermalConductivity.value(in: .wPerMK))

        let provenance = SecondaryFluidSourceProvenance(
            sourceId: "coolprop-\(coolpropVersion)-incomp",
            documentCode: "CoolProp \(coolpropVersion) \(backend) (\(table.coolpropFluidString))",
            coolpropVersion: coolpropVersion,
            backend: backend,
            coolpropFluidString: table.coolpropFluidString,
            referencePressure: table.referencePressure
        )

        return SecondaryFluidEvaluationResult(
            fluidKind: table.fluidKind,
            concentration: table.concentration,
            temperature: temperature,
            density: try Density.kgPerM3(rho),
            specificHeatCapacity: try SpecificHeatCapacity(value: cp, unit: .joulePerKgK),
            dynamicViscosity: try DynamicViscosity(value: mu, unit: .pascalSecond),
            thermalConductivity: try ThermalConductivity.wPerMK(k),
            freezeTemp: table.freezeTemp,
            minValidTemp: pts.first!.temperature,
            maxValidTemp: pts.last!.temperature,
            provenance: provenance
        )
    }
}
