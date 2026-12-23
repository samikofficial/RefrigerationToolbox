import CoreUnits
import Foundation

// MARK: - Input / Output Types (Zero Bare Double)

public struct PsychrometricsInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let dryBulbTemp: Temperature
    public let relativeHumidity: Percentage
    public let atmosphericReference: AtmosphericReference
    public let surfaceTemp: Temperature?

    public init(
        mode: CalculationMode = .detailed,
        dryBulbTemp: Temperature,
        relativeHumidity: Percentage,
        atmosphericReference: AtmosphericReference = .standardSeaLevel,
        surfaceTemp: Temperature? = nil
    ) {
        self.mode = mode
        self.dryBulbTemp = dryBulbTemp
        self.relativeHumidity = relativeHumidity
        self.atmosphericReference = atmosphericReference
        self.surfaceTemp = surfaceTemp
    }
}

public struct PsychrometricsOutput: Sendable, Hashable, Codable {
    public let dryBulbTemp: Temperature
    public let relativeHumidity: Percentage
    public let atmosphericReference: AtmosphericReference
    public let saturationVaporPressure: AbsolutePressure
    public let partialVaporPressure: AbsolutePressure
    public let dewPointTemp: Temperature
    public let wetBulbTemp: Temperature
    /// Humidity ratio `W` in `kg_w / kg_da`.
    public let humidityRatio: DimensionlessRatio
    /// Specific enthalpy `h` in `kJ / kg_da` (referenced to 0 °C dry air).
    public let specificEnthalpy: Enthalpy
    /// Moist air density `(1 + W) / v` in `kg / m³`.
    public let moistAirDensity: Density
    /// `true` when `surfaceTemp < dewPointTemp` (if `surfaceTemp` provided).
    public let condensationRisk: Bool?
    /// `true` when `surfaceTemp < dewPointTemp && surfaceTemp <= 0 °C` (if `surfaceTemp` provided).
    public let frostRisk: Bool?

    public init(
        dryBulbTemp: Temperature,
        relativeHumidity: Percentage,
        atmosphericReference: AtmosphericReference,
        saturationVaporPressure: AbsolutePressure,
        partialVaporPressure: AbsolutePressure,
        dewPointTemp: Temperature,
        wetBulbTemp: Temperature,
        humidityRatio: DimensionlessRatio,
        specificEnthalpy: Enthalpy,
        moistAirDensity: Density,
        condensationRisk: Bool?,
        frostRisk: Bool?
    ) {
        self.dryBulbTemp = dryBulbTemp
        self.relativeHumidity = relativeHumidity
        self.atmosphericReference = atmosphericReference
        self.saturationVaporPressure = saturationVaporPressure
        self.partialVaporPressure = partialVaporPressure
        self.dewPointTemp = dewPointTemp
        self.wetBulbTemp = wetBulbTemp
        self.humidityRatio = humidityRatio
        self.specificEnthalpy = specificEnthalpy
        self.moistAirDensity = moistAirDensity
        self.condensationRisk = condensationRisk
        self.frostRisk = frostRisk
    }
}

// MARK: - Psychrometrics Calculator (ASHRAE Fundamentals Ch. 1)

