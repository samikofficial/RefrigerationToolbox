import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine
import XCTest

// MARK: - Deterministic Test Double for Phase 4

private final class StubPhase4CoolPropBridge: CoolPropBridgeProtocol, @unchecked Sendable {
    let backendIdentifier: String = "stub-phase4-test-double"

    private func fluidParams(_ name: String) throws -> (a: Double, b: Double, glideK: Double, limits: RefrigerantLimits) {
        switch name {
        case "R448A":
            return (
                10.10, 2290.0, 4.5,
                RefrigerantLimits(
                    tripleTemp: try .celsius(-100.0),
                    triplePressure: try .bar(0.005),
                    criticalTemp: try .celsius(82.0),
                    criticalPressure: try .bar(46.0),
                    maxTemp: try .celsius(175.0),
                    maxPressure: try .bar(500.0)
                )
            )
        case "R717":
            return (
                10.65, 2500.0, 0.0,
                RefrigerantLimits(
                    tripleTemp: try .celsius(-77.65),
                    triplePressure: try .bar(0.0609),
                    criticalTemp: try .celsius(132.25),
                    criticalPressure: try .bar(113.33),
                    maxTemp: try .celsius(200.0),
                    maxPressure: try .bar(500.0)
                )
            )
        default: // R134a etc.
            return (
                9.75, 2450.0, 0.0,
                RefrigerantLimits(
                    tripleTemp: try .celsius(-103.0),
                    triplePressure: try .bar(0.004),
                    criticalTemp: try .celsius(101.0),
                    criticalPressure: try .bar(40.5),
                    maxTemp: try .celsius(180.0),
                    maxPressure: try .bar(700.0)
                )
            )
        }
    }

    func limits(for coolPropFluidName: String) throws -> RefrigerantLimits {
        try fluidParams(coolPropFluidName).limits
    }

    func saturationTemperatures(
        coolPropFluidName: String,
        at pressure: AbsolutePressure
    ) throws -> (bubble: Temperature, dew: Temperature) {
        let p = try fluidParams(coolPropFluidName)
        let pBar = pressure.value(in: .bar)
        let tBubbleK = p.b / (p.a - log(pBar))
        let tDewK = tBubbleK + p.glideK
        return (try .kelvin(tBubbleK), try .kelvin(tDewK))
    }

    func saturationPressure(
        coolPropFluidName: String,
        at temperature: Temperature,
        quality: VaporQuality
    ) throws -> AbsolutePressure {
        let p = try fluidParams(coolPropFluidName)
        let tBubbleK = temperature.value(in: .kelvin) - quality.fraction * p.glideK
        let pBar = exp(p.a - (p.b / tBubbleK))
        return try .bar(pBar)
    }

    func stateFromPT(coolPropFluidName: String, pressure: AbsolutePressure, temperature: Temperature) throws -> BridgeStatePayload {
        throw NSError(domain: "StubPhase4", code: 1)
    }

    func stateFromPH(coolPropFluidName: String, pressure: AbsolutePressure, enthalpy: Enthalpy) throws -> BridgeStatePayload {
        throw NSError(domain: "StubPhase4", code: 1)
    }

    func stateFromPS(coolPropFluidName: String, pressure: AbsolutePressure, entropy: Entropy) throws -> BridgeStatePayload {
        throw NSError(domain: "StubPhase4", code: 1)
    }

    func stateFromTQ(coolPropFluidName: String, temperature: Temperature, quality: VaporQuality) throws -> BridgeStatePayload {
        throw NSError(domain: "StubPhase4", code: 1)
    }

    func stateFromPQ(coolPropFluidName: String, pressure: AbsolutePressure, quality: VaporQuality) throws -> BridgeStatePayload {
        throw NSError(domain: "StubPhase4", code: 1)
    }
}

final class CalculationCorePhase4Tests: XCTestCase {

    // MARK: - M11 Tests

