import CoreUnits
import Foundation
import ThermoEngine

// MARK: - Input & Output Types

public struct M11EnvelopeSuperheatLimits: Sendable, Hashable, Codable {
    public let minSuctionSuperheat: TemperatureDelta
    public let maxSuctionGasTemp: Temperature

    public init(minSuctionSuperheat: TemperatureDelta, maxSuctionGasTemp: Temperature) {
        self.minSuctionSuperheat = minSuctionSuperheat
        self.maxSuctionGasTemp = maxSuctionGasTemp
    }
}

public struct M11VerifiedRefrigerantMetadata: Sendable, Hashable, Codable {
    public let gwp100: DimensionlessRatio?
    public let lfl: Density?
    public let atelOrPracticalLimit: Density?
    public let approvedOils: [String]
    public let sourceCitation: SourceCitation

    public init(
        gwp100: DimensionlessRatio? = nil,
        lfl: Density? = nil,
        atelOrPracticalLimit: Density? = nil,
        approvedOils: [String] = [],
        sourceCitation: SourceCitation
    ) {
        self.gwp100 = gwp100
        self.lfl = lfl
        self.atelOrPracticalLimit = atelOrPracticalLimit
        self.approvedOils = approvedOils
        self.sourceCitation = sourceCitation
    }
}

public enum M11Operation: Sendable, Hashable, Codable {
    case pressureFromTemperature(
        temperature: Temperature,
        reference: TemperatureReference?,
        atmosphericReference: AtmosphericReference? = nil
    )
    case temperatureFromPressure(
        pressure: Pressure,
        atmosphericReference: AtmosphericReference? = nil
    )
    case fieldSuperheatAndSubcooling(
        suctionPressure: Pressure,
        suctionGasTemp: Temperature,
        liquidPressure: Pressure,
        liquidTemp: Temperature,
        atmosphericReference: AtmosphericReference? = nil,
        envelopeLimits: M11EnvelopeSuperheatLimits? = nil
    )
    case saturationTable(
        startTemp: Temperature,
        endTemp: Temperature,
        step: TemperatureDelta,
        reference: TemperatureReference?,
        atmosphericReference: AtmosphericReference? = nil
    )
}

public struct M11Input: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let refrigerant: Refrigerant
    public let operation: M11Operation
    public let verifiedMetadata: M11VerifiedRefrigerantMetadata?

    public init(
        mode: CalculationMode,
        refrigerant: Refrigerant,
        operation: M11Operation,
        verifiedMetadata: M11VerifiedRefrigerantMetadata? = nil
    ) {
        self.mode = mode
        self.refrigerant = refrigerant
        self.operation = operation
        self.verifiedMetadata = verifiedMetadata
    }
}

public struct M11SaturationPoint: Sendable, Hashable, Codable {
    public let pressureAbs: AbsolutePressure
    public let pressureGauge: GaugePressure
    public let bubbleTemp: Temperature
    public let dewTemp: Temperature
    public let midpointTemp: Temperature
    public let glide: TemperatureDelta

    public init(
        pressureAbs: AbsolutePressure,
        pressureGauge: GaugePressure,
        bubbleTemp: Temperature,
        dewTemp: Temperature,
        midpointTemp: Temperature,
        glide: TemperatureDelta
    ) {
        self.pressureAbs = pressureAbs
        self.pressureGauge = pressureGauge
        self.bubbleTemp = bubbleTemp
        self.dewTemp = dewTemp
        self.midpointTemp = midpointTemp
        self.glide = glide
    }
}

public enum M11SuperheatBand: String, Sendable, Hashable, Codable {
    case wetCompressionRisk = "wet_compression_risk"
    case normal
    case excessiveSuperheat = "excessive_superheat"
}

public enum M11SubcoolingBand: String, Sendable, Hashable, Codable {
    case flashGasRisk = "flash_gas_risk"
    case normal
    case highSubcooling = "high_subcooling"
}

public struct M11FieldDiagnostics: Sendable, Hashable, Codable {
    public let suctionSaturation: SaturationPair
    public let measuredSuctionTemp: Temperature
    public let superheatVsDew: TemperatureDelta
    public let superheatZoneStatus: M11SuperheatBand

    public let liquidSaturation: SaturationPair
    public let measuredLiquidTemp: Temperature
    public let subcoolingVsBubble: TemperatureDelta
    public let subcoolingStatus: M11SubcoolingBand

