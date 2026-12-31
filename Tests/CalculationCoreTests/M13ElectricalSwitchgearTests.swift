import CalculationCore
import CoreUnits
import XCTest

final class M13ElectricalSwitchgearTests: XCTestCase {

    private func makeSupply400V3Ph() throws -> M13SupplySpec {
        M13SupplySpec(
            phaseCount: .threePhase,
            motorNominalVoltage: try Voltage.volts(400.0),
            gridVoltage: try Voltage.volts(400.0),
            supplyFrequency: try Frequency.hz(50.0),
            powerFactor: try PowerFactor(rawValue: 0.85)
        )
    }

    func testSiemens3RV2041_4JA10_AndABB_MS165_At55A() throws {
        let calc = M13ElectricalAndAutomationCalculator()
        let input = M13Input(
            mode: .fast,
            supply: try makeSupply400V3Ph(),
            loads: [
                M13ElectricalLoadItem(
                    id: "COMP-55A",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(55.0),
                    lockedRotorCurrentLRA: try ElectricCurrent.amperes(260.0),
                    startingMethod: .directOnLine
                )
            ]
        )

        let res = calc.calculate(input: input)
        XCTAssertTrue(res.isValid)
        let sw = try XCTUnwrap(res.output?.switchgearSelection)

        XCTAssertEqual(sw.siemens.motorStarterProtector?.orderNumber, "3RV2041-4JA10")
        XCTAssertEqual(sw.siemens.motorStarterProtector?.legacyOrderNumber, "3RV1041-4JA10")
        XCTAssertEqual(sw.siemens.motorStarterProtector?.frameSize, "S3")
        XCTAssertEqual(sw.siemens.motorStarterProtector?.magneticTripCurrent?.value(in: .ampere) ?? 0.0, 819.0, accuracy: 1e-6)
        XCTAssertEqual(sw.siemens.contactor?.orderNumber, "3RT2037")
        XCTAssertEqual(sw.siemens.contactor?.ratedAC3Current400V.value(in: .ampere) ?? 0.0, 65.0, accuracy: 1e-6)
        XCTAssertEqual(sw.siemens.contactorCount, 1)

        XCTAssertEqual(sw.abb.motorStarterProtector?.orderNumber, "MS165-65")
        XCTAssertEqual(sw.abb.motorStarterProtector?.magneticTripCurrent?.value(in: .ampere) ?? 0.0, 975.0, accuracy: 1e-6)
        XCTAssertEqual(sw.abb.contactor?.orderNumber, "AF65")
        XCTAssertEqual(sw.abb.contactor?.ratedAC3Current400V.value(in: .ampere) ?? 0.0, 65.0, accuracy: 1e-6)
        XCTAssertEqual(sw.abb.contactorCount, 1)
    }

    func testMidCurrent22A_S0AndMS132() throws {
        let calc = M13ElectricalAndAutomationCalculator()
        let input = M13Input(
            mode: .fast,
            supply: try makeSupply400V3Ph(),
            loads: [
                M13ElectricalLoadItem(
                    id: "COMP-22A",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(22.0),
                    lockedRotorCurrentLRA: try ElectricCurrent.amperes(112.0),
                    startingMethod: .directOnLine
                )
            ]
        )

        let res = calc.calculate(input: input)
        XCTAssertTrue(res.isValid)
        let sw = try XCTUnwrap(res.output?.switchgearSelection)

        XCTAssertEqual(sw.siemens.motorStarterProtector?.orderNumber, "3RV2021-4CA10")
        XCTAssertEqual(sw.siemens.contactor?.orderNumber, "3RT2026")
        XCTAssertEqual(sw.siemens.contactor?.ratedAC3Current400V.value(in: .ampere) ?? 0.0, 25.0, accuracy: 1e-6)

        XCTAssertEqual(sw.abb.motorStarterProtector?.orderNumber, "MS132-25")
        XCTAssertEqual(sw.abb.contactor?.orderNumber, "AF26")
        XCTAssertEqual(sw.abb.contactor?.ratedAC3Current400V.value(in: .ampere) ?? 0.0, 26.0, accuracy: 1e-6)
    }

