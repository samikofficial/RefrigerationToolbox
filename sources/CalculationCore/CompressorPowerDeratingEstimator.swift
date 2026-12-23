import CoreUnits
import Foundation

// MARK: - Compressor VFD Frequency Scaling & Altitude Derating (Zero Bare Double)

public struct CompressorPowerDeratingInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let nominalPower: ElectricalPower
    public let nominalFrequency: Frequency
    public let actualFrequency: Frequency
    /// Explicit minimum allowable VFD operating frequency (no hidden defaults).
    public let minAllowedFrequency: Frequency
    /// Explicit maximum allowable VFD operating frequency (no hidden defaults).
    public let maxAllowedFrequency: Frequency
    /// Site elevation above mean sea level (`[0, 11000] m`).
    public let siteAltitude: Length
    /// Site ambient dry-bulb temperature for air-density cooling check.
    public let ambientTemp: Temperature

    public init(
        mode: CalculationMode = .detailed,
        nominalPower: ElectricalPower,
        nominalFrequency: Frequency,
        actualFrequency: Frequency,
        minAllowedFrequency: Frequency,
        maxAllowedFrequency: Frequency,
        siteAltitude: Length,
        ambientTemp: Temperature
    ) {
        self.mode = mode
        self.nominalPower = nominalPower
        self.nominalFrequency = nominalFrequency
        self.actualFrequency = actualFrequency
        self.minAllowedFrequency = minAllowedFrequency
        self.maxAllowedFrequency = maxAllowedFrequency
        self.siteAltitude = siteAltitude
        self.ambientTemp = ambientTemp
    }
}

public struct CompressorPowerDeratingOutput: Sendable, Hashable, Codable {
    public let frequencyRatio: DimensionlessRatio
    public let frequencyScaledPower: ElectricalPower
    public let siteAtmosphericPressure: AbsolutePressure
    public let airDensityRatio: DimensionlessRatio
    /// Capped at `1.0` so cold/dense air never artificially upsizes the motor rating.
    public let altitudeCoolingDeratingFactor: DimensionlessRatio
    public let deratedMotorPowerLimit: ElectricalPower
    public let isWithinDeratedMotorLimit: Bool
}

// MARK: - Estimator