    func testM11ZeotropicFieldDiagnosticsUsesDewForSHAndBubbleForSC() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase4CoolPropBridge())
        let calc = M11RefrigerantPTCalculator()

        let suctionSat = try thermo.saturationPressures(
            refrigerant: .R448A,
            at: try .celsius(-10.0),
            reference: .dewPoint
        )
        let liquidSat = try thermo.saturationPressures(
            refrigerant: .R448A,
            at: try .celsius(40.0),
            reference: .bubblePoint
        )

        // Suction: T_dew = -10 C -> measure -2 C => SH_dew = 8 K
        // Liquid: T_bubble = 40 C (T_dew = 44.5 C) -> measure 36 C => SC_bubble = 4 K, wrong SC_dew = 8.5 K
        let input = M11Input(
            mode: .fast,
            refrigerant: .R448A,
            operation: .fieldSuperheatAndSubcooling(
                suctionPressure: .absolute(suctionSat.pressure),
                suctionGasTemp: try .celsius(-2.0),
                liquidPressure: .absolute(liquidSat.pressure),
                liquidTemp: try .celsius(36.0)
            )
        )

        let result = calc.calculate(input: input, thermo: thermo)
        XCTAssertTrue(result.isValid)
        let diag = try XCTUnwrap(result.output?.fieldDiagnostics)
        XCTAssertEqual(diag.superheatVsDew.value(in: .kelvinDelta), 8.0, accuracy: 0.05)
        XCTAssertEqual(diag.subcoolingVsBubble.value(in: .kelvinDelta), 4.0, accuracy: 0.05)
        let wrongSC = try XCTUnwrap(diag.inferredWrongDewSubcooling)
        XCTAssertEqual(wrongSC.value(in: .kelvinDelta) - diag.subcoolingVsBubble.value(in: .kelvinDelta), 4.5, accuracy: 0.05)
    }

    func testM11BoundaryBlockersNegativeSHAndDetailedGaugeWithoutAtmRef() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase4CoolPropBridge())
        let calc = M11RefrigerantPTCalculator()

        let suctionSat = try thermo.saturationPressures(refrigerant: .R134a, at: try .celsius(-10.0), reference: .dewPoint)
        let liquidSat = try thermo.saturationPressures(refrigerant: .R134a, at: try .celsius(40.0), reference: .bubblePoint)

        // Negative superheat => Blocker
        let negSH = M11Input(
            mode: .fast,
            refrigerant: .R134a,
            operation: .fieldSuperheatAndSubcooling(
                suctionPressure: .absolute(suctionSat.pressure),
                suctionGasTemp: try .celsius(-12.0),
                liquidPressure: .absolute(liquidSat.pressure),
                liquidTemp: try .celsius(35.0)
            )
        )
        let resNeg = calc.calculate(input: negSH, thermo: thermo)
        XCTAssertEqual(resNeg.status, .blocked)
        XCTAssertTrue(resNeg.blockers.contains { $0.code == "M11_NEGATIVE_SUPERHEAT" })

        // Gauge pressure in .detailed without explicit AtmosphericReference => Blocker
        let gaugeDetailed = M11Input(
            mode: .detailed,
            refrigerant: .R134a,
            operation: .temperatureFromPressure(
                pressure: .gauge(suctionSat.pressure.gauge(relativeTo: .standardSeaLevel)),
                atmosphericReference: nil
            )
        )
        let resAtm = calc.calculate(input: gaugeDetailed, thermo: thermo)
        XCTAssertEqual(resAtm.status, .blocked)
        XCTAssertTrue(resAtm.blockers.contains { $0.code == "M11_MISSING_ATMOSPHERIC_REFERENCE" })
    }

    // MARK: - M12 Tests

    func testM12GoldenThreeStageFreezingAndPlankTime() throws {
        let calc = M12ProductCoolingFreezingCalculator()
        let beef = M12VerifiedProductProperties(
            productId: "beef-lean",
            name: "Lean Beef",
            cpAboveFreezing: try SpecificHeatCapacity(value: 3.5, unit: .kilojoulePerKgK),
            cpBelowFreezing: try SpecificHeatCapacity(value: 1.9, unit: .kilojoulePerKgK),
            latentHeatOfFreezing: try Enthalpy(value: 250.0, unit: .kilojoulePerKg),
            freezingTemp: try .celsius(-1.0),
            density: try Density.kgPerM3(1050.0),
            thermalConductivityFrozen: try ThermalConductivity(value: 1.4, unit: .wPerMK),
            sourceCitation: SourceCitation(sourceId: "vnikhi-food", documentCode: "VNIKhI Tables")
        )

        // 1000 kg from +20 C to -18 C:
        // Q_above = 1000 * 3.5 * 21 = 73,500 kJ
        // Q_latent = 1000 * 250 = 250,000 kJ
        // Q_below = 1000 * 1.9 * 17 = 32,300 kJ
        // Total = 355,800 kJ; over 10 h => 35,580 kJ/h = 9.8833 kW
        let input = M12Input(
            mode: .detailed,
            product: .verified(beef),
            batchMass: try Mass.kg(1000.0),
            initialProductTemp: try .celsius(20.0),
            targetProductTemp: try .celsius(-18.0),
            processDuration: try TimeDuration.hours(10.0),
            packaging: .unpackaged,
            chamberAirTemp: try .celsius(-25.0),
            airHeatTransferCoeff: try HeatTransferCoeff(value: 25.0, unit: .wPerM2K),
            geometry: .slab(thickness: try Length(value: 0.10, unit: .meter)),
            peakLoadFactor: try DimensionlessRatio(rawRatio: 1.2)
        )

        let result = calc.calculate(input: input)
        XCTAssertTrue(result.isValid)
        let out = try XCTUnwrap(result.output)
        XCTAssertEqual(out.sensibleHeatAboveFreezing.value(in: .kilojoule), 73_500.0, accuracy: 1e-3)
        XCTAssertEqual(out.latentHeatOfFreezing.value(in: .kilojoule), 250_000.0, accuracy: 1e-3)
        XCTAssertEqual(out.sensibleHeatBelowFreezing.value(in: .kilojoule), 32_300.0, accuracy: 1e-3)
        XCTAssertEqual(out.totalProductHeatEnergy.value(in: .kilojoule), 355_800.0, accuracy: 1e-3)
        XCTAssertEqual(out.averageCoolingThermalPower.value(in: .kilowatt), 9.883333, accuracy: 1e-4)
        XCTAssertEqual(out.peakCoolingThermalPower.value(in: .kilowatt), 9.883333 * 1.2, accuracy: 1e-4)
        XCTAssertNotNil(out.estimatedFreezingDuration)
        XCTAssertNotNil(out.biotNumber)
        XCTAssertNotNil(out.frozenThermalDiffusivity)
    }

    func testM12SecondLawViolationIsBlocker() throws {
        let calc = M12ProductCoolingFreezingCalculator()
        let apple = M12VerifiedProductProperties(
            productId: "apple",
            name: "Apple",
            cpAboveFreezing: try SpecificHeatCapacity(value: 3.6, unit: .kilojoulePerKgK),
            latentHeatOfFreezing: try Enthalpy(value: 280.0, unit: .kilojoulePerKg),
            freezingTemp: try .celsius(-1.5),
            sourceCitation: SourceCitation(sourceId: "vnikhi-food", documentCode: "VNIKhI Tables")
        )

        // target (-2 C) < chamber air (+1 C) => 2nd Law violation blocker
        let input = M12Input(
            mode: .fast,
            product: .verified(apple),
            batchMass: try Mass.kg(500.0),
            initialProductTemp: try .celsius(15.0),
            targetProductTemp: try .celsius(-2.0),
            processDuration: try TimeDuration.hours(8.0),
            chamberAirTemp: try .celsius(1.0)
        )
        let result = calc.calculate(input: input)
        XCTAssertEqual(result.status, .blocked)
        XCTAssertTrue(result.blockers.contains { $0.code == "M12_SECOND_LAW_VIOLATION" })
    }

    // MARK: - M13 Tests

    func testM13VoltageScalingLRAvsFLAandPartWindingContactorRule() throws {
        let calc = M13ElectricalAndAutomationCalculator()

        // 400 V motor operated at 380 V (-5%):
        // LRA scales by 380/400 = 0.95 (100 A -> 95 A)
        // FLA scales inversely with U: 15000 / (sqrt(3)*380*0.85) = 26.81 A (higher than at 400 V!)
        // MRA = 28.0 A is NOT derated downward by 0.95
        // PW 50/50 contactor >= 0.60 * 28.0 = 16.8 A (2 contactors)
        let cableTable = [
            M13VerifiedConductorRow(
                crossSection: try Area(value: 6.0, unit: .squareMillimeter),
                material: .copper,
                maxAmpacity: try ElectricCurrent.amperes(41.0),
                resistivity: try ElectricalResistivity.ohmSquareMillimeterPerMeter(0.0175),
                sourceCitation: SourceCitation(sourceId: "pue7-1.3", documentCode: "PUE-7 Table 1.3.4")
            )
        ]

        let input = M13Input(
            mode: .fast,
            supply: M13SupplySpec(
                phaseCount: .threePhase,
                motorNominalVoltage: try Voltage.volts(400.0),
                gridVoltage: try Voltage.volts(380.0),
                supplyFrequency: try Frequency.hz(50.0),
                powerFactor: try PowerFactor(rawValue: 0.85)
            ),
            loads: [
                M13ElectricalLoadItem(
                    id: "comp-1",
                    category: .compressor,
                    electricalPower: try ElectricalPower(value: 15.0, unit: .kilowatt),
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(28.0),
                    lockedRotorCurrentLRA: try ElectricCurrent.amperes(100.0),
                    startingMethod: .partWinding50_50()
                )
            ],
            cableSizing: M13CableSizingSpec(
                lineLength: try Length.meter(25.0),
                material: .copper,
                verifiedConductorTable: cableTable
            )
        )

        let result = calc.calculate(input: input)
        XCTAssertTrue(result.isValid)
        let eval = try XCTUnwrap(result.output?.loadEvaluations.first)
        XCTAssertEqual(eval.runningCurrent.value(in: .ampere), 28.0, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(eval.voltageScaledLRA).value(in: .ampere), 95.0, accuracy: 1e-6)
        XCTAssertEqual(eval.requiredContactorAC3Current.value(in: .ampere), 16.8, accuracy: 1e-6)
        XCTAssertEqual(eval.requiredContactorCount, 2)
        XCTAssertNotNil(result.output?.cableResult)
    }

    func testM13VFDInterlockAndMissingConductorTableBlockers() throws {
        let calc = M13ElectricalAndAutomationCalculator()

        // Ecoline + External FI + mechanical CR => Blocker (KT-420/ST-420)
        let interlockInput = M13Input(
            mode: .fast,
            supply: M13SupplySpec(
                phaseCount: .threePhase,
                motorNominalVoltage: try Voltage.volts(400.0),
                gridVoltage: try Voltage.volts(400.0),
                supplyFrequency: try Frequency.hz(50.0),
                powerFactor: try PowerFactor(rawValue: 0.85)
            ),
            loads: [
                M13ElectricalLoadItem(
                    id: "ecoline-vfd",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(20.0),
                    startingMethod: .externalVFD(minHz: try Frequency.hz(25.0), maxHz: try Frequency.hz(60.0)),
                    seriesFamily: .ecoline,
                    hasMechanicalCR: true
                )
            ]
        )
        let resInterlock = calc.calculate(input: interlockInput)
        XCTAssertEqual(resInterlock.status, .blocked)
        XCTAssertTrue(resInterlock.blockers.contains { $0.code == "M13_VFD_CR_INTERLOCK" })

        // Empty cable table => Blocker
        let noCableTableInput = M13Input(
            mode: .fast,
            supply: M13SupplySpec(
                phaseCount: .threePhase,
                motorNominalVoltage: try Voltage.volts(400.0),
                gridVoltage: try Voltage.volts(400.0),
                supplyFrequency: try Frequency.hz(50.0)
            ),
            loads: [
                M13ElectricalLoadItem(
                    id: "comp-1",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(20.0)
                )
            ],
            cableSizing: M13CableSizingSpec(
                lineLength: try Length.meter(20.0),
                material: .copper,
                verifiedConductorTable: []
            )
        )
        let resCable = calc.calculate(input: noCableTableInput)
        XCTAssertEqual(resCable.status, .blocked)
        XCTAssertTrue(resCable.blockers.contains { $0.code == "M13_MISSING_CONDUCTOR_TABLE" })
    }

    // MARK: - M14 Tests

    func testM14GoldenMarineComplianceAndInclinationInequality() throws {
        let calc = M14MarineRefrigerationCalculator()
        let rmrs = M14VerifiedMarineLimits(
            profile: .rmrsPartXII,
            maxStaticList: try Angle.degrees(15.0),
            maxDynamicRoll: try Angle.degrees(22.5),
            maxStaticTrim: try Angle.degrees(5.0),
            maxDynamicPitch: try Angle.degrees(7.5),
            maxDesignSeawaterTemp: try Temperature.celsius(32.0),
            requiredStandbyCompressors: 1,
            requiredStandbyPumps: 1,
            defaultSeawaterFouling: try ThermalResistance(value: 0.00009, unit: .squareMeterKelvinPerWatt),
            sourceCitation: SourceCitation(sourceId: "rmrs-part-xii", documentCode: "RMRS Rules Part XII")
        )

        // Equipment rated 22.5 deg dynamic roll >= class 22.5 deg & vessel 20 deg => PASS!
        let input = M14Input(
            mode: .detailed,
            classificationProfile: .rmrsPartXII,
            verifiedMarineLimits: rmrs,
            vesselConditions: M14VesselDesignConditions(
                designSeawaterTemp: try Temperature.celsius(30.0),
                designCondensingTemp: try Temperature.celsius(42.0),
                vesselStaticList: try Angle.degrees(12.0),
                vesselDynamicRoll: try Angle.degrees(20.0),
                vesselStaticTrim: try Angle.degrees(4.0),
                vesselDynamicPitch: try Angle.degrees(6.0)
            ),
            equipment: M14EquipmentMarineCapability(
                isMarineCertifiedCompressor: true,
                hasMarineOilManagement: true,
                ratedMaxStaticList: try Angle.degrees(15.0),
                ratedMaxDynamicRoll: try Angle.degrees(22.5),
                ratedMaxStaticTrim: try Angle.degrees(5.0),
                ratedMaxDynamicPitch: try Angle.degrees(10.0),
                condenserTubeMaterial: .cuNi90_10,
                condenserFoulingFactor: try ThermalResistance(value: 0.00009, unit: .squareMeterKelvinPerWatt),
                installedCompressorCount: 2,
                requiredOperatingCompressors: 1,
                installedSeawaterPumpsCount: 2,
                requiredOperatingSeawaterPumps: 1,
                refrigerant: .R134a,
                machineryRoomVentilationVerified: true,
                unitCoolingCapacity: try ThermalPower(value: 25.0, unit: .kilowatt)
            ),
            cargoHoldLoadLink: try ThermalPower(value: 20.0, unit: .kilowatt)
        )

        let result = calc.calculate(input: input)
        XCTAssertTrue(result.isValid)
        XCTAssertEqual(result.output?.classificationComplianceStatus, .compliant)
        XCTAssertEqual(result.output?.redundancyCompliance.availableStandbyCompressors, 1)
    }

    func testM14BoundaryCopperTubesAndRollExceededBlockers() throws {
        let calc = M14MarineRefrigerationCalculator()
        let rmrs = M14VerifiedMarineLimits(
            profile: .rmrsPartXII,
            maxStaticList: try Angle.degrees(15.0),
            maxDynamicRoll: try Angle.degrees(22.5),
            maxStaticTrim: try Angle.degrees(5.0),
            maxDynamicPitch: try Angle.degrees(7.5),
            maxDesignSeawaterTemp: try Temperature.celsius(32.0),
            requiredStandbyCompressors: 1,
            requiredStandbyPumps: 1,
            sourceCitation: SourceCitation(sourceId: "rmrs-part-xii", documentCode: "RMRS Rules Part XII")
        )

        let copperInput = M14Input(
            mode: .fast,
            classificationProfile: .rmrsPartXII,
            verifiedMarineLimits: rmrs,
            vesselConditions: M14VesselDesignConditions(
                designSeawaterTemp: try Temperature.celsius(28.0),
                vesselStaticList: try Angle.degrees(15.0),
                vesselDynamicRoll: try Angle.degrees(22.5),
                vesselStaticTrim: try Angle.degrees(5.0),
                vesselDynamicPitch: try Angle.degrees(7.5)
            ),
            equipment: M14EquipmentMarineCapability(
                isMarineCertifiedCompressor: true,
                hasMarineOilManagement: true,
                condenserTubeMaterial: .copper,
                installedCompressorCount: 2,
                requiredOperatingCompressors: 1,
                installedSeawaterPumpsCount: 2,
                refrigerant: .R134a,
                machineryRoomVentilationVerified: true
            )
        )
        let resCopper = calc.calculate(input: copperInput)
        XCTAssertEqual(resCopper.status, .blocked)
        XCTAssertTrue(resCopper.blockers.contains { $0.code == "M14_CORROSIVE_TUBE_MATERIAL" })
    }

    // MARK: - M15 Tests

    func testM15GoldenWaterChillerAndSeasonalSEER() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase4CoolPropBridge())
        let calc = M15ChillerAndIndustrialCalculator()

        let waterProps = M15VerifiedSecondaryFluidPoint(
            fluidKind: .water,
            concentration: try Percentage(percent: 0.0),
            density: try Density.kgPerM3(999.0),
            specificHeatCapacity: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK),
            dynamicViscosity: try DynamicViscosity(value: 0.0013, unit: .pascalSecond),
            thermalConductivity: try ThermalConductivity(value: 0.58, unit: .wPerMK),
            freezeTemp: try Temperature.celsius(0.0),
            minValidTemp: try Temperature.celsius(1.0),
            maxValidTemp: try Temperature.celsius(30.0),
            sourceCitation: SourceCitation(sourceId: "nist-water", documentCode: "NIST Water Properties")
        )

        let seerSpec = M15SeasonalRatingSpec(
            standardName: "EN 14825",
            points: [
                M15PartLoadPoint(
                    loadFraction: try Percentage(percent: 100.0),
                    weight: try DimensionlessRatio(rawRatio: 0.03),
                    coolingCapacity: try ThermalPower(value: 50.0, unit: .kilowatt),
                    totalElectricalPower: try ElectricalPower(value: 16.0, unit: .kilowatt)
                ),
                M15PartLoadPoint(
                    loadFraction: try Percentage(percent: 75.0),
                    weight: try DimensionlessRatio(rawRatio: 0.33),
                    coolingCapacity: try ThermalPower(value: 37.5, unit: .kilowatt),
                    totalElectricalPower: try ElectricalPower(value: 10.0, unit: .kilowatt)
                ),
                M15PartLoadPoint(
                    loadFraction: try Percentage(percent: 50.0),
                    weight: try DimensionlessRatio(rawRatio: 0.41),
                    coolingCapacity: try ThermalPower(value: 25.0, unit: .kilowatt),
                    totalElectricalPower: try ElectricalPower(value: 5.5, unit: .kilowatt)
                ),
                M15PartLoadPoint(
                    loadFraction: try Percentage(percent: 25.0),
                    weight: try DimensionlessRatio(rawRatio: 0.23),
                    coolingCapacity: try ThermalPower(value: 12.5, unit: .kilowatt),
                    totalElectricalPower: try ElectricalPower(value: 2.5, unit: .kilowatt)
                )
            ],
            sourceCitation: SourceCitation(sourceId: "en-14825", documentCode: "EN 14825 Weights")
        )

        let input = M15Input(
            mode: .fast,
            refrigerant: .R134a,
            evaporatingTemp: try Temperature.celsius(6.0),
            condensingTemp: try Temperature.celsius(40.0),
            secondaryFluid: M15SecondaryFluidInput(
                inletTemp: try Temperature.celsius(12.0),
                outletTemp: try Temperature.celsius(7.0),
                verifiedProperties: waterProps
            ),
            coolingDuty: try ThermalPower(value: 50.0, unit: .kilowatt),
            hydraulicLoop: M15HydraulicLoopInput(
                evaporatorPressureDrop: try PressureDelta(value: 35.0, unit: .kilopascal),
                externalLoopPressureDrop: try PressureDelta(value: 85.0, unit: .kilopascal),
                pumpEfficiency: try Percentage(percent: 70.0),
                motorEfficiency: try Percentage(percent: 90.0),
                includePumpHeatInChillerLoad: true
            ),
            seasonalEfficiencySpec: seerSpec
        )

        let result = calc.calculate(input: input, thermo: thermo)
        XCTAssertTrue(result.isValid)
        let out = try XCTUnwrap(result.output)
        XCTAssertEqual(out.freezeSafetyMargin.value(in: .kelvinDelta), 6.0, accuracy: 0.05)
        XCTAssertEqual(out.secondaryFluidMassFlow.value(in: .kgPerSecond), 2.39, accuracy: 0.03)
        XCTAssertNotNil(out.pumpElectricalPower)
        let seer = try XCTUnwrap(out.seasonalEfficiency)
        // 0.03*(50/16) + 0.33*(37.5/10) + 0.41*(25/5.5) + 0.23*(12.5/2.5) = 0.09375 + 1.2375 + 1.863636 + 1.15 = 4.344886
        XCTAssertEqual(seer.weightedSeasonalCOP.rawValue, 4.344886, accuracy: 1e-4)
    }

    func testM15ZeotropeBubbleFreezeRiskAndR717CopperBlockers() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase4CoolPropBridge())
        let calc = M15ChillerAndIndustrialCalculator()

        let waterProps = M15VerifiedSecondaryFluidPoint(
            fluidKind: .water,
            concentration: try Percentage(percent: 0.0),
            density: try Density.kgPerM3(999.0),
            specificHeatCapacity: try SpecificHeatCapacity(value: 4.186, unit: .kilojoulePerKgK),
            dynamicViscosity: try DynamicViscosity(value: 0.0013, unit: .pascalSecond),
            thermalConductivity: try ThermalConductivity(value: 0.58, unit: .wPerMK),
            freezeTemp: try Temperature.celsius(0.0),
            minValidTemp: try Temperature.celsius(1.0),
            maxValidTemp: try Temperature.celsius(30.0),
            sourceCitation: SourceCitation(sourceId: "nist-water", documentCode: "NIST Water Properties")
        )

        // R448A (glide 4.5 K): T_dew = +4.0 C => T_bubble = -0.5 C <= 0 C freezeTemp => CRITICAL BLOCKER!
        let zeotropeFreeze = M15Input(
            mode: .fast,
            refrigerant: .R448A,
            evaporatingTemp: try Temperature.celsius(4.0),
            condensingTemp: try Temperature.celsius(40.0),
            tempReference: .dewPoint,
            secondaryFluid: M15SecondaryFluidInput(
                inletTemp: try Temperature.celsius(12.0),
                outletTemp: try Temperature.celsius(7.0),
                verifiedProperties: waterProps
            ),
            coolingDuty: try ThermalPower(value: 50.0, unit: .kilowatt),
            hydraulicLoop: M15HydraulicLoopInput(
                evaporatorPressureDrop: try PressureDelta(value: 35.0, unit: .kilopascal)
            )
        )
        let resFreeze = calc.calculate(input: zeotropeFreeze, thermo: thermo)
        XCTAssertEqual(resFreeze.status, .blocked)
        XCTAssertTrue(resFreeze.blockers.contains { $0.code == "M15_FREEZE_RISK_CRITICAL" })

        // R717 + copperBrazed => BLOCKER
        let r717Copper = M15Input(
            mode: .fast,
            refrigerant: .R717,
            evaporatingTemp: try Temperature.celsius(6.0),
            condensingTemp: try Temperature.celsius(40.0),
            evaporatorMaterial: .copperBrazed,
            secondaryFluid: M15SecondaryFluidInput(
                inletTemp: try Temperature.celsius(12.0),
                outletTemp: try Temperature.celsius(7.0),
                verifiedProperties: waterProps
            ),
            coolingDuty: try ThermalPower(value: 50.0, unit: .kilowatt),
            hydraulicLoop: M15HydraulicLoopInput(
                evaporatorPressureDrop: try PressureDelta(value: 35.0, unit: .kilopascal)
            )
        )
        let resR717 = calc.calculate(input: r717Copper, thermo: thermo)
        XCTAssertEqual(resR717.status, .blocked)
        XCTAssertTrue(resR717.blockers.contains { $0.code == "M15_R717_COPPER_EVAPORATOR" })
    }

    func testPhase4AuditBoundaryGuards() throws {
        let thermo = CoolPropThermoEngine(bridge: StubPhase4CoolPropBridge())

        // 1. M11: AtmosphericReference mismatch on gauge pressure => M11_ATMOSPHERIC_REFERENCE_MISMATCH
        let m11Calc = M11RefrigerantPTCalculator()
        let gaugeStd = try GaugePressure.bar(2.0, reference: .standardSeaLevel)
        let mountainRef = try AtmosphericReference.barAbs(0.90)
        let resM11Mismatch = m11Calc.calculate(
            input: M11Input(
                mode: .detailed,
                refrigerant: .R134a,
                operation: .temperatureFromPressure(pressure: .gauge(gaugeStd), atmosphericReference: mountainRef)
            ),
            thermo: thermo
        )
        XCTAssertEqual(resM11Mismatch.status, .blocked)
        XCTAssertTrue(resM11Mismatch.blockers.contains { $0.code == "M11_ATMOSPHERIC_REFERENCE_MISMATCH" })

        // 2. M12: Zero geometry thickness in Plank freezing => M12_INVALID_GEOMETRY
        let m12Calc = M12ProductCoolingFreezingCalculator()
        let beef = M12VerifiedProductProperties(
            productId: "beef",
            name: "Beef",
            cpAboveFreezing: try SpecificHeatCapacity(value: 3.5, unit: .kilojoulePerKgK),
            cpBelowFreezing: try SpecificHeatCapacity(value: 1.9, unit: .kilojoulePerKgK),
            latentHeatOfFreezing: try Enthalpy(value: 250.0, unit: .kilojoulePerKg),
            freezingTemp: try .celsius(-1.0),
            density: try Density.kgPerM3(1050.0),
            thermalConductivityFrozen: try ThermalConductivity(value: 1.4, unit: .wPerMK),
            sourceCitation: SourceCitation(sourceId: "vnikhi", documentCode: "VNIKhI")
        )
        let resM12ZeroGeom = m12Calc.calculate(
            input: M12Input(
                mode: .detailed,
                product: .verified(beef),
                batchMass: try Mass.kg(100.0),
                initialProductTemp: try .celsius(10.0),
                targetProductTemp: try .celsius(-18.0),
                processDuration: try TimeDuration.hours(8.0),
                packaging: .unpackaged,
                chamberAirTemp: try .celsius(-25.0),
                airHeatTransferCoeff: try HeatTransferCoeff(value: 25.0, unit: .wPerM2K),
                geometry: .slab(thickness: try Length.meter(0.0)),
                peakLoadFactor: try DimensionlessRatio(rawRatio: 1.0)
            )
        )
        XCTAssertEqual(resM12ZeroGeom.status, .blocked)
        XCTAssertTrue(resM12ZeroGeom.blockers.contains { $0.code == "M12_INVALID_GEOMETRY" })

        // 3. M13: LP cutout never conflated with compressorMaxLP; operating P0 > compressorMaxLP => M13_LP_EXCEEDS_PS
        let m13Calc = M13ElectricalAndAutomationCalculator()
        let resM13LP = m13Calc.calculate(
            input: M13Input(
                mode: .fast,
                supply: M13SupplySpec(
                    phaseCount: .threePhase,
                    motorNominalVoltage: try Voltage.volts(400.0),
                    gridVoltage: try Voltage.volts(400.0),
                    supplyFrequency: try Frequency.hz(50.0)
                ),
                loads: [
                    M13ElectricalLoadItem(
                        id: "c1",
                        category: .compressor,
                        maxOperatingCurrentMRA: try ElectricCurrent.amperes(20.0)
                    )
                ],
                automationPressure: M13AutomationPressureSpec(
                    refrigerant: .R134a,
                    evaporatingTemp: try .celsius(5.0),
                    condensingTemp: try .celsius(40.0),
                    compressorMaxLP: try GaugePressure.bar(1.0, reference: .standardSeaLevel),
                    compressorMaxHP: try GaugePressure.bar(28.0, reference: .standardSeaLevel)
                )
            ),
            thermo: thermo
        )
        XCTAssertEqual(resM13LP.status, .blocked)
        XCTAssertTrue(resM13LP.blockers.contains { $0.code == "M13_LP_EXCEEDS_PS" })

        // 4. M14: Dynamic roll exceeds equipment rating by 0.1 deg => M14_INCLINATION_LIMIT_EXCEEDED
        let m14Calc = M14MarineRefrigerationCalculator()
        let rmrs = M14VerifiedMarineLimits(
            profile: .rmrsPartXII,
            maxStaticList: try Angle.degrees(15.0),
            maxDynamicRoll: try Angle.degrees(22.5),
            maxStaticTrim: try Angle.degrees(5.0),
            maxDynamicPitch: try Angle.degrees(7.5),
            maxDesignSeawaterTemp: try Temperature.celsius(32.0),
            requiredStandbyCompressors: 1,
            requiredStandbyPumps: 1,
            sourceCitation: SourceCitation(sourceId: "rmrs", documentCode: "RMRS Part XII")
        )
        let resM14Roll = m14Calc.calculate(
            input: M14Input(
                mode: .detailed,
                classificationProfile: .rmrsPartXII,
                verifiedMarineLimits: rmrs,
                vesselConditions: M14VesselDesignConditions(
                    designSeawaterTemp: try Temperature.celsius(30.0),
                    vesselStaticList: try Angle.degrees(15.0),
                    vesselDynamicRoll: try Angle.degrees(22.6),
                    vesselStaticTrim: try Angle.degrees(5.0),
                    vesselDynamicPitch: try Angle.degrees(7.5)
                ),
                equipment: M14EquipmentMarineCapability(
                    isMarineCertifiedCompressor: true,
                    hasMarineOilManagement: true,
                    ratedMaxStaticList: try Angle.degrees(15.0),
                    ratedMaxDynamicRoll: try Angle.degrees(22.5),
                    ratedMaxStaticTrim: try Angle.degrees(5.0),
                    ratedMaxDynamicPitch: try Angle.degrees(7.5),
                    condenserTubeMaterial: .cuNi90_10,
                    condenserFoulingFactor: try ThermalResistance(value: 0.00009, unit: .squareMeterKelvinPerWatt),
                    installedCompressorCount: 2,
                    requiredOperatingCompressors: 1,
                    installedSeawaterPumpsCount: 2,
                    refrigerant: .R134a,
                    machineryRoomVentilationVerified: true
                )
            )
        )
        XCTAssertEqual(resM14Roll.status, .blocked)
        XCTAssertTrue(resM14Roll.blockers.contains { $0.code == "M14_INCLINATION_LIMIT_EXCEEDED" })

        // 5. M15: Secondary fluid temp outside verified bounds & bad seasonal weights
        let m15Calc = M15ChillerAndIndustrialCalculator()
        let megProps = M15VerifiedSecondaryFluidPoint(
            fluidKind: .ethyleneGlycol,
            concentration: try Percentage(percent: 30.0),
            density: try Density.kgPerM3(1045.0),
            specificHeatCapacity: try SpecificHeatCapacity(value: 3.65, unit: .kilojoulePerKgK),
            dynamicViscosity: try DynamicViscosity(value: 0.004, unit: .pascalSecond),
            thermalConductivity: try ThermalConductivity(value: 0.45, unit: .wPerMK),
            freezeTemp: try Temperature.celsius(-15.0),
            minValidTemp: try Temperature.celsius(-10.0),
            maxValidTemp: try Temperature.celsius(20.0),
            sourceCitation: SourceCitation(sourceId: "meg-30", documentCode: "MEG 30% Table")
        )
        let resM15Bounds = m15Calc.calculate(
            input: M15Input(
                mode: .fast,
                refrigerant: .R134a,
                evaporatingTemp: try Temperature.celsius(-15.0),
                condensingTemp: try Temperature.celsius(40.0),
                secondaryFluid: M15SecondaryFluidInput(
                    inletTemp: try Temperature.celsius(-5.0),
                    outletTemp: try Temperature.celsius(-12.0),
                    verifiedProperties: megProps
                ),
                coolingDuty: try ThermalPower(value: 20.0, unit: .kilowatt),
                hydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta(value: 25.0, unit: .kilopascal)
                )
            ),
            thermo: thermo
        )
        XCTAssertEqual(resM15Bounds.status, .blocked)
        XCTAssertTrue(resM15Bounds.blockers.contains { $0.code == "M15_FLUID_TEMP_OUT_OF_RANGE" })

        let badWeights = M15SeasonalRatingSpec(
            standardName: "EN 14825",
            points: [
                M15PartLoadPoint(
                    loadFraction: try Percentage(percent: 100.0),
                    weight: try DimensionlessRatio(rawRatio: 0.50),
                    coolingCapacity: try ThermalPower(value: 50.0, unit: .kilowatt),
                    totalElectricalPower: try ElectricalPower(value: 15.0, unit: .kilowatt)
                )
            ],
            sourceCitation: SourceCitation(sourceId: "en-14825", documentCode: "EN 14825")
        )
        let resM15Weights = m15Calc.calculate(
            input: M15Input(
                mode: .fast,
                refrigerant: .R134a,
                evaporatingTemp: try Temperature.celsius(5.0),
                condensingTemp: try Temperature.celsius(40.0),
                secondaryFluid: M15SecondaryFluidInput(
                    inletTemp: try Temperature.celsius(12.0),
                    outletTemp: try Temperature.celsius(7.0),
                    verifiedProperties: megProps
                ),
                coolingDuty: try ThermalPower(value: 20.0, unit: .kilowatt),
                hydraulicLoop: M15HydraulicLoopInput(
                    evaporatorPressureDrop: try PressureDelta(value: 25.0, unit: .kilopascal)
                ),
                seasonalEfficiencySpec: badWeights
            ),
            thermo: thermo
        )
        XCTAssertEqual(resM15Weights.status, .blocked)
        XCTAssertTrue(resM15Weights.blockers.contains { $0.code == "M15_INVALID_SEASONAL_WEIGHTS" })
    }
}