    func testPartWindingAndStarDeltaContactorCounts() throws {
        let calc = M13ElectricalAndAutomationCalculator()
        let pwInput = M13Input(
            mode: .fast,
            supply: try makeSupply400V3Ph(),
            loads: [
                M13ElectricalLoadItem(
                    id: "COMP-60A-PW",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(60.0),
                    startingMethod: .partWinding50_50()
                )
            ]
        )
        let pwSw = try XCTUnwrap(calc.calculate(input: pwInput).output?.switchgearSelection)
        // 60% of 60 A = 36 A -> 3RT2028 (38 A) x 2, AF38 (38 A) x 2
        XCTAssertEqual(pwSw.siemens.contactor?.orderNumber, "3RT2028")
        XCTAssertEqual(pwSw.siemens.contactorCount, 2)
        XCTAssertEqual(pwSw.abb.contactor?.orderNumber, "AF38")
        XCTAssertEqual(pwSw.abb.contactorCount, 2)

        let ydInput = M13Input(
            mode: .fast,
            supply: try makeSupply400V3Ph(),
            loads: [
                M13ElectricalLoadItem(
                    id: "COMP-60A-YD",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(60.0),
                    startingMethod: .starDelta
                )
            ]
        )
        let ydSw = try XCTUnwrap(calc.calculate(input: ydInput).output?.switchgearSelection)
        // 60 / sqrt(3) = 34.64 A -> 3RT2028 (38 A) x 3, AF38 (38 A) x 3
        XCTAssertEqual(ydSw.siemens.contactor?.orderNumber, "3RT2028")
        XCTAssertEqual(ydSw.siemens.contactorCount, 3)
        XCTAssertEqual(ydSw.abb.contactor?.orderNumber, "AF38")
        XCTAssertEqual(ydSw.abb.contactorCount, 3)
    }

    func testDefrostHeaterRCBOSelection() throws {
        let calc = M13ElectricalAndAutomationCalculator()
        let input = M13Input(
            mode: .fast,
            supply: try makeSupply400V3Ph(),
            loads: [
                M13ElectricalLoadItem(
                    id: "DEFROST-14A",
                    category: .defrostHeater,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(14.0),
                    startingMethod: .directOnLine
                )
            ]
        )

        let sw = try XCTUnwrap(calc.calculate(input: input).output?.switchgearSelection)
        XCTAssertEqual(sw.siemens.rcbo1PN?.orderNumber, "5SU1356-7KK16")
        XCTAssertEqual(sw.siemens.rcbo1PN?.ratedCurrent.value(in: .ampere) ?? 0.0, 16.0, accuracy: 1e-6)
        XCTAssertEqual(sw.abb.rcbo1PN?.orderNumber, "2CSR255140R1164")
        XCTAssertEqual(sw.abb.rcbo1PN?.typeDesignation, "DS201 C16 A30")
        XCTAssertEqual(sw.abb.rcbo3PN?.orderNumber, "2CSR256140R1164")
        XCTAssertEqual(sw.abb.rcbo3PN?.typeDesignation, "DS203NC C16 A30")
    }

    func testVFDBlocksTypeARCBO() throws {
        let calc = M13ElectricalAndAutomationCalculator()
        let input = M13Input(
            mode: .fast,
            supply: try makeSupply400V3Ph(),
            loads: [
                M13ElectricalLoadItem(
                    id: "COMP-VFD",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(22.0),
                    startingMethod: .externalVFD(
                        minHz: try Frequency.hz(25.0),
                        maxHz: try Frequency.hz(70.0)
                    )
                )
            ]
        )

        let sw = try XCTUnwrap(calc.calculate(input: input).output?.switchgearSelection)
        XCTAssertNil(sw.siemens.rcbo1PN)
        XCTAssertNil(sw.siemens.rcbo3PN)
        XCTAssertNil(sw.abb.rcbo1PN)
        XCTAssertNil(sw.abb.rcbo3PN)
        XCTAssertTrue(sw.siemens.warnings.contains { $0.contains("Type B") })
        XCTAssertTrue(sw.abb.warnings.contains { $0.contains("Type B") })
    }