/// Deterministic VFD frequency scaling and ISO 2533 site altitude air-density derating estimator.
/// Strictly blocks out-of-envelope frequencies (zero extrapolation) and invalid/non-positive inputs.
public struct CompressorPowerDeratingEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "iso-2533-iec-60034-1-derating",
        documentCode: "ISO 2533 (ISA) / IEC 60034-1",
        version: "Standard atmosphere & motor cooling",
        sectionOrPage: "Barometric air-density ratio & positive-displacement VFD speed scaling"
    )

    public init() {}

    public func estimate(input: CompressorPowerDeratingInput) -> CalculationResult<CompressorPowerDeratingOutput> {
        var trace = TraceBuilder(moduleId: .m03, mode: input.mode)
        trace.addInput("nominalPower", label: "Nominal Power", value: String(format: "%.3f kW", input.nominalPower.value(in: .kilowatt)))
        trace.addInput("nominalFrequency", label: "Nominal Frequency", value: String(format: "%.1f Hz", input.nominalFrequency.value(in: .hertz)))
        trace.addInput("actualFrequency", label: "Actual Frequency", value: String(format: "%.1f Hz", input.actualFrequency.value(in: .hertz)))
        trace.addInput("allowedRange", label: "Allowed VFD Range", value: String(format: "[%.1f, %.1f] Hz", input.minAllowedFrequency.value(in: .hertz), input.maxAllowedFrequency.value(in: .hertz)))
        trace.addInput("siteAltitude", label: "Site Altitude", value: String(format: "%.0f m", input.siteAltitude.value(in: .meter)))
        trace.addInput("ambientTemp", label: "Ambient Temp", value: String(format: "%.1f °C", input.ambientTemp.value(in: .celsius)))
        trace.addSource(Self.sourceCitation)

        let pNomKW = input.nominalPower.value(in: .kilowatt)
        guard pNomKW.isFinite, pNomKW > 0.0 else {
            trace.addBlocker(code: "DERATE_NON_POSITIVE_POWER", message: "nominalPower must be finite and strictly positive (> 0 kW).")
            return trace.build(output: nil)
        }

        let fNom = input.nominalFrequency.value(in: .hertz)
        let fAct = input.actualFrequency.value(in: .hertz)
        let fMin = input.minAllowedFrequency.value(in: .hertz)
        let fMax = input.maxAllowedFrequency.value(in: .hertz)

        guard fNom.isFinite, fNom > 0.0,
              fAct.isFinite, fAct > 0.0,
              fMin.isFinite, fMin > 0.0,
              fMax.isFinite, fMax >= fMin
        else {
            trace.addBlocker(code: "DERATE_INVALID_FREQUENCY", message: "All frequencies must be finite and strictly positive with minAllowed <= maxAllowed.")
            return trace.build(output: nil)
        }

        guard fAct >= fMin, fAct <= fMax else {
            trace.addBlocker(
                code: "DERATE_VFD_OUT_OF_RANGE",
                message: String(format: "actualFrequency %.2f Hz is outside allowed envelope [%.2f, %.2f] Hz.", fAct, fMin, fMax)
            )
            return trace.build(output: nil)
        }

        let altM = input.siteAltitude.value(in: .meter)
        guard altM.isFinite, altM >= 0.0, altM <= 11_000.0 else {
            trace.addBlocker(
                code: "DERATE_ALTITUDE_OUT_OF_RANGE",
                message: String(format: "siteAltitude %.1f m must be within [0, 11000] m (ISA troposphere).", altM)
            )
            return trace.build(output: nil)
        }

        let tAmbK = input.ambientTemp.value(in: .kelvin)
        guard tAmbK.isFinite, tAmbK > 0.0 else {
            trace.addBlocker(code: "DERATE_INVALID_AMBIENT_TEMP", message: "ambientTemp must be finite and > 0 K.")
            return trace.build(output: nil)
        }

        // VFD constant-torque scaling
        let fRatio = fAct / fNom
        let pScaledKW = pNomKW * fRatio

        // ISO 2533 troposphere barometric pressure & ideal-gas density ratio vs sea level (288.15 K, 101325 Pa)
        let p0Pa = 101_325.0
        let t0K = 288.15
        let pSitePa = p0Pa * pow(1.0 - 2.25577e-5 * altM, 5.25588)
        let rhoRatio = (pSitePa / p0Pa) * (t0K / tAmbK)
        let deratingFactor = min(1.0, rhoRatio)
        let pLimitKW = pNomKW * deratingFactor
        let isWithinLimit = pScaledKW <= pLimitKW

        if !isWithinLimit {
            trace.addWarning(
                code: "DERATE_EXCEEDS_MOTOR_LIMIT",
                message: String(format: "Scaled power %.2f kW exceeds altitude/ambient derated motor limit %.2f kW.", pScaledKW, pLimitKW)
            )
        }

        do {
            let output = CompressorPowerDeratingOutput(
                frequencyRatio: try DimensionlessRatio(rawRatio: fRatio),
                frequencyScaledPower: try ElectricalPower.kW(pScaledKW),
                siteAtmosphericPressure: try AbsolutePressure(value: pSitePa, unit: .pascal),
                airDensityRatio: try DimensionlessRatio(rawRatio: rhoRatio),
                altitudeCoolingDeratingFactor: try DimensionlessRatio(rawRatio: deratingFactor),
                deratedMotorPowerLimit: try ElectricalPower.kW(pLimitKW),
                isWithinDeratedMotorLimit: isWithinLimit
            )

            trace.addStep(
                id: "derating-vfd-isa",
                description: "Apply constant-torque VFD frequency scaling and ISA 2533 air-density cooling derating",
                equation: "P_vfd = P_nom*(f/f_nom); f_alt = min(1, (P_site/P_0)*(T_0/T_amb))",
                result: String(format: "P_vfd=%.3f kW, f_alt=%.4f, P_limit=%.3f kW", pScaledKW, deratingFactor, pLimitKW),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "DERATE_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