    /// Informational value showing the erroneous subcooling if `dewPoint` were mistakenly used instead of `bubblePoint`.
    public let inferredWrongDewSubcooling: TemperatureDelta?

    public init(
        suctionSaturation: SaturationPair,
        measuredSuctionTemp: Temperature,
        superheatVsDew: TemperatureDelta,
        superheatZoneStatus: M11SuperheatBand,
        liquidSaturation: SaturationPair,
        measuredLiquidTemp: Temperature,
        subcoolingVsBubble: TemperatureDelta,
        subcoolingStatus: M11SubcoolingBand,
        inferredWrongDewSubcooling: TemperatureDelta? = nil
    ) {
        self.suctionSaturation = suctionSaturation
        self.measuredSuctionTemp = measuredSuctionTemp
        self.superheatVsDew = superheatVsDew
        self.superheatZoneStatus = superheatZoneStatus
        self.liquidSaturation = liquidSaturation
        self.measuredLiquidTemp = measuredLiquidTemp
        self.subcoolingVsBubble = subcoolingVsBubble
        self.subcoolingStatus = subcoolingStatus
        self.inferredWrongDewSubcooling = inferredWrongDewSubcooling
    }
}

public struct M11Output: Sendable, Hashable, Codable {
    public let refrigerant: Refrigerant
    public let safetyClass: ASHRAESafetyClass
    public let glideClassification: GlideClassification
    public let isCopperCompatible: Bool
    public let saturationPoint: M11SaturationPoint?
    public let fieldDiagnostics: M11FieldDiagnostics?
    public let tableRows: [M11SaturationPoint]
    public let metadataCitations: [SourceCitation]

    public init(
        refrigerant: Refrigerant,
        safetyClass: ASHRAESafetyClass,
        glideClassification: GlideClassification,
        isCopperCompatible: Bool,
        saturationPoint: M11SaturationPoint? = nil,
        fieldDiagnostics: M11FieldDiagnostics? = nil,
        tableRows: [M11SaturationPoint] = [],
        metadataCitations: [SourceCitation] = []
    ) {
        self.refrigerant = refrigerant
        self.safetyClass = safetyClass
        self.glideClassification = glideClassification
        self.isCopperCompatible = isCopperCompatible
        self.saturationPoint = saturationPoint
        self.fieldDiagnostics = fieldDiagnostics
        self.tableRows = tableRows
        self.metadataCitations = metadataCitations
    }
}

// MARK: - Calculator

/// `M11`: Refrigerant P/T Lookup, Superheat (vs Dew) & Subcooling (vs Bubble) Field Diagnostics.
public struct M11RefrigerantPTCalculator: Sendable {
    public init() {}

    public func calculate(
        input: M11Input,
        thermo: ThermoProvider
    ) -> CalculationResult<M11Output> {
        var trace = TraceBuilder(moduleId: .m11, mode: input.mode, thermoBackend: thermo.backendIdentifier)
        trace.addInput("refrigerant", label: "Refrigerant", value: input.refrigerant.rawValue)

        trace.addSource(
            SourceCitation(
                sourceId: "bitzer-a-500-501",
                documentCode: "BITZER A-500-501 / A-501 / AT-540",
                sectionOrPage: "Dew point for SH, bubble point for SC"
            )
        )

        emitRefrigerantSafetyWarnings(refrigerant: input.refrigerant, metadata: input.verifiedMetadata, trace: &trace)

        var metadataCitations: [SourceCitation] = []
        if let meta = input.verifiedMetadata {
            metadataCitations.append(meta.sourceCitation)
            trace.addSource(meta.sourceCitation)
        } else {
            trace.addWarning(
                code: "M11_MISSING_VERIFIED_METADATA",
                message: "Verified refrigerant metadata (GWP/LFL/ATEL/oils) not provided; metadata fields omitted.",
                parameter: "verifiedMetadata"
            )
        }

        let limits: RefrigerantLimits
        do {
            limits = try thermo.limits(for: input.refrigerant)
        } catch {
            trace.addBlocker(
                code: "M11_THERMO_LIMITS_FAILED",
                message: "Failed to query EOS limits for \(input.refrigerant.rawValue): \(error.localizedDescription)",
                parameter: "refrigerant"
            )
            return trace.build(output: nil)
        }

        switch input.operation {
        case .pressureFromTemperature(let temperature, let reference, let atmRef):
            return handlePressureFromTemperature(
                input: input,
                temperature: temperature,
                reference: reference,
                atmosphericReference: atmRef,
                limits: limits,
                metadataCitations: metadataCitations,
                thermo: thermo,
                trace: &trace
            )

        case .temperatureFromPressure(let pressure, let atmRef):
            return handleTemperatureFromPressure(
                input: input,
                pressure: pressure,
                atmosphericReference: atmRef,
                limits: limits,
                metadataCitations: metadataCitations,
                thermo: thermo,
                trace: &trace
            )

        case .fieldSuperheatAndSubcooling(
            let suctionPressure,
            let suctionGasTemp,
            let liquidPressure,
            let liquidTemp,
            let atmRef,
            let envelopeLimits
        ):
            return handleFieldDiagnostics(
                input: input,
                suctionPressure: suctionPressure,
                suctionGasTemp: suctionGasTemp,
                liquidPressure: liquidPressure,
                liquidTemp: liquidTemp,
                atmosphericReference: atmRef,
                envelopeLimits: envelopeLimits,
                metadataCitations: metadataCitations,
                thermo: thermo,
                trace: &trace
            )

        case .saturationTable(let startTemp, let endTemp, let step, let reference, let atmRef):
            return handleSaturationTable(
                input: input,
                startTemp: startTemp,
                endTemp: endTemp,
                step: step,
                reference: reference,
                atmosphericReference: atmRef,
                limits: limits,
                metadataCitations: metadataCitations,
                thermo: thermo,
                trace: &trace
            )
        }
    }

