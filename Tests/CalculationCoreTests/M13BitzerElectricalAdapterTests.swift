import CalculationCore
import CoreUnits
import EquipmentDatabase
import Foundation
import XCTest

final class M13BitzerElectricalAdapterTests: XCTestCase {

    private func verifiedDirectory() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("data/verified", isDirectory: true)
    }

    private func loadCatalogAndPUE7() throws -> (CompressorCatalogQueryService, PUE7CopperCableDataset) {
        let dir = verifiedDirectory()
        let bundle = try VerifiedCatalogJSONLoader().loadBundle(fromVerifiedDirectory: dir)
        let query = CompressorCatalogQueryService(bundle: bundle)
        let pue7 = try NormativeReferenceLoaders.loadPUE7CopperCables(
            from: dir.appendingPathComponent("rf_pue7_copper_cables_v1.json")
        )
        return (query, pue7)
    }

    func testCompressorCatalogQueryFiltersAndDeterministicSorting() throws {
        let (query, _) = try loadCatalogAndPUE7()
        XCTAssertEqual(query.records.count, 226)
        XCTAssertEqual(query.excludedOutOfScopeCount, 120)
        XCTAssertTrue(query.availableSeries.contains("ECOLINE_HFC_HFO"))
        XCTAssertTrue(query.availableSeries.contains("HS"))

        // Filter by series + displacement range + non-nil current
        let filtered = query.query(
            CompressorCatalogFilter(
                series: ["HS"],
                minDisplacement50Hz: try VolumeFlow.m3PerHour(80.0),
                maxDisplacement50Hz: try VolumeFlow.m3PerHour(200.0),
                requireNonNilCurrent: true,
                sortBy: .displacementAscending
            )
        )
        XCTAssertFalse(filtered.isEmpty)
        for i in 1..<filtered.count {
            let prev = filtered[i - 1].displacement50Hz?.value(in: .cubicMetersPerHour) ?? 0.0
            let curr = filtered[i].displacement50Hz?.value(in: .cubicMetersPerHour) ?? 0.0
            XCTAssertLessThanOrEqual(prev, curr)
        }

        // Text search
        let kes = query.query(CompressorCatalogFilter(searchText: "2KES-05Y"))
        XCTAssertEqual(kes.count, 1)
        XCTAssertEqual(kes[0].model, "2KES-05Y")
    }

    func testM13AdapterRealEcoline380VLRAvsMRAAndPUE7CableSizing() throws {
        let (query, pue7) = try loadCatalogAndPUE7()
        let kes = try XCTUnwrap(query.find(model: "2KES-05Y").first)
        XCTAssertEqual(kes.maxOperatingCurrent?.value(in: .ampere) ?? 0.0, 2.8, accuracy: 1e-6)

        // Operate 400 V motor at 380 V (-5%):
        // BITZER KP-101-2-RUS footnote 4: LRA scales by 0.95 (15.0 -> 14.25 A); MRA stays 2.8 A!
        let adapter = M13BitzerElectricalAdapter()
        let result = adapter.calculate(
            request: M13BitzerElectricalRequest(
                mode: .fast,
                compressor: kes,
                lockedRotorCurrentLRA: try ElectricCurrent.amperes(15.0),
                motorNominalVoltage: try Voltage.volts(400.0),
                gridVoltage: try Voltage.volts(380.0),
                supplyFrequency: try Frequency.hz(50.0),
                powerFactor: try PowerFactor(rawValue: 0.85),
                startingMethod: .directOnLine,
                cableLineLength: try Length.meter(20.0),
                pue7Dataset: pue7
            )
        )
        XCTAssertTrue(result.isValid)
        let eval = try XCTUnwrap(result.output?.loadEvaluations.first)
        XCTAssertEqual(eval.runningCurrent.value(in: .ampere), 2.8, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(eval.voltageScaledLRA).value(in: .ampere), 14.25, accuracy: 1e-6)
        XCTAssertNotNil(result.output?.cableResult)
    }

    func testM13AdapterRealScrewCompressorAndMissingMRABlocker() throws {
        let (query, pue7) = try loadCatalogAndPUE7()
        let adapter = M13BitzerElectricalAdapter()

        // Real BITZER HS screw compressor with verified MRA = 52.0 A
        let hsk = try XCTUnwrap(query.find(model: "HSK5343-30").first)
        let screwRes = adapter.calculate(
            request: M13BitzerElectricalRequest(
                mode: .fast,
                compressor: hsk,
                motorNominalVoltage: try Voltage.volts(400.0),
                gridVoltage: try Voltage.volts(400.0),
                supplyFrequency: try Frequency.hz(50.0),
                powerFactor: try PowerFactor(rawValue: 0.88),
                startingMethod: .partWinding50_50(),
                cableLineLength: try Length.meter(30.0),
                pue7Dataset: pue7
            )
        )
        XCTAssertTrue(screwRes.isValid)
        let screwEval = try XCTUnwrap(screwRes.output?.loadEvaluations.first)
        XCTAssertEqual(screwEval.runningCurrent.value(in: .ampere), 52.0, accuracy: 1e-6)
        XCTAssertEqual(screwEval.requiredContactorAC3Current.value(in: .ampere), 31.2, accuracy: 1e-6)
        XCTAssertEqual(screwEval.requiredContactorCount, 2)
        XCTAssertTrue(screwRes.warnings.contains { $0.code == "M13_MISSING_CATALOG_LRA" })
        XCTAssertNotNil(screwRes.output?.cableResult)

        // Real BITZER model with nil MRA => strict blocker (AGENTS.md §2.1)
        let missingMRA = try XCTUnwrap(query.records.first { $0.maxOperatingCurrent == nil })
        let blockedRes = adapter.calculate(
            request: M13BitzerElectricalRequest(
                mode: .fast,
                compressor: missingMRA,
                motorNominalVoltage: try Voltage.volts(400.0),
                gridVoltage: try Voltage.volts(400.0),
                supplyFrequency: try Frequency.hz(50.0),
                cableLineLength: try Length.meter(15.0),
                pue7Dataset: pue7
            )
        )
        XCTAssertEqual(blockedRes.status, .blocked)
        XCTAssertTrue(blockedRes.blockers.contains { $0.code == "M13_MISSING_CATALOG_MRA" })
    }

    func testM13AdapterVFDInterlockOnEcolineWithCR() throws {
        let (query, pue7) = try loadCatalogAndPUE7()
        let kes = try XCTUnwrap(query.find(model: "2KES-05Y").first)
        let adapter = M13BitzerElectricalAdapter()
        let res = adapter.calculate(
            request: M13BitzerElectricalRequest(
                mode: .fast,
                compressor: kes,
                motorNominalVoltage: try Voltage.volts(400.0),
                gridVoltage: try Voltage.volts(400.0),
                supplyFrequency: try Frequency.hz(50.0),
                startingMethod: .externalVFD(minHz: try Frequency.hz(25.0), maxHz: try Frequency.hz(60.0)),
                hasMechanicalCR: true,
                cableLineLength: try Length.meter(10.0),
                pue7Dataset: pue7
            )
        )
        XCTAssertEqual(res.status, .blocked)
        XCTAssertTrue(res.blockers.contains { $0.code == "M13_VFD_CR_INTERLOCK" })
    }
}
