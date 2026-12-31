import CalculationCore
import CoreUnits
import Foundation
import ReportEngine
import ThermoEngine
import XCTest

final class ModuleReportAdaptersTests: XCTestCase {

    private func loadRealCoolProp() throws -> TabulatedCoolPropBackend {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified/thermo_saturation_tables_v1.json")
        return try TabulatedCoolPropBackend(fileURL: url)
    }

    func testM01M11M12M13AdaptersAndFullReportExportRoundTrip() throws {
        let thermo = try loadRealCoolProp()

        // M01 fast mode (preserves explicit assumptions + statePoints)
        let m01Res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R448A,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(45.0), reference: .dewPoint),
                usefulSuperheat: try TemperatureDelta.kelvinDelta(10.0),
                subcooling: try TemperatureDelta.kelvinDelta(2.0),
                targetCoolingCapacity: try ThermalPower.kW(15.0)
            ),
            thermo: thermo
        )
        let m01Sec = try ReportSectionAdapter.adaptM01(m01Res)
        XCTAssertEqual(m01Sec.moduleId, .m01)
        XCTAssertEqual(m01Sec.statePoints.count, 5)
        XCTAssertTrue(m01Sec.typedResults.contains { $0.key == "cop_theo" && $0.typedValue != nil })
        XCTAssertFalse(m01Sec.trace.assumptions.isEmpty)
        XCTAssertEqual(m01Sec.runResultDigest.count, 64)

        // M11 P/T
        let m11Res = M11RefrigerantPTCalculator().calculate(
            input: M11Input(
                mode: .fast,
                refrigerant: .R448A,
                operation: .pressureFromTemperature(temperature: try .celsius(0.0), reference: .dewPoint)
            ),
            thermo: thermo
        )
        let m11Sec = try ReportSectionAdapter.adaptM11(m11Res)
        XCTAssertEqual(m11Sec.moduleId, .m11)
        XCTAssertTrue(m11Sec.typedResults.contains { $0.key == "glide" })

        // M12 Product freezing
        let beef = M12VerifiedProductProperties(
            productId: "beef",
            name: "Beef",
            cpAboveFreezing: try SpecificHeatCapacity(value: 3.5, unit: .kilojoulePerKgK),
            cpBelowFreezing: try SpecificHeatCapacity(value: 1.9, unit: .kilojoulePerKgK),
            latentHeatOfFreezing: try Enthalpy(value: 250.0, unit: .kilojoulePerKg),
            freezingTemp: try .celsius(-1.0),
            sourceCitation: SourceCitation(sourceId: "ashrae-test", documentCode: "ASHRAE Table 3")
        )
        let m12Res = M12ProductCoolingFreezingCalculator().calculate(
            input: M12Input(
                mode: .fast,
                product: .verified(beef),
                batchMass: try Mass.kg(500.0),
                initialProductTemp: try .celsius(15.0),
                targetProductTemp: try .celsius(-18.0),
                processDuration: try TimeDuration.hours(10.0),
                chamberAirTemp: try .celsius(-25.0)
            )
        )
        let m12Sec = try ReportSectionAdapter.adaptM12(m12Res)
        XCTAssertEqual(m12Sec.moduleId, .m12)
        XCTAssertTrue(m12Sec.typedResults.contains { $0.key == "q_total_energy" })

        // M13 Electrical
        let m13Res = M13ElectricalAndAutomationCalculator().calculate(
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
                        id: "comp-1",
                        category: .compressor,
                        maxOperatingCurrentMRA: try ElectricCurrent.amperes(18.0)
                    )
                ]
            )
        )
        let m13Sec = try ReportSectionAdapter.adaptM13(m13Res)
        XCTAssertEqual(m13Sec.moduleId, .m13)
        XCTAssertTrue(m13Sec.typedResults.contains { $0.key == "total_running_current" })

        // Build full EngineeringReportDocument & export JSON / HTML / CSV
        let bundle = ReportSourceBundle(
            projectId: "proj-adapters",
            projectName: "Adapters Smoke Test",
            generatedAtISO: "2026-12-22T12:00:00Z",
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            requestedKind: .draft,
            language: .ru,
            sections: [m01Sec, m11Sec, m12Sec, m13Sec]
        )
        let doc = try ReportDocumentBuilder.build(from: bundle)
        XCTAssertEqual(doc.reportKind, .draft)
        XCTAssertEqual(doc.integrity.documentSHA256.count, 64)

        let jsonBytes = try CanonicalJSONReportExporter.export(doc)
        let html = String(decoding: HTMLReportExporter.export(doc), as: UTF8.self)
        let csv = String(decoding: CSVBOMExporter.export(items: [], dialect: .excelRU), as: UTF8.self)
        XCTAssertFalse(jsonBytes.isEmpty)
        XCTAssertTrue(html.contains("M01"))
        XCTAssertTrue(html.contains("M13"))
        XCTAssertTrue(csv.hasPrefix("\u{FEFF}"))
    }

    func testBlockedResultProducesEmptyTypedResultsAndStatePoints() throws {
        let m12Blocked = M12ProductCoolingFreezingCalculator().calculate(
            input: M12Input(
                mode: .fast,
                product: .verified(
                    M12VerifiedProductProperties(
                        productId: "apple",
                        name: "Apple",
                        cpAboveFreezing: try SpecificHeatCapacity(value: 3.6, unit: .kilojoulePerKgK),
                        latentHeatOfFreezing: try Enthalpy(value: 280.0, unit: .kilojoulePerKg),
                        freezingTemp: try .celsius(-1.5),
                        sourceCitation: SourceCitation(sourceId: "ashrae-test", documentCode: "ASHRAE Table 3")
                    )
                ),
                batchMass: try Mass.kg(100.0),
                initialProductTemp: try .celsius(15.0),
                targetProductTemp: try .celsius(-2.0), // 2nd Law violation < chamberAirTemp
                processDuration: try TimeDuration.hours(5.0),
                chamberAirTemp: try .celsius(2.0)
            )
        )
        XCTAssertEqual(m12Blocked.status, .blocked)
        let sec = try ReportSectionAdapter.adaptM12(m12Blocked)
        XCTAssertEqual(sec.status, .blocked)
        XCTAssertTrue(sec.typedResults.isEmpty)
        XCTAssertTrue(sec.statePoints.isEmpty)
        XCTAssertFalse(sec.trace.blockers.isEmpty)
    }

    func testM13AdapterIncludesSiemensAndABBSwitchgearInReport() throws {
        let m13Valid = M13ElectricalAndAutomationCalculator().calculate(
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
                        id: "comp-55a",
                        category: .compressor,
                        maxOperatingCurrentMRA: try ElectricCurrent.amperes(55.0)
                    )
                ]
            )
        )
        let sec = try ReportSectionAdapter.adaptM13(m13Valid)
        XCTAssertTrue(sec.typedResults.contains { $0.key == "siemens_msp" && $0.renderedValue(language: .en).contains("3RV2041-4JA10") })
        XCTAssertTrue(sec.typedResults.contains { $0.key == "siemens_msp" && $0.renderedValue(language: .en).contains("3RV1041-4JA10") })
        XCTAssertTrue(sec.typedResults.contains { $0.key == "siemens_contactor" && $0.renderedValue(language: .en).contains("3RT2037") })
        XCTAssertTrue(sec.typedResults.contains { $0.key == "abb_msp" && $0.renderedValue(language: .en).contains("MS165-65") })
        XCTAssertTrue(sec.typedResults.contains { $0.key == "abb_contactor" && $0.renderedValue(language: .en).contains("AF65") })

        // Verify .blocked emits zero rows (strict zero-number guard)
        let m13Blocked = M13ElectricalAndAutomationCalculator().calculate(
            input: M13Input(
                mode: .fast,
                supply: M13SupplySpec(
                    phaseCount: .threePhase,
                    motorNominalVoltage: try Voltage.volts(400.0),
                    gridVoltage: try Voltage.volts(400.0),
                    supplyFrequency: try Frequency.hz(50.0)
                ),
                loads: []
            )
        )
        XCTAssertEqual(m13Blocked.status, .blocked)
        let blockedSec = try ReportSectionAdapter.adaptM13(m13Blocked)
        XCTAssertTrue(blockedSec.typedResults.isEmpty)
    }

    func testM13AdapterExportsMultiFeederPanelSchedule() throws {
        let m13Panel = M13ElectricalAndAutomationCalculator().calculate(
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
                        id: "COMP-1",
                        category: .compressor,
                        maxOperatingCurrentMRA: try ElectricCurrent.amperes(22.0),
                        lockedRotorCurrentLRA: try ElectricCurrent.amperes(112.0)
                    ),
                    M13ElectricalLoadItem(
                        id: "DEFROST-1",
                        category: .defrostHeater,
                        maxOperatingCurrentMRA: try ElectricCurrent.amperes(12.0),
                        lockedRotorCurrentLRA: nil,
                        powerFactor: try PowerFactor(rawValue: 1.0)
                    )
                ]
            )
        )
        let sec = try ReportSectionAdapter.adaptM13(m13Panel)
        XCTAssertTrue(sec.typedResults.contains { $0.key == "feeder_COMP-1_siemens" })
        XCTAssertTrue(sec.typedResults.contains { $0.key == "feeder_COMP-1_abb" })
        XCTAssertTrue(sec.typedResults.contains { $0.key == "feeder_DEFROST-1_siemens" })
        XCTAssertTrue(sec.typedResults.contains { $0.key == "feeder_DEFROST-1_abb" })
    }

    func testM04AdapterExportsEN328AndMatchingSeriesAndBlocksWhenBlocked() throws {
        let dummySat = try SaturationPair(
            pressure: try AbsolutePressure.bar(2.16),
            bubbleTemp: try Temperature.celsius(-8.0),
            dewTemp: try Temperature.celsius(-8.0)
        )
        let rating = try M04HeatExchangerCatalog.evaluateStandardRating(
            role: .evaporator,
            refrigerant: .R134a,
            heatDuty: try ThermalPower.kW(12.0),
            airInletTemp: try Temperature.celsius(0.0),
            deltaT1: try TemperatureDelta.kelvinDelta(8.0),
            airDensityCorrectionRatio: try DimensionlessRatio(rawRatio: 1.0)
        )
        let out = M04HeatExchangerOutput(
            role: .evaporator,
            refrigerant: .R134a,
            saturation: dummySat,
            tempReferenceUsed: .dewPoint,
            heatDuty: try ThermalPower.kW(12.0),
            deltaT1: try TemperatureDelta.kelvinDelta(8.0),
            deltaT2: try TemperatureDelta.kelvinDelta(4.0),
            lmtd: try TemperatureDelta.kelvinDelta(5.77),
            effectiveTempDiff: try TemperatureDelta.kelvinDelta(5.77),
            foulingFactorUsed: try ThermalResistance.m2KPerWatt(0.000018),
            cleanOverallU: nil,
            fouledOverallU: nil,
            requiredArea: nil,
            airDensityCorrectionRatio: try DimensionlessRatio(rawRatio: 1.0),
            secondaryFluidDuty: nil,
            standardRatingAssessment: rating
        )
        let validTrace = CalculationTrace(
            moduleId: .m04,
            mode: .fast,
            thermoBackend: "test",
            inputs: [],
            assumptions: [],
            steps: [],
            warnings: [],
            blockers: [],
            sources: []
        )
        let validResult = CalculationResult(
            output: out,
            status: .valid,
            warnings: [],
            blockers: [],
            trace: validTrace
        )
        let sec = try ReportSectionAdapter.adaptM04(validResult)
        XCTAssertTrue(sec.typedResults.contains { $0.key == "en_standard_condition" && $0.renderedValue(language: .en) == "EN 328 SC2" })
        XCTAssertTrue(sec.typedResults.contains { $0.key == "equivalent_nominal_capacity" })
        XCTAssertTrue(sec.typedResults.contains { $0.key == "matching_hx_series" && $0.renderedValue(language: .en).contains("GACC RX") })

        let blocker = CalculationWarning(severity: .blocker, code: "M04_TEMP_CROSS", message: "Temperature cross")
        let blockedTrace = CalculationTrace(
            moduleId: .m04,
            mode: .fast,
            thermoBackend: "test",
            inputs: [],
            assumptions: [],
            steps: [],
            warnings: [],
            blockers: [blocker],
            sources: []
        )
        let blockedResult = CalculationResult<M04HeatExchangerOutput>(
            output: nil,
            status: .blocked,
            warnings: [],
            blockers: [blocker],
            trace: blockedTrace
        )
        let blockedSec = try ReportSectionAdapter.adaptM04(blockedResult)
        XCTAssertEqual(blockedSec.status, .blocked)
        XCTAssertTrue(blockedSec.typedResults.isEmpty)
    }

    func testAdaptM01QuickSelectorSectionBuildsFinalReportAndExportsHTML() throws {
        let thermo = try loadRealCoolProp()
        let m01Res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R448A,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(45.0), reference: .dewPoint),
                usefulSuperheat: try TemperatureDelta.kelvinDelta(7.0),
                subcooling: try TemperatureDelta.kelvinDelta(3.0),
                targetCoolingCapacity: try ThermalPower.kW(10.0)
            ),
            thermo: thermo
        )
        XCTAssertEqual(m01Res.status, .warning)
        XCTAssertNotNil(m01Res.output)
        let sec = try ReportSectionAdapter.adaptM01(
            m01Res,
            sectionId: "sec-quick-selector-m01",
            title: "Compressor Screening — M01 Cycle"
        )
        XCTAssertEqual(sec.sectionId, "sec-quick-selector-m01")
        let bundle = ReportSourceBundle(
            projectId: nil,
            projectName: sec.title,
            generatedAtISO: "2026-12-31T00:00:00Z",
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            catalog: ReportCatalogIdentity(
                catalogVersion: "v1.0-test",
                catalogSHA256: String(repeating: "a", count: 64),
                channel: "dev"
            ),
            requestedKind: .final,
            language: .en,
            sections: [sec]
        )
        let doc = try ReportDocumentBuilder.build(from: bundle)
        XCTAssertEqual(doc.reportKind, .final)
        XCTAssertNil(doc.header.draftWatermark)
        let html = try XCTUnwrap(String(data: HTMLReportExporter.export(doc), encoding: .utf8))
        XCTAssertTrue(html.contains("Compressor Screening"))
        XCTAssertTrue(html.contains("R448A"))
        let jsonData = try CanonicalJSONReportExporter.export(doc, pretty: true)
        XCTAssertFalse(jsonData.isEmpty)
        _ = try JSONSerialization.jsonObject(with: jsonData)
    }

    func testWizardMultiSectionM02AndM01ReportBundleExportsHTMLAndDowngradesWhenBlocked() throws {
        let thermo = try loadRealCoolProp()
        let meatSpec = ProductThermalSpec(
            name: "Meat (chilled)",
            specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.18, unit: .kilojoulePerKgK),
            sourceId: "ashrae_handbook_2022"
        )
        let m02Res = M02ColdRoomLoadCalculator.calculate(
            input: M02ColdRoomInput(
                mode: .fast,
                length: try Length(value: 6.0, unit: .meter),
                width: try Length(value: 5.0, unit: .meter),
                height: try Length(value: 3.6, unit: .meter),
                chamberAirTemp: try .celsius(5.0),
                chamberRelativeHumidity: try Percentage(percent: 80),
                ambientTemp: try .celsius(32.0),
                ambientRelativeHumidity: try Percentage(percent: 55),
                floorAmbientTemp: try .celsius(10.0),
                insulatedFloor: true,
                insulationThickness: try Length(value: 100, unit: .millimeter),
                productDailyTurnover: try Mass(value: 4000, unit: .kilogram),
                storedProductMass: try Mass(value: 20_000, unit: .kilogram),
                productIncomingTemp: try .celsius(10.0),
                productTargetTemp: try .celsius(5.0),
                productSpec: meatSpec,
                lightingPower: try .watt(240),
                evaporatorFanPower: try .watt(210),
                peopleCount: 2,
                compressorRuntimeHoursPerDay: try TimeDuration(value: 17.3, unit: .hour)
            )
        )
        let m01Res = M01CycleCalculator.calculate(
            input: M01CycleInput(
                mode: .fast,
                refrigerant: .R448A,
                evaporationSpec: .temperature(try .celsius(-10.0), reference: .dewPoint),
                condensationSpec: .temperature(try .celsius(45.0), reference: .dewPoint),
                usefulSuperheat: try TemperatureDelta.kelvinDelta(7.0),
                subcooling: try TemperatureDelta.kelvinDelta(3.0),
                targetCoolingCapacity: try ThermalPower.kW(10.0)
            ),
            thermo: thermo
        )
        let secM02 = try ReportSectionAdapter.adaptM02(m02Res, sectionId: "sec-wizard-m02", title: "Cold Room — Heat Load M02")
        let secM01 = try ReportSectionAdapter.adaptM01(m01Res, sectionId: "sec-wizard-m01", title: "Cold Room — Cycle M01")

        let catalog = ReportCatalogIdentity(
            catalogVersion: "v1.0-test",
            catalogSHA256: String(repeating: "a", count: 64),
            channel: "dev"
        )
        let validDoc = try ReportDocumentBuilder.build(
            from: ReportSourceBundle(
                projectId: nil,
                projectName: "Cold Room Sizing Dossier (M02 + M01)",
                generatedAtISO: "2026-12-31T00:00:00Z",
                appVersion: "1.0.0",
                coreVersion: "1.0.0",
                catalog: catalog,
                requestedKind: .final,
                language: .en,
                sections: [secM02, secM01]
            )
        )
        XCTAssertEqual(validDoc.reportKind, .final)
        XCTAssertNil(validDoc.header.draftWatermark)
        XCTAssertEqual(validDoc.sections.count, 2)
        let html = try XCTUnwrap(String(data: HTMLReportExporter.export(validDoc), encoding: .utf8))
        XCTAssertTrue(html.contains("Cold Room — Heat Load M02"))
        XCTAssertTrue(html.contains("Cold Room — Cycle M01"))
        let jsonData = try CanonicalJSONReportExporter.export(validDoc, pretty: true)
        _ = try JSONSerialization.jsonObject(with: jsonData)

        let blockedM01 = ReportSourceSection(
            sectionId: "sec-wizard-m01",
            moduleId: .m01,
            title: "Cold Room — Cycle M01",
            runId: "r-blocked",
            runResultDigest: String(repeating: "f", count: 64),
            status: .blocked,
            trace: CalculationTrace(
                moduleId: .m01,
                mode: .fast,
                blockers: [CalculationWarning(severity: .blocker, code: "CYCLE_BLOCKED", message: "Invalid evaporating pressure")]
            )
        )
        let mixedDoc = try ReportDocumentBuilder.build(
            from: ReportSourceBundle(
                projectId: nil,
                projectName: "Cold Room Sizing Dossier (M02 + M01)",
                generatedAtISO: "2026-12-31T00:00:00Z",
                appVersion: "1.0.0",
                coreVersion: "1.0.0",
                catalog: catalog,
                requestedKind: .final,
                language: .en,
                sections: [secM02, blockedM01]
            )
        )
        XCTAssertEqual(mixedDoc.reportKind, .draft)
        XCTAssertNotNil(mixedDoc.header.draftWatermark)
    }
}