    // MARK: - Operation Handlers

    private func handlePressureFromTemperature(
        input: M11Input,
        temperature: Temperature,
        reference: TemperatureReference?,
        atmosphericReference: AtmosphericReference?,
        limits: RefrigerantLimits,
        metadataCitations: [SourceCitation],
        thermo: ThermoProvider,
        trace: inout TraceBuilder
    ) -> CalculationResult<M11Output> {
        trace.addInput("temperature", label: "Saturation Temperature", value: String(format: "%.2f °C", temperature.value(in: .celsius)))

        guard let resolvedRef = resolveTemperatureReference(reference, mode: input.mode, trace: &trace) else {
            return trace.build(output: nil)
        }
        guard let resolvedAtm = resolveAtmosphericReference(atmosphericReference, pressure: nil, mode: input.mode, trace: &trace) else {
            return trace.build(output: nil)
        }

        if temperature < limits.tripleTemp || temperature >= limits.criticalTemp {
            trace.addBlocker(
                code: "M11_EOS_OUT_OF_BOUNDS",
                message: "Temperature \(String(format: "%.2f °C", temperature.value(in: .celsius))) is outside subcritical saturation bounds [\(String(format: "%.2f", limits.tripleTemp.value(in: .celsius))), \(String(format: "%.2f", limits.criticalTemp.value(in: .celsius)))) °C.",
                parameter: "temperature"
            )
            return trace.build(output: nil)
        }

        do {
            let pair = try thermo.saturationPressures(refrigerant: input.refrigerant, at: temperature, reference: resolvedRef)
            let point = makeSaturationPoint(pair: pair, atmosphericReference: resolvedAtm)
            checkGlideWarning(pair: pair, trace: &trace)

            trace.addStep(
                id: "M11-PT-LOOKUP",
                description: "Saturation pressure from temperature (\(resolvedRef.rawValue))",
                equation: "P_sat = f(T_sat, \(resolvedRef.rawValue))",
                result: String(format: "%.4f bar(a) / %.4f bar(g), glide %.2f ΔK", point.pressureAbs.value(in: .bar), point.pressureGauge.value(in: .bar), point.glide.value(in: .kelvinDelta)),
                sourceRef: thermo.backendIdentifier
            )

            let output = M11Output(
                refrigerant: input.refrigerant,
                safetyClass: input.refrigerant.ashraeSafetyClass,
                glideClassification: input.refrigerant.glideClassification,
                isCopperCompatible: input.refrigerant.isCopperCompatible,
                saturationPoint: point,
                metadataCitations: metadataCitations
            )
            return trace.build(output: output)
        } catch {
            trace.addBlocker(
                code: "M11_EOS_OUT_OF_BOUNDS",
                message: "ThermoEngine failed for P(T): \(error.localizedDescription)",
                parameter: "temperature"
            )
            return trace.build(output: nil)
        }
    }