    func testAboveRange120A_NoFabrication() throws {
        let calc = M13ElectricalAndAutomationCalculator()
        let input = M13Input(
            mode: .fast,
            supply: try makeSupply400V3Ph(),
            loads: [
                M13ElectricalLoadItem(
                    id: "COMP-120A",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(120.0),
                    startingMethod: .directOnLine
                )
            ]
        )

        let sw = try XCTUnwrap(calc.calculate(input: input).output?.switchgearSelection)
        XCTAssertNil(sw.siemens.motorStarterProtector)
        XCTAssertNil(sw.siemens.contactor)
        XCTAssertTrue(sw.siemens.mspNote?.contains("MCCB") ?? false)
        XCTAssertNil(sw.abb.motorStarterProtector)
        XCTAssertNil(sw.abb.contactor)
        XCTAssertTrue(sw.abb.mspNote?.contains("MCCB") ?? false)
    }

    func testHighLRAEmitsMagneticTripWarning() throws {
        let calc = M13ElectricalAndAutomationCalculator()
        let input = M13Input(
            mode: .fast,
            supply: try makeSupply400V3Ph(),
            loads: [
                M13ElectricalLoadItem(
                    id: "COMP-HIGH-LRA",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(18.0),
                    lockedRotorCurrentLRA: try ElectricCurrent.amperes(300.0),
                    startingMethod: .directOnLine
                )
            ]
        )

        let sw = try XCTUnwrap(calc.calculate(input: input).output?.switchgearSelection)
        XCTAssertEqual(sw.siemens.motorStarterProtector?.orderNumber, "3RV2021-4BA10")
        XCTAssertTrue(sw.siemens.warnings.contains { $0.contains("magnetic trip") })
        XCTAssertEqual(sw.abb.motorStarterProtector?.orderNumber, "MS132-20")
        XCTAssertEqual(sw.abb.motorStarterProtector?.magneticTripCurrent?.value(in: .ampere) ?? 0.0, 300.0, accuracy: 1e-6)
        XCTAssertTrue(sw.abb.warnings.contains { $0.contains("magnetic trip") })
    }

    func testSearchFindsLegacy3RV1041AndCrossReferencesABB() {
        let exact = M13ElectricalApparatusCatalog.search("3RV1041-4JA10")
        XCTAssertEqual(exact.msps.first?.orderNumber, "3RV2041-4JA10")

        let compact = M13ElectricalApparatusCatalog.search("3rv1041")
        XCTAssertTrue(compact.msps.contains { $0.orderNumber == "3RV2041-4JA10" })

        guard let siemens = exact.msps.first else {
            return XCTFail("Expected 3RV2041-4JA10 in search results")
        }
        let abbAnalogs = M13ElectricalApparatusCatalog.crossReferenceMSP(for: siemens)
        XCTAssertTrue(abbAnalogs.contains { $0.orderNumber == "MS165-65" })
    }

    func testCrossReferenceContactorSiemensAndABB() throws {
        let siemens65 = try XCTUnwrap(M13ElectricalApparatusCatalog.siemensContactors.first { $0.orderNumber == "3RT2037" })
        let abbEq = M13ElectricalApparatusCatalog.crossReferenceContactor(for: siemens65)
        XCTAssertEqual(abbEq?.orderNumber, "AF65")

        let abb65 = try XCTUnwrap(abbEq)
        let siemensEq = M13ElectricalApparatusCatalog.crossReferenceContactor(for: abb65)
        XCTAssertEqual(siemensEq?.orderNumber, "3RT2037")
    }

