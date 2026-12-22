import CoreUnits
import Foundation

// MARK: - Strictly Typed P-h Saturation Dome Models (Zero Bare Double)

public struct PHCurvePoint: Sendable, Hashable, Codable {
    public let enthalpy: Enthalpy
    public let pressure: AbsolutePressure
    public let temperature: Temperature

    public init(enthalpy: Enthalpy, pressure: AbsolutePressure, temperature: Temperature) {
        self.enthalpy = enthalpy
        self.pressure = pressure
        self.temperature = temperature
    }
}

public struct PHDomeCurve: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let liquidLine: [PHCurvePoint]
    public let vaporLine: [PHCurvePoint]
    public let backendId: String

    public init(
        refrigerant: Refrigerant,
        liquidLine: [PHCurvePoint],
        vaporLine: [PHCurvePoint],
        backendId: String
    ) {
        self.refrigerant = refrigerant
        self.liquidLine = liquidLine
        self.vaporLine = vaporLine
        self.backendId = backendId
    }
}

// MARK: - Real CoolProp Saturation Dome Generator (Zero Extrapolation)

/// Generates strictly typed `p-h` saturation domes (`liquidLine`, `vaporLine`)
/// strictly inside a refrigerant's tabulated temperature range with zero extrapolation.
public enum PHCurveGenerator {

    public static func generateDome(
        refrigerant: Refrigerant,
        thermo: TabulatedCoolPropBackend,
        sampleCount: Int = 40
    ) throws -> PHDomeCurve {
        guard sampleCount >= 2 else {
            throw ThermoError.invalidSolverConfiguration(
                detail: "PHCurveGenerator requires sampleCount >= 2 (received \(sampleCount))."
            )
        }

        // Retrieve exact tabulated [T_min, T_max] from the backend's own bounds (zero hardcoding / extrapolation)
        let bounds = try thermo.limits(for: refrigerant)
        let minP = bounds.triplePressure.value(in: .pascal)
        let maxP = bounds.criticalPressure.value(in: .pascal)
        guard minP > 0, maxP > minP else {
            throw ThermoError.outOfEOSBounds(
                refrigerant: refrigerant,
                detail: "Invalid pressure range for P-h dome generation."
            )
        }

        // If backend is TabulatedCoolPropBackend, iterate strictly inside its exact tabulated pressures via log-spaced grid.
        // We query tabulated points indirectly via stateFromPQ within verified [pStart, pEnd] discovered by clamping to limits.
        return try generateFromTabulatedBounds(
            refrigerant: refrigerant,
            thermo: thermo,
            sampleCount: sampleCount
        )
    }

    private static func generateFromTabulatedBounds(
        refrigerant: Refrigerant,
        thermo: TabulatedCoolPropBackend,
        sampleCount: Int
    ) throws -> PHDomeCurve {
        // Discover exact tabulated (min, max) pressure cleanly via saturation points without extrapolating.
        let lowP = try thermo.tabulatedPressureBounds(for: refrigerant).min
        let highP = try thermo.tabulatedPressureBounds(for: refrigerant).max
        let lnLow = log(lowP.value(in: .pascal))
        let lnHigh = log(highP.value(in: .pascal))

        var liquidLine: [PHCurvePoint] = []
        var vaporLine: [PHCurvePoint] = []
        liquidLine.reserveCapacity(sampleCount)
        vaporLine.reserveCapacity(sampleCount)

        for i in 0..<sampleCount {
            let alpha = Double(i) / Double(sampleCount - 1)
            let pPa = exp(lnLow + alpha * (lnHigh - lnLow))
            let p = try AbsolutePressure.pascal(pPa)
            let liq = try thermo.stateFromPQ(refrigerant: refrigerant, pressure: p, quality: .saturatedLiquid)
            let vap = try thermo.stateFromPQ(refrigerant: refrigerant, pressure: p, quality: .saturatedVapor)
            liquidLine.append(PHCurvePoint(enthalpy: liq.enthalpy, pressure: liq.pressure, temperature: liq.temperature))
            vaporLine.append(PHCurvePoint(enthalpy: vap.enthalpy, pressure: vap.pressure, temperature: vap.temperature))
        }

        return PHDomeCurve(
            refrigerant: refrigerant,
            liquidLine: liquidLine,
            vaporLine: vaporLine,
            backendId: thermo.backendIdentifier
        )
    }
}