    private func handleTemperatureFromPressure(
        input: M11Input,
        pressure: Pressure,
        atmosphericReference: AtmosphericReference?,
        limits: RefrigerantLimits,
        metadataCitations: [SourceCitation],
        thermo: ThermoProvider,
        trace: inout TraceBuilder
    ) -> CalculationResult<M11Output> {
        guard let resolvedAtm = resolveAtmosphericReference(atmosphericReference, pressure: pressure, mode: input.mode, trace: &trace) else {
            return trace.build(output: nil)
        }

        let absP = pressure.asAbsolute
        trace.addInput("pressure", label: "Saturation Pressure", value: String(format: "%.4f bar(a)", absP.value(in: .bar)))

        if absP < limits.triplePressure || absP >= limits.criticalPressure {
            trace.addBlocker(
                code: "M11_EOS_OUT_OF_BOUNDS",
                message: "Pressure \(String(format: "%.4f bar(a)", absP.value(in: .bar))) is outside subcritical saturation bounds [\(String(format: "%.4f", limits.triplePressure.value(in: .bar))), \(String(format: "%.4f", limits.criticalPressure.value(in: .bar)))) bar(a).",
                parameter: "pressure"
            )
            return trace.build(output: nil)
        }

        do {
            let pair = try thermo.saturationTemperatures(refrigerant: input.refrigerant, at: absP)
            let point = makeSaturationPoint(pair: pair, atmosphericReference: resolvedAtm)
            checkGlideWarning(pair: pair, trace: &trace)

            trace.addStep(
                id: "M11-TP-LOOKUP",
                description: "Saturation temperatures from absolute pressure",
                equation: "T_bubble, T_dew = f(P_abs)",
                result: String(format: "T_bubble=%.2f °C, T_dew=%.2f °C, glide=%.2f ΔK", point.bubbleTemp.value(in: .celsius), point.dewTemp.value(in: .celsius), point.glide.value(in: .kelvinDelta)),
                sourceRef: thermo.backendIdentifier
            )

            let output = M11Output(
                refrigerant: input.refrigerant,
                safetyClass: input.refrigerant.ashraeSafetyClass,
                glideClassification: input.refrigerant.glideClassification,
                isCopperCompatible: input.refrigerant.isCopperCompatible,
                saturationPoint: point,
                metadataCitations: metadataCitations
            )
            return trace.build(output: output)
        } catch {
            trace.addBlocker(
                code: "M11_EOS_OUT_OF_BOUNDS",
                message: "ThermoEngine failed for T(P): \(error.localizedDescription)",
                parameter: "pressure"
            )
            return trace.build(output: nil)
        }
    }