    func testSinglePhase230VDefrostHeaterSelection() throws {
        let calc = M13ElectricalAndAutomationCalculator()
        let input = M13Input(
            mode: .fast,
            supply: M13SupplySpec(
                phaseCount: .singlePhase,
                motorNominalVoltage: try Voltage.volts(230.0),
                gridVoltage: try Voltage.volts(230.0),
                supplyFrequency: try Frequency.hz(50.0),
                powerFactor: try PowerFactor(rawValue: 1.0)
            ),
            loads: [
                M13ElectricalLoadItem(
                    id: "DEFROST-230V-14A",
                    category: .defrostHeater,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(14.0),
                    lockedRotorCurrentLRA: nil,
                    startingMethod: .directOnLine
                )
            ]
        )

        let res = calc.calculate(input: input)
        XCTAssertTrue(res.isValid)
        let sw = try XCTUnwrap(res.output?.switchgearSelection)
        XCTAssertEqual(sw.siemens.rcbo1PN?.orderNumber, "5SU1356-7KK16")
        XCTAssertEqual(sw.abb.rcbo1PN?.orderNumber, "2CSR255140R1164")
        XCTAssertEqual(sw.abb.rcbo1PN?.typeDesignation, "DS201 C16 A30")
    }

    func testMultiLoadRefrigerationPanelSwitchgearSchedule() throws {
        let calc = M13ElectricalAndAutomationCalculator()
        let input = M13Input(
            mode: .fast,
            supply: try makeSupply400V3Ph(),
            loads: [
                M13ElectricalLoadItem(
                    id: "COMP-1",
                    category: .compressor,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(22.0),
                    lockedRotorCurrentLRA: try ElectricCurrent.amperes(112.0),
                    startingMethod: .directOnLine
                ),
                M13ElectricalLoadItem(
                    id: "COND-FAN-1",
                    category: .condenserFan,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(3.8),
                    lockedRotorCurrentLRA: try ElectricCurrent.amperes(18.0),
                    startingMethod: .directOnLine
                ),
                M13ElectricalLoadItem(
                    id: "EVAP-FAN-1",
                    category: .evaporatorFan,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(2.1),
                    lockedRotorCurrentLRA: try ElectricCurrent.amperes(10.0),
                    startingMethod: .directOnLine
                ),
                M13ElectricalLoadItem(
                    id: "DEFROST-1",
                    category: .defrostHeater,
                    maxOperatingCurrentMRA: try ElectricCurrent.amperes(12.0),
                    lockedRotorCurrentLRA: nil,
                    powerFactor: try PowerFactor(rawValue: 1.0),
                    startingMethod: .directOnLine
                )
            ]
        )

        let res = calc.calculate(input: input)
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.loadSwitchgearSelections.count, 4)
        XCTAssertEqual(out.switchgearSelection, out.loadSwitchgearSelections.first)
        XCTAssertEqual(out.totalRunningCurrent.value(in: .ampere), 39.9, accuracy: 0.05)
        XCTAssertEqual(out.peakInrushCurrent.value(in: .ampere), 129.9, accuracy: 0.05)

        for sel in out.loadSwitchgearSelections {
            XCTAssertNotNil(sel.siemens.motorStarterProtector, "Missing Siemens MSP for \(sel.loadId)")
            XCTAssertNotNil(sel.siemens.contactor, "Missing Siemens Contactor for \(sel.loadId)")
            XCTAssertNotNil(sel.abb.motorStarterProtector, "Missing ABB MSP for \(sel.loadId)")
            XCTAssertNotNil(sel.abb.contactor, "Missing ABB Contactor for \(sel.loadId)")
        }
        let heaterSel = try XCTUnwrap(out.loadSwitchgearSelections.first { $0.loadId == "DEFROST-1" })
        XCTAssertNotNil(heaterSel.abb.rcbo3PN)
    }
}
