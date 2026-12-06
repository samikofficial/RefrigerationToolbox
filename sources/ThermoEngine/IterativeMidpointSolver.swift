import Foundation
import CoreUnits

/// Bounded root-finder solving `0.5 * (T_bubble(P) + T_dew(P)) = T_mid` over `(P_triple, P_crit)`
/// because CoolProp does not expose a direct `(T_mid, midpoint)` input pair.
public struct IterativeMidpointSolver: Sendable {
    public let tolerance: TemperatureDelta
    public let maxIterations: Int

    public static let standard: IterativeMidpointSolver = {
        do {
            return try IterativeMidpointSolver(
                tolerance: try TemperatureDelta.kelvinDelta(1e-6),
                maxIterations: 100
            )
        } catch {
            preconditionFailure("Invalid built-in IterativeMidpointSolver defaults: \(error)")
        }
    }()

    public init(tolerance: TemperatureDelta, maxIterations: Int = 100) throws {
        guard tolerance > .zero else {
            throw ThermoError.invalidSolverConfiguration(
                detail: "Midpoint solver tolerance must be > 0 ΔK, got \(tolerance.value(in: .kelvinDelta)) ΔK."
            )
        }
        guard maxIterations > 0 else {
            throw ThermoError.invalidSolverConfiguration(
                detail: "Midpoint solver maxIterations must be > 0, got \(maxIterations)."
            )
        }
        self.tolerance = tolerance
        self.maxIterations = maxIterations
    }

    public func solve(
        refrigerant: Refrigerant,
        targetMidpointTemp: Temperature,
        limits: RefrigerantLimits,
        evaluateAtPressure: (AbsolutePressure) throws -> SaturationPair
    ) throws -> SaturationPair {
        let targetK = targetMidpointTemp.value(in: .kelvin)
        let tripleK = limits.tripleTemp.value(in: .kelvin)
        let critK = limits.criticalTemp.value(in: .kelvin)

        guard targetK > tripleK else {
            throw ThermoError.belowTriplePoint(
                refrigerant: refrigerant,
                temperature: targetMidpointTemp,
                pressure: nil
            )
        }
        guard targetK < critK else {
            throw ThermoError.criticalPointExceeded(
                refrigerant: refrigerant,
                temperature: targetMidpointTemp,
                pressure: nil
            )
        }

        // Strict interior bracket within (P_triple, P_crit) avoiding exact singular endpoints.
        let pTriplePa = limits.triplePressure.value(in: .pascal)
        let pCritPa = limits.criticalPressure.value(in: .pascal)
        guard pCritPa > pTriplePa else {
            throw ThermoError.outOfEOSBounds(
                refrigerant: refrigerant,
                detail: "Critical pressure must exceed triple-point pressure."
            )
        }

        let epsTriple = 1.0 + 1e-6
        let epsCrit = 1.0 - 1e-6
        var lowPa = pTriplePa * epsTriple
        var highPa = pCritPa * epsCrit
        if lowPa >= highPa {
            throw ThermoError.outOfEOSBounds(
                refrigerant: refrigerant,
                detail: "Degenerate saturation pressure bracket."
            )
        }

        var lowPair = try evaluateAtPressure(try .pascal(lowPa))
        var highPair = try evaluateAtPressure(try .pascal(highPa))
        var fLow = lowPair.temperature(for: .midpoint).value(in: .kelvin) - targetK
        var fHigh = highPair.temperature(for: .midpoint).value(in: .kelvin) - targetK

        let toleranceK = tolerance.value(in: .kelvinDelta)
        if abs(fLow) <= toleranceK { return lowPair }
        if abs(fHigh) <= toleranceK { return highPair }

        if fLow > 0.0 {
            throw ThermoError.belowTriplePoint(
                refrigerant: refrigerant,
                temperature: targetMidpointTemp,
                pressure: lowPair.pressure
            )
        }
        if fHigh < 0.0 {
            throw ThermoError.criticalPointExceeded(
                refrigerant: refrigerant,
                temperature: targetMidpointTemp,
                pressure: highPair.pressure
            )
        }

        // Safe bracketed secant + bisection (Illinois/regula-falsi fallback to bisection) in log-pressure space,
        // where saturation temperature is nearly linear in ln(P).
        for iteration in 0..<maxIterations {
            let lnLow = log(lowPa)
            let lnHigh = log(highPa)

            let candidateLn: Double
            let denom = fHigh - fLow
            if abs(denom) > 1e-12 {
                let secant = lnLow - fLow * (lnHigh - lnLow) / denom
                // Keep strictly inside middle 90% of bracket to prevent slow one-sided convergence.
                let margin = 0.05 * (lnHigh - lnLow)
                if secant > lnLow + margin && secant < lnHigh - margin {
                    candidateLn = secant
                } else {
                    candidateLn = 0.5 * (lnLow + lnHigh)
                }
            } else {
                candidateLn = 0.5 * (lnLow + lnHigh)
            }

            let midPa = exp(candidateLn)
            let midPair = try evaluateAtPressure(try .pascal(midPa))
            let fMid = midPair.temperature(for: .midpoint).value(in: .kelvin) - targetK

            if abs(fMid) <= toleranceK {
                return midPair
            }

            if (lnHigh - lnLow) <= 1e-12 {
                throw ThermoError.midpointConvergenceFailed(
                    targetTemp: targetMidpointTemp,
                    iterations: iteration + 1
                )
            }

            if fMid < 0.0 {
                lowPa = midPa
                lowPair = midPair
                fLow = fMid
            } else {
                highPa = midPa
                highPair = midPair
                fHigh = fMid
            }
        }

        throw ThermoError.midpointConvergenceFailed(
            targetTemp: targetMidpointTemp,
            iterations: maxIterations
        )
    }
}