    private func handleFieldDiagnostics(
        input: M11Input,
        suctionPressure: Pressure,
        suctionGasTemp: Temperature,
        liquidPressure: Pressure,
        liquidTemp: Temperature,
        atmosphericReference: AtmosphericReference?,
        envelopeLimits: M11EnvelopeSuperheatLimits?,
        metadataCitations: [SourceCitation],
        thermo: ThermoProvider,
        trace: inout TraceBuilder
    ) -> CalculationResult<M11Output> {
        let suctionAbs = suctionPressure.asAbsolute
        let liquidAbs = liquidPressure.asAbsolute
        trace.addInput("suctionPressure", label: "Suction Pressure", value: String(format: "%.4f bar(a)", suctionAbs.value(in: .bar)))
        trace.addInput("suctionGasTemp", label: "Suction Gas Temp", value: String(format: "%.2f °C", suctionGasTemp.value(in: .celsius)))
        trace.addInput("liquidPressure", label: "Liquid Pressure", value: String(format: "%.4f bar(a)", liquidAbs.value(in: .bar)))
        trace.addInput("liquidTemp", label: "Liquid Line Temp", value: String(format: "%.2f °C", liquidTemp.value(in: .celsius)))

        guard validateGaugePressureReference(suctionPressure, atmosphericReference: atmosphericReference, mode: input.mode, parameter: "suctionPressure", trace: &trace),
              validateGaugePressureReference(liquidPressure, atmosphericReference: atmosphericReference, mode: input.mode, parameter: "liquidPressure", trace: &trace) else {
            return trace.build(output: nil)
        }

        let suctionPair: SaturationPair
        let liquidPair: SaturationPair
        do {
            suctionPair = try thermo.saturationTemperatures(refrigerant: input.refrigerant, at: suctionAbs)
            liquidPair = try thermo.saturationTemperatures(refrigerant: input.refrigerant, at: liquidAbs)
        } catch {
            trace.addBlocker(
                code: "M11_EOS_OUT_OF_BOUNDS",
                message: "ThermoEngine saturation lookup failed during field diagnostics: \(error.localizedDescription)",
                parameter: "pressure"
            )
            return trace.build(output: nil)
        }

        checkGlideWarning(pair: suctionPair, trace: &trace)

        // BITZER A-500-501: SH strictly vs dewPoint, SC strictly vs bubblePoint
        let superheatVsDew = suctionGasTemp - suctionPair.dewTemp
        let subcoolingVsBubble = liquidPair.bubbleTemp - liquidTemp

        if superheatVsDew < .zero {
            trace.addBlocker(
                code: "M11_NEGATIVE_SUPERHEAT",
                message: String(format: "Negative superheat (%.2f ΔK vs dew point): two-phase suction / liquid floodback risk.", superheatVsDew.value(in: .kelvinDelta)),
                parameter: "suctionGasTemp"
            )
            return trace.build(output: nil)
        }

        if subcoolingVsBubble < .zero {
            trace.addBlocker(
                code: "M11_NEGATIVE_SUBCOOLING",
                message: String(format: "Negative subcooling (%.2f ΔK vs bubble point): vapor/flash gas in liquid line.", subcoolingVsBubble.value(in: .kelvinDelta)),
                parameter: "liquidTemp"
            )
            return trace.build(output: nil)
        }

        let shBand = evaluateSuperheatBand(
            superheatVsDew: superheatVsDew,
            suctionGasTemp: suctionGasTemp,
            mode: input.mode,
            envelopeLimits: envelopeLimits,
            trace: &trace
        )

        let scBand: M11SubcoolingBand
        let lowSCThreshold = (try? TemperatureDelta.kelvinDelta(2.0)) ?? .zero
        let highSCThreshold = (try? TemperatureDelta.kelvinDelta(15.0)) ?? .zero
        if input.mode == .fast {
            trace.addAssumption(
                parameter: "minSubcoolingDiagnosticThreshold",
                value: "2.0 ΔK",
                justification: "General field diagnostic threshold for flash-gas risk ahead of expansion device.",
                normativeBasis: "BITZER A-500-501 / Field Practice"
            )
        }
        if subcoolingVsBubble < lowSCThreshold {
            scBand = .flashGasRisk
            trace.addWarning(
                code: "M11_LOW_SUBCOOLING",
                message: String(format: "Low liquid subcooling (%.2f ΔK < 2.0 ΔK): flash-gas risk at expansion valve.", subcoolingVsBubble.value(in: .kelvinDelta)),
                parameter: "liquidTemp"
            )
        } else if subcoolingVsBubble > highSCThreshold {
            scBand = .highSubcooling
        } else {
            scBand = .normal
        }

        let wrongDewSC: TemperatureDelta? = liquidPair.glide > .zero
            ? (liquidPair.dewTemp - liquidTemp)
            : nil

        trace.addStep(
            id: "M11-FIELD-SH-SC",
            description: "Field superheat (vs dew) and subcooling (vs bubble)",
            equation: "SH = T_suction - T_dew(P_suction); SC = T_bubble(P_liquid) - T_liquid",
            result: String(format: "SH=%.2f ΔK, SC=%.2f ΔK", superheatVsDew.value(in: .kelvinDelta), subcoolingVsBubble.value(in: .kelvinDelta)),
            sourceRef: "BITZER A-500-501"
        )

        let diagnostics = M11FieldDiagnostics(
            suctionSaturation: suctionPair,
            measuredSuctionTemp: suctionGasTemp,
            superheatVsDew: superheatVsDew,
            superheatZoneStatus: shBand,
            liquidSaturation: liquidPair,
            measuredLiquidTemp: liquidTemp,
            subcoolingVsBubble: subcoolingVsBubble,
            subcoolingStatus: scBand,
            inferredWrongDewSubcooling: wrongDewSC
        )

        let output = M11Output(
            refrigerant: input.refrigerant,
            safetyClass: input.refrigerant.ashraeSafetyClass,
            glideClassification: input.refrigerant.glideClassification,
            isCopperCompatible: input.refrigerant.isCopperCompatible,
            fieldDiagnostics: diagnostics,
            metadataCitations: metadataCitations
        )
        return trace.build(output: output)
    }