/// Pure, deterministic, `Sendable` moist-air psychrometrics calculator using
/// Hyland–Wexler saturation vapor pressure correlations (ASHRAE Handbook — Fundamentals, Ch. 1).
public struct PsychrometricsCalculator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-fundamentals-ch1-psychrometrics",
        documentCode: "ASHRAE Handbook — Fundamentals, Ch. 1 Psychrometrics",
        version: "2017/2021 (Hyland-Wexler)",
        sectionOrPage: "Eqs. 5, 6, 22, 32, 35, 37"
    )

    public init() {}

    public func calculate(input: PsychrometricsInput) -> CalculationResult<PsychrometricsOutput> {
        var warnings: [CalculationWarning] = []
        var blockers: [CalculationWarning] = []
        var assumptions: [CalculationAssumption] = []
        var steps: [TraceStep] = []

        if input.mode == .fast {
            assumptions.append(
                CalculationAssumption(
                    parameter: "atmosphericReference",
                    assumedValueDisplay: String(format: "%.5f bar(a)", input.atmosphericReference.pressure.value(in: .bar)),
                    justification: "Standard sea-level atmospheric pressure used in fast mode.",
                    normativeBasis: "ISO 2533 / ASHRAE Fundamentals Ch. 1"
                )
            )
        }

        let tC = input.dryBulbTemp.value(in: .celsius)
        let tK = input.dryBulbTemp.value(in: .kelvin)
        let rhPct = input.relativeHumidity.percent
        let pAtmPa = input.atmosphericReference.pressure.value(in: .pascal)

        // Boundary validation
        guard tC.isFinite, tC >= -50.0, tC <= 80.0 else {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PSY_DRY_BULB_OUT_OF_RANGE",
                    message: "Dry-bulb temperature \(String(format: "%.2f", tC)) °C is outside valid range [-50, +80] °C."
                )
            )
            return Self.blockedResult(mode: input.mode, assumptions: assumptions, warnings: warnings, blockers: blockers)
        }
        guard rhPct.isFinite, rhPct > 0.0, rhPct <= 100.0 else {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PSY_RH_OUT_OF_RANGE",
                    message: "Relative humidity \(String(format: "%.2f", rhPct))% must be in (0, 100]% to compute dew point."
                )
            )
            return Self.blockedResult(mode: input.mode, assumptions: assumptions, warnings: warnings, blockers: blockers)
        }
        guard pAtmPa.isFinite, pAtmPa > 0.0 else {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PSY_ATM_PRESSURE_INVALID",
                    message: "Atmospheric pressure must be strictly positive."
                )
            )
            return Self.blockedResult(mode: input.mode, assumptions: assumptions, warnings: warnings, blockers: blockers)
        }

        // 1. Saturation & partial vapor pressures (Hyland-Wexler)
        let pwsPa = Self.saturationVaporPressurePa(tempK: tK)
        let pwPa = (rhPct / 100.0) * pwsPa
        guard pwPa < pAtmPa else {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PSY_VAPOR_PRESSURE_EXCEEDS_ATM",
                    message: "Partial vapor pressure exceeds atmospheric pressure; moist-air mixture formula is invalid."
                )
            )
            return Self.blockedResult(mode: input.mode, assumptions: assumptions, warnings: warnings, blockers: blockers)
        }

        // 2. Humidity ratio W [kg_w / kg_da]
        let w = 0.621945 * pwPa / (pAtmPa - pwPa)

        // 3. Specific enthalpy h [kJ / kg_da]
        let hKJ = 1.006 * tC + w * (2501.0 + 1.86 * tC)

        // 4. Specific volume v [m^3 / kg_da] & moist air density [kg / m^3]
        let pAtmKPa = pAtmPa / 1000.0
        let vSpecific = 0.287042 * tK * (1.0 + 1.607858 * w) / pAtmKPa
        let densityKgM3 = (1.0 + w) / vSpecific

        // 5. Dew-point temperature via exact bisection
        let tDewC = Self.solveDewPointCelsius(targetPwPa: pwPa, upperBoundC: tC)

        // 6. Wet-bulb temperature via exact ASHRAE psychrometric balance bisection
        let tWetC = Self.solveWetBulbCelsius(
            dryBulbC: tC,
            humidityRatio: w,
            pAtmPa: pAtmPa,
            lowerBoundC: tDewC
        )

        // 7. Optional surface condensation / frost risk
        let condensationRisk: Bool?
        let frostRisk: Bool?
        if let surf = input.surfaceTemp {
            let surfC = surf.value(in: .celsius)
            let isCondensing = surfC < tDewC
            condensationRisk = isCondensing
            frostRisk = isCondensing && surfC <= 0.0
            if isCondensing {
                warnings.append(
                    CalculationWarning(
                        severity: .warning,
                        code: frostRisk == true ? "PSY_FROST_RISK" : "PSY_CONDENSATION_RISK",
                        message: frostRisk == true
                            ? "Surface temperature (\(String(format: "%.2f", surfC)) °C) is below dew point (\(String(format: "%.2f", tDewC)) °C) and <= 0 °C: frost risk."
                            : "Surface temperature (\(String(format: "%.2f", surfC)) °C) is below dew point (\(String(format: "%.2f", tDewC)) °C): condensation risk."
                    )
                )
            }
        } else {
            condensationRisk = nil
            frostRisk = nil
        }

        do {
            let output = PsychrometricsOutput(
                dryBulbTemp: input.dryBulbTemp,
                relativeHumidity: input.relativeHumidity,
                atmosphericReference: input.atmosphericReference,
                saturationVaporPressure: try AbsolutePressure(value: pwsPa, unit: .pascal),
                partialVaporPressure: try AbsolutePressure(value: pwPa, unit: .pascal),
                dewPointTemp: try Temperature.celsius(tDewC),
                wetBulbTemp: try Temperature.celsius(tWetC),
                humidityRatio: try DimensionlessRatio(rawRatio: w),
                specificEnthalpy: try Enthalpy(value: hKJ, unit: .kilojoulePerKg),
                moistAirDensity: try Density(value: densityKgM3, unit: .kgPerCubicMeter),
                condensationRisk: condensationRisk,
                frostRisk: frostRisk
            )

            steps = [
                TraceStep(
                    formulaId: "psy-1",
                    description: "Hyland-Wexler saturation & partial vapor pressure",
                    equation: "p_w = (RH / 100) * p_ws(T_db)",
                    resultDisplay: String(format: "p_ws=%.1f Pa, p_w=%.1f Pa", pwsPa, pwPa),
                    sourceRef: Self.sourceCitation.sourceId
                ),
                TraceStep(
                    formulaId: "psy-2",
                    description: "ASHRAE humidity ratio",
                    equation: "W = 0.621945 * p_w / (p_atm - p_w)",
                    resultDisplay: String(format: "W=%.6f kg_w/kg_da", w),
                    sourceRef: Self.sourceCitation.sourceId
                ),
                TraceStep(
                    formulaId: "psy-3",
                    description: "ASHRAE enthalpy & moist air density",
                    equation: "h = 1.006*t + W*(2501 + 1.86*t); rho = (1 + W) / v",
                    resultDisplay: String(format: "h=%.3f kJ/kg_da, rho=%.4f kg/m3", hKJ, densityKgM3),
                    sourceRef: Self.sourceCitation.sourceId
                ),
                TraceStep(
                    formulaId: "psy-4",
                    description: "Dew-point and wet-bulb balance",
                    equation: "p_ws(T_dp)=p_w; ASHRAE Eq. 35/37 for T_wb",
                    resultDisplay: String(format: "T_dp=%.2f C, T_wb=%.2f C", tDewC, tWetC),
                    sourceRef: Self.sourceCitation.sourceId
                )
            ]

            let status: CalculationStatus = warnings.contains(where: { $0.severity == .warning })
                ? .warning
                : .valid

            return CalculationResult(
                output: output,
                status: status,
                warnings: warnings,
                blockers: blockers,
                trace: CalculationTrace(
                    moduleId: .m02,
                    mode: input.mode,
                    inputs: [
                        TracedInput(key: "dryBulbTemp", label: "Dry-bulb temperature", valueDisplay: String(format: "%.3f °C", tC)),
                        TracedInput(key: "relativeHumidity", label: "Relative humidity", valueDisplay: String(format: "%.2f %%", rhPct)),
                        TracedInput(key: "atmosphericPressure", label: "Atmospheric pressure", valueDisplay: String(format: "%.1f Pa(a)", pAtmPa))
                    ],
                    assumptions: assumptions,
                    steps: steps,
                    warnings: warnings,
                    blockers: blockers,
                    sources: [Self.sourceCitation]
                )
            )
        } catch {
            blockers.append(
                CalculationWarning(
                    severity: .blocker,
                    code: "PSY_UNIT_ERROR",
                    message: "Failed to construct typed psychrometric output: \(error.localizedDescription)"
                )
            )
            return Self.blockedResult(mode: input.mode, assumptions: assumptions, warnings: warnings, blockers: blockers)
        }
    }

    // MARK: - Hyland-Wexler & Iterative Solvers

    static func saturationVaporPressurePa(tempK: Double) -> Double {
        if tempK >= 273.15 {
            let c8 = -5.8002206e3
            let c9 = 1.3914993
            let c10 = -4.8640239e-2
            let c11 = 4.1764768e-5
            let c12 = -1.4452093e-8
            let c13 = 6.5459673
            let lnP = c8 / tempK + c9 + c10 * tempK + c11 * tempK * tempK + c12 * tempK * tempK * tempK + c13 * log(tempK)
            return exp(lnP)
        } else {
            let c1 = -5.6745359e3
            let c2 = 6.3925247
            let c3 = -9.6778430e-3
            let c4 = 6.2215701e-7
            let c5 = 2.0747825e-9
            let c6 = -9.4840240e-13
            let c7 = 4.1635019
            let t2 = tempK * tempK
            let t3 = t2 * tempK
            let t4 = t3 * tempK
            let lnP = c1 / tempK + c2 + c3 * tempK + c4 * t2 + c5 * t3 + c6 * t4 + c7 * log(tempK)
            return exp(lnP)
        }
    }

    private static func solveDewPointCelsius(targetPwPa: Double, upperBoundC: Double) -> Double {
        var lo = -90.0
        var hi = upperBoundC
        for _ in 0..<64 {
            let mid = 0.5 * (lo + hi)
            let pMid = saturationVaporPressurePa(tempK: mid + 273.15)
            if pMid < targetPwPa {
                lo = mid
            } else {
                hi = mid
            }
        }
        return 0.5 * (lo + hi)
    }

    private static func humidityRatioFromWetBulb(
        dryBulbC: Double,
        wetBulbC: Double,
        pAtmPa: Double
    ) -> Double {
        let pwsWB = saturationVaporPressurePa(tempK: wetBulbC + 273.15)
        let wsWB = 0.621945 * pwsWB / max(1.0, pAtmPa - pwsWB)
        if wetBulbC >= 0.0 {
            let num = (2501.0 - 2.326 * wetBulbC) * wsWB - 1.006 * (dryBulbC - wetBulbC)
            let den = 2501.0 + 1.86 * dryBulbC - 4.186 * wetBulbC
            return num / den
        } else {
            let num = (2830.0 - 0.24 * wetBulbC) * wsWB - 1.006 * (dryBulbC - wetBulbC)
            let den = 2830.0 + 1.86 * dryBulbC - 2.1 * wetBulbC
            return num / den
        }
    }

    private static func solveWetBulbCelsius(
        dryBulbC: Double,
        humidityRatio: Double,
        pAtmPa: Double,
        lowerBoundC: Double
    ) -> Double {
        var lo = lowerBoundC
        var hi = dryBulbC
        for _ in 0..<64 {
            let mid = 0.5 * (lo + hi)
            let wCalc = humidityRatioFromWetBulb(dryBulbC: dryBulbC, wetBulbC: mid, pAtmPa: pAtmPa)
            if wCalc < humidityRatio {
                lo = mid
            } else {
                hi = mid
            }
        }
        return 0.5 * (lo + hi)
    }

    private static func blockedResult(
        mode: CalculationMode,
        assumptions: [CalculationAssumption],
        warnings: [CalculationWarning],
        blockers: [CalculationWarning]
    ) -> CalculationResult<PsychrometricsOutput> {
        CalculationResult(
            output: nil,
            status: .blocked,
            warnings: warnings,
            blockers: blockers,
            trace: CalculationTrace(
                moduleId: .m02,
                mode: mode,
                inputs: [],
                assumptions: assumptions,
                steps: [],
                warnings: warnings,
                blockers: blockers,
                sources: [sourceCitation]
            )
        )
    }
}