    private func handleSaturationTable(
        input: M11Input,
        startTemp: Temperature,
        endTemp: Temperature,
        step: TemperatureDelta,
        reference: TemperatureReference?,
        atmosphericReference: AtmosphericReference?,
        limits: RefrigerantLimits,
        metadataCitations: [SourceCitation],
        thermo: ThermoProvider,
        trace: inout TraceBuilder
    ) -> CalculationResult<M11Output> {
        trace.addInput("startTemp", label: "Table Start Temp", value: String(format: "%.2f °C", startTemp.value(in: .celsius)))
        trace.addInput("endTemp", label: "Table End Temp", value: String(format: "%.2f °C", endTemp.value(in: .celsius)))
        trace.addInput("step", label: "Table Step", value: String(format: "%.2f ΔK", step.value(in: .kelvinDelta)))

        guard step > .zero else {
            trace.addBlocker(
                code: "M11_INVALID_TABLE_STEP",
                message: "Saturation table step must be > 0 ΔK.",
                parameter: "step"
            )
            return trace.build(output: nil)
        }
        guard endTemp >= startTemp else {
            trace.addBlocker(
                code: "M11_INVALID_TABLE_RANGE",
                message: "Saturation table endTemp must be >= startTemp.",
                parameter: "endTemp"
            )
            return trace.build(output: nil)
        }

        let spanK = (endTemp - startTemp).value(in: .kelvinDelta)
        let stepK = step.value(in: .kelvinDelta)
        let estimatedCount = Int(floor(spanK / stepK + 1e-9)) + 1
        guard estimatedCount <= 500 else {
            trace.addBlocker(
                code: "M11_TABLE_TOO_LARGE",
                message: "Saturation table exceeds maximum 500 rows (\(estimatedCount) requested).",
                parameter: "step"
            )
            return trace.build(output: nil)
        }

        if startTemp < limits.tripleTemp || endTemp >= limits.criticalTemp {
            trace.addBlocker(
                code: "M11_EOS_OUT_OF_BOUNDS",
                message: "Saturation table range exceeds subcritical EOS bounds.",
                parameter: "startTemp"
            )
            return trace.build(output: nil)
        }

        guard let resolvedRef = resolveTemperatureReference(reference, mode: input.mode, trace: &trace) else {
            return trace.build(output: nil)
        }
        guard let resolvedAtm = resolveAtmosphericReference(atmosphericReference, pressure: nil, mode: input.mode, trace: &trace) else {
            return trace.build(output: nil)
        }

        var rows: [M11SaturationPoint] = []
        rows.reserveCapacity(estimatedCount)

        let startK = startTemp.value(in: .kelvin)
        let endK = endTemp.value(in: .kelvin)
        do {
            for idx in 0..<estimatedCount {
                let tK = min(startK + Double(idx) * stepK, endK)
                let t = try Temperature.kelvin(tK)
                let pair = try thermo.saturationPressures(refrigerant: input.refrigerant, at: t, reference: resolvedRef)
                rows.append(makeSaturationPoint(pair: pair, atmosphericReference: resolvedAtm))
            }
        } catch {
            trace.addBlocker(
                code: "M11_EOS_OUT_OF_BOUNDS",
                message: "Saturation table generation failed: \(error.localizedDescription)",
                parameter: "startTemp"
            )
            return trace.build(output: nil)
        }

        trace.addStep(
            id: "M11-SAT-TABLE",
            description: "Generated P/T saturation table (\(rows.count) rows, ref=\(resolvedRef.rawValue))",
            equation: "P_sat(T_i) for T_i in [startTemp, endTemp] step ΔT",
            result: "\(rows.count) rows",
            sourceRef: thermo.backendIdentifier
        )

        let output = M11Output(
            refrigerant: input.refrigerant,
            safetyClass: input.refrigerant.ashraeSafetyClass,
            glideClassification: input.refrigerant.glideClassification,
            isCopperCompatible: input.refrigerant.isCopperCompatible,
            tableRows: rows,
            metadataCitations: metadataCitations
        )
        return trace.build(output: output)
    }

    // MARK: - Helpers

    private func resolveTemperatureReference(
        _ reference: TemperatureReference?,
        mode: CalculationMode,
        trace: inout TraceBuilder
    ) -> TemperatureReference? {
        if let reference {
            return reference
        }
        if mode == .fast {
            trace.addAssumption(
                parameter: "temperatureReference",
                value: TemperatureReference.dewPoint.rawValue,
                justification: "Default EN 12900 / BITZER rating convention binds saturation temperature to dew point.",
                normativeBasis: "EN 12900 / BITZER A-500-501"
            )
            return .dewPoint
        }
        trace.addBlocker(
            code: "M11_MISSING_TEMPERATURE_REFERENCE",
            message: "Explicit TemperatureReference (dewPoint / bubblePoint / midpoint) is required in .detailed mode.",
            parameter: "reference"
        )
        return nil
    }

    private func validateGaugePressureReference(
        _ pressure: Pressure,
        atmosphericReference: AtmosphericReference?,
        mode: CalculationMode,
        parameter: String,
        trace: inout TraceBuilder
    ) -> Bool {
        guard case .gauge(let g) = pressure else {
            return true
        }
        if let explicitRef = atmosphericReference {
            if g.reference != explicitRef {
                trace.addBlocker(
                    code: "M11_ATMOSPHERIC_REFERENCE_MISMATCH",
                    message: String(format: "Gauge pressure %@ carries atmospheric reference %.5f bar(a), which differs from explicit atmosphericReference %.5f bar(a).", parameter, g.reference.pressure.value(in: .bar), explicitRef.pressure.value(in: .bar)),
                    parameter: parameter
                )
                return false
            }
            return true
        }
        if mode == .detailed {
            trace.addBlocker(
                code: "M11_MISSING_ATMOSPHERIC_REFERENCE",
                message: "Explicit AtmosphericReference is required for gauge pressure diagnostics in .detailed mode.",
                parameter: "atmosphericReference"
            )
            return false
        }
        trace.addAssumption(
            parameter: "atmosphericReference",
            value: String(format: "%.5f bar(a)", g.reference.pressure.value(in: .bar)),
            justification: "Using gauge pressure's embedded atmospheric reference in .fast mode.",
            normativeBasis: "Standard barometric conversion"
        )
        return true
    }

    private func resolveAtmosphericReference(
        _ atmosphericReference: AtmosphericReference?,
        pressure: Pressure?,
        mode: CalculationMode,
        trace: inout TraceBuilder
    ) -> AtmosphericReference? {
        if let atmosphericReference {
            if case .gauge(let g) = pressure, g.reference != atmosphericReference {
                trace.addBlocker(
                    code: "M11_ATMOSPHERIC_REFERENCE_MISMATCH",
                    message: String(format: "Gauge pressure carries atmospheric reference %.5f bar(a), which differs from explicit atmosphericReference %.5f bar(a).", g.reference.pressure.value(in: .bar), atmosphericReference.pressure.value(in: .bar)),
                    parameter: "atmosphericReference"
                )
                return nil
            }
            return atmosphericReference
        }
        if case .gauge(let g) = pressure {
            if mode == .detailed {
                trace.addBlocker(
                    code: "M11_MISSING_ATMOSPHERIC_REFERENCE",
                    message: "Explicit AtmosphericReference is required when using bar(g) in .detailed mode.",
                    parameter: "atmosphericReference"
                )
                return nil
            }
            trace.addAssumption(
                parameter: "atmosphericReference",
                value: String(format: "%.5f bar(a)", g.reference.pressure.value(in: .bar)),
                justification: "Using gauge pressure's embedded atmospheric reference in .fast mode.",
                normativeBasis: "Standard barometric conversion"
            )
            return g.reference
        }
        if mode == .fast {
            trace.addAssumption(
                parameter: "atmosphericReference",
                value: "1.01325 bar(a)",
                justification: "Standard sea-level atmospheric pressure for bar(g) display conversion in .fast mode.",
                normativeBasis: "ISO 2533 / Standard Atmosphere"
            )
            return .standardSeaLevel
        }
        trace.addBlocker(
            code: "M11_MISSING_ATMOSPHERIC_REFERENCE",
            message: "Explicit AtmosphericReference is required in .detailed mode.",
            parameter: "atmosphericReference"
        )
        return nil
    }

    private func makeSaturationPoint(
        pair: SaturationPair,
        atmosphericReference: AtmosphericReference
    ) -> M11SaturationPoint {
        M11SaturationPoint(
            pressureAbs: pair.pressure,
            pressureGauge: pair.pressure.gauge(relativeTo: atmosphericReference),
            bubbleTemp: pair.bubbleTemp,
            dewTemp: pair.dewTemp,
            midpointTemp: pair.temperature(for: .midpoint),
            glide: pair.glide
        )
    }

    private func evaluateSuperheatBand(
        superheatVsDew: TemperatureDelta,
        suctionGasTemp: Temperature,
        mode: CalculationMode,
        envelopeLimits: M11EnvelopeSuperheatLimits?,
        trace: inout TraceBuilder
    ) -> M11SuperheatBand {
        if let limits = envelopeLimits {
            if superheatVsDew < limits.minSuctionSuperheat {
                trace.addWarning(
                    code: "M11_LOW_SUPERHEAT",
                    message: String(format: "Suction superheat (%.2f ΔK) is below compressor envelope minimum (%.2f ΔK).", superheatVsDew.value(in: .kelvinDelta), limits.minSuctionSuperheat.value(in: .kelvinDelta)),
                    parameter: "suctionGasTemp"
                )
                return .wetCompressionRisk
            }
            if suctionGasTemp > limits.maxSuctionGasTemp {
                trace.addWarning(
                    code: "M11_HIGH_SUPERHEAT",
                    message: String(format: "Suction gas temperature (%.2f °C) exceeds compressor limit (%.2f °C).", suctionGasTemp.value(in: .celsius), limits.maxSuctionGasTemp.value(in: .celsius)),
                    parameter: "suctionGasTemp"
                )
                return .excessiveSuperheat
            }
            return .normal
        }

        if mode == .fast {
            trace.addAssumption(
                parameter: "superheatDiagnosticThresholds",
                value: "5.0 .. 20.0 ΔK",
                justification: "General field diagnostic thresholds (not compressor-specific envelope limits).",
                normativeBasis: "BITZER A-500-501"
            )
        }
        let minSH = (try? TemperatureDelta.kelvinDelta(5.0)) ?? .zero
        let maxSH = (try? TemperatureDelta.kelvinDelta(20.0)) ?? .zero
        if superheatVsDew < minSH {
            trace.addWarning(
                code: "M11_LOW_SUPERHEAT",
                message: String(format: "Low suction superheat (%.2f ΔK < 5.0 ΔK): wet compression risk.", superheatVsDew.value(in: .kelvinDelta)),
                parameter: "suctionGasTemp"
            )
            return .wetCompressionRisk
        }
        if superheatVsDew > maxSH {
            trace.addWarning(
                code: "M11_HIGH_SUPERHEAT",
                message: String(format: "High suction superheat (%.2f ΔK > 20.0 ΔK): motor/discharge overheating risk.", superheatVsDew.value(in: .kelvinDelta)),
                parameter: "suctionGasTemp"
            )
            return .excessiveSuperheat
        }
        return .normal
    }

    private func checkGlideWarning(pair: SaturationPair, trace: inout TraceBuilder) {
        if pair.glide.value(in: .kelvinDelta) > 1.0 {
            trace.addWarning(
                code: "M11_ZEOTROPIC_GLIDE_WARNING",
                message: String(format: "Zeotropic glide is %.2f ΔK: use dew point for suction superheat and bubble point for liquid subcooling.", pair.glide.value(in: .kelvinDelta)),
                parameter: "refrigerant"
            )
        }
    }

    private func emitRefrigerantSafetyWarnings(
        refrigerant: Refrigerant,
        metadata: M11VerifiedRefrigerantMetadata?,
        trace: inout TraceBuilder
    ) {
        switch refrigerant.ashraeSafetyClass {
        case .a1:
            break
        case .a2l, .a3, .b2l:
            trace.addWarning(
                code: "M11_FLAMMABLE_OR_TOXIC_CLASS",
                message: "Refrigerant \(refrigerant.rawValue) has ASHRAE safety class \(refrigerant.ashraeSafetyClass.rawValue); verify EN 378 / charge limits in M08.",
                parameter: "refrigerant"
            )
        }
        if !refrigerant.isCopperCompatible {
            trace.addWarning(
                code: "M11_COPPER_INCOMPATIBLE",
                message: "Refrigerant \(refrigerant.rawValue) is incompatible with copper/brass alloys; use steel/stainless/aluminum.",
                parameter: "refrigerant"
            )
        }
    }
}
