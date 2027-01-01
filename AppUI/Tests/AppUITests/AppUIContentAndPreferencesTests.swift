#if canImport(SwiftUI) && canImport(XCTest)
import CalculationCore
import CoreUnits
import EquipmentDatabase
import Foundation
import ReportEngine
import ThermoEngine
import XCTest
@testable import RefrigerationToolbox

@MainActor
final class AppUIContentAndPreferencesTests: XCTestCase {

    private func containsPork(_ text: String) -> Bool {
        let lower = text.lowercased()
        return lower.contains("свинин") || lower.contains("pork")
    }

    func testEngineeringHelpCatalogAllEntriesNonEmptyAndZeroPork() {
        let allItems: [ParameterHelp] = [
            EngineeringHelpCatalog.pressureScale,
            EngineeringHelpCatalog.temperatureReference,
            EngineeringHelpCatalog.evaporatingTemp,
            EngineeringHelpCatalog.condensingTemp,
            EngineeringHelpCatalog.superheat,
            EngineeringHelpCatalog.subcooling,
            EngineeringHelpCatalog.coolingCapacity,
            EngineeringHelpCatalog.suctionLineSuperheat,
            EngineeringHelpCatalog.isentropicEfficiency,
            EngineeringHelpCatalog.electromechanicalEfficiency,
            EngineeringHelpCatalog.cop,
            EngineeringHelpCatalog.mraLra,
            EngineeringHelpCatalog.pipingDeltaP,
            EngineeringHelpCatalog.coldRoomHeatLoad,
            EngineeringHelpCatalog.receiverPSV,
            EngineeringHelpCatalog.en378Safety,
            EngineeringHelpCatalog.switchgearSiemensABB,
        ]
        XCTAssertEqual(allItems.count, 17)
        for item in allItems {
            XCTAssertFalse(item.titleRU.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(item.titleEN.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(item.summaryRU.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(item.summaryEN.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(containsPork(item.titleRU))
            XCTAssertFalse(containsPork(item.titleEN))
            XCTAssertFalse(containsPork(item.summaryRU))
            XCTAssertFalse(containsPork(item.summaryEN))
        }
    }

    func testEngineeringHandbookHasElevenArticlesUniqueIdsAndZeroPork() {
        let articles = EngineeringHandbookContent.articles
        XCTAssertEqual(articles.count, 11)
        let ids = Set(articles.map(\.id))
        XCTAssertEqual(ids.count, 11)
        XCTAssertTrue(ids.contains("siemens-abb-switchgear-guide"))
        XCTAssertTrue(ids.contains("en328-en327-hx-selection-guide"))

        for article in articles {
            XCTAssertFalse(article.sections.isEmpty)
            XCTAssertFalse(containsPork(article.titleRU))
            XCTAssertFalse(containsPork(article.titleEN))
            for section in article.sections {
                XCTAssertFalse(section.bodyRU.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                XCTAssertFalse(section.bodyEN.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                XCTAssertFalse(containsPork(section.bodyRU))
                XCTAssertFalse(containsPork(section.bodyEN))
            }
        }
    }

    func testSymptomTroubleshooterHasTwelveSymptomsUniqueIdsAndZeroPork() {
        let symptoms = SymptomTroubleshooterView.symptoms
        XCTAssertEqual(symptoms.count, 12)
        XCTAssertEqual(Set(symptoms.map(\.id)).count, 12)
        for s in symptoms {
            XCTAssertFalse(s.titleRU.isEmpty)
            XCTAssertFalse(s.titleEN.isEmpty)
            XCTAssertFalse(containsPork(s.titleRU))
            XCTAssertFalse(containsPork(s.titleEN))
        }
    }

    func testFieldChecklistsHaveFourChecklistsTwentySixStepsAndZeroPork() {
        let lists = FieldChecklistCatalog.all
        XCTAssertEqual(lists.count, 4)
        let totalSteps = lists.reduce(0) { $0 + $1.steps.count }
        XCTAssertEqual(totalSteps, 26)
        XCTAssertEqual(Set(lists.map(\.id)).count, 4)
        for list in lists {
            XCTAssertFalse(containsPork(list.titleRU))
            XCTAssertFalse(containsPork(list.titleEN))
            for step in list.steps {
                XCTAssertFalse(containsPork(step.titleRU))
                XCTAssertFalse(containsPork(step.titleEN))
            }
        }
    }

    func testBarometerPressureValidatorAcceptsNormalAndRejectsOutOfRange() throws {
        let seaLevel = try BarometerPressureValidator.atmosphericReference(fromKilopascals: 101.325)
        XCTAssertEqual(seaLevel.pressure.value(in: .bar), 1.01325, accuracy: 1e-6)

        let highland = try BarometerPressureValidator.atmosphericReference(fromKilopascals: 91.0)
        XCTAssertEqual(highland.pressure.value(in: .bar), 0.91, accuracy: 1e-6)

        XCTAssertThrowsError(try BarometerPressureValidator.atmosphericReference(fromKilopascals: 30.0))
        XCTAssertThrowsError(try BarometerPressureValidator.atmosphericReference(fromKilopascals: 150.0))
        XCTAssertThrowsError(try BarometerPressureValidator.atmosphericReference(fromKilopascals: .nan))
    }

    func testUnitPreferencesReportHeaderFormatting() {
        let both = UnitDisplayPreferences(organizationName: "  ХолодПроект ", engineerName: " Иванов А.В. ")
        XCTAssertEqual(both.formattedReportHeader, "ХолодПроект • Иванов А.В.")

        let orgOnly = UnitDisplayPreferences(organizationName: "ХолодПроект", engineerName: "   ")
        XCTAssertEqual(orgOnly.formattedReportHeader, "ХолодПроект")

        let engOnly = UnitDisplayPreferences(organizationName: "", engineerName: "Иванов А.В.")
        XCTAssertEqual(engOnly.formattedReportHeader, "Иванов А.В.")

        let blank = UnitDisplayPreferences(organizationName: "   ", engineerName: "\n")
        XCTAssertNil(blank.formattedReportHeader)
    }

    func testDiagnosticsHubHasTwentyTwoToolsUniqueIdsAndZeroPork() {
        let tools = EngineeringDiagnosticsHubView.tools
        XCTAssertEqual(tools.count, 22)
        let ids = Set(tools.map(\.id))
        XCTAssertEqual(ids.count, 22)
        XCTAssertTrue(ids.contains("txv-eev-kv"))
        XCTAssertTrue(ids.contains("prv-sizing"))
        XCTAssertTrue(ids.contains("vfd-altitude-derating"))
        XCTAssertTrue(ids.contains("cooling-tower-approach"))
        XCTAssertTrue(ids.contains("refrigerant-charge"))
        XCTAssertTrue(ids.contains("pump-hydraulic-power"))
        XCTAssertTrue(ids.contains("subcooler-effectiveness"))
        XCTAssertTrue(ids.contains("expansion-vessel-sizing"))
        XCTAssertTrue(ids.contains("pipe-heat-gain"))
        XCTAssertTrue(ids.contains("ventilation-load"))
        XCTAssertTrue(ids.contains("cooling-water-blowdown"))
        XCTAssertTrue(ids.contains("cooling-load-diversity"))

        XCTAssertEqual(EngineeringDiagnosticsHubView.filteredTools(category: .all, query: "").count, 22)
        for cat in EngineeringDiagnosticsHubView.DiagnosticCategory.allCases where cat != .all {
            XCTAssertFalse(EngineeringDiagnosticsHubView.filteredTools(category: cat, query: "").isEmpty)
        }
        XCTAssertTrue(EngineeringDiagnosticsHubView.filteredTools(category: .all, query: "EN 13136").contains { $0.id == "prv-sizing" })
        XCTAssertTrue(EngineeringDiagnosticsHubView.filteredTools(category: .all, query: "ISO 9906").contains { $0.id == "pump-hydraulic-power" })

        for tool in tools {
            XCTAssertFalse(tool.titleRU.isEmpty)
            XCTAssertFalse(tool.titleEN.isEmpty)
            XCTAssertFalse(containsPork(tool.titleRU))
            XCTAssertFalse(containsPork(tool.titleEN))
            XCTAssertFalse(containsPork(tool.summaryRU))
            XCTAssertFalse(containsPork(tool.summaryEN))
        }
    }

    func testDiagnosticShareSummaryFormatsValidAndRedactsStepsWhenBlocked() {
        let validTrace = CalculationTrace(
            moduleId: .m05,
            mode: .detailed,
            inputs: [TracedInput(key: "flow", label: "Flow", valueDisplay: "0.08 kg/s")],
            steps: [TraceStep(formulaId: "f1", description: "Capacity", equation: "Q = m*dh", resultDisplay: "12.50 kW")],
            sources: [SourceCitation(sourceId: "src-1", documentCode: "ISO 12241", version: "2022")]
        )
        let validText = DiagnosticToolDetailView.formatShareSummary(
            title: "Pipe Heat Gain",
            standardRef: "ISO 12241",
            status: .valid,
            trace: validTrace,
            engineerHeader: "ХолодПроект • Иванов А.В.",
            isRU: false
        )
        XCTAssertTrue(validText.contains("Pipe Heat Gain"))
        XCTAssertTrue(validText.contains("ХолодПроект • Иванов А.В."))
        XCTAssertTrue(validText.contains("0.08 kg/s"))
        XCTAssertTrue(validText.contains("12.50 kW"))
        XCTAssertTrue(validText.contains("ISO 12241 (2022)"))

        let blockedTrace = CalculationTrace(
            moduleId: .m05,
            mode: .detailed,
            inputs: [TracedInput(key: "dp", label: "dP", valueDisplay: "-1 bar")],
            steps: [TraceStep(formulaId: "f2", description: "Leaky Result", equation: "Q", resultDisplay: "99.99 kW")],
            warnings: [CalculationWarning(severity: .warning, code: "HIDDEN_WARN", message: "Should be redacted when blocked")],
            blockers: [CalculationWarning(severity: .blocker, code: "INVALID_DP", message: "Negative pressure drop")]
        )
        let blockedText = DiagnosticToolDetailView.formatShareSummary(
            title: "TXV Kv",
            standardRef: "IEC 60534-2-1",
            status: .blocked,
            trace: blockedTrace,
            engineerHeader: nil,
            isRU: true
        )
        XCTAssertTrue(blockedText.contains("INVALID_DP"))
        XCTAssertTrue(blockedText.contains("Negative pressure drop"))
        XCTAssertFalse(blockedText.contains("99.99 kW"))
        XCTAssertFalse(blockedText.contains("Should be redacted when blocked"))
    }

    func testDiagnosticReportBundleBuilderSetsMetadataAndPreservesBlockedDowngrade() throws {
        let catalog = ReportCatalogIdentity(
            catalogVersion: "v1.0-test",
            catalogSHA256: String(repeating: "c", count: 64),
            channel: "dev"
        )
        let validSec = ReportSourceSection(
            sectionId: "sec-diag-test-ok",
            moduleId: .m04,
            title: "Condenser Fouling Impact",
            runId: "r-ok",
            runResultDigest: String(repeating: "d", count: 64),
            status: .valid,
            trace: CalculationTrace(moduleId: .m04, mode: .detailed)
        )
        let validBundle = DiagnosticToolDetailView.buildDiagnosticReportBundle(
            section: validSec,
            requestedKind: .final,
            language: .en,
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            catalog: catalog,
            generatedAtISO: "2026-12-31T00:00:00Z"
        )
        let validDoc = try ReportDocumentBuilder.build(from: validBundle)
        XCTAssertEqual(validDoc.header.projectName, "Condenser Fouling Impact")
        XCTAssertEqual(validDoc.reportKind, .final)
        XCTAssertNil(validDoc.header.draftWatermark)

        let blockedSec = ReportSourceSection(
            sectionId: "sec-diag-test-bad",
            moduleId: .m04,
            title: "Condenser Fouling Impact",
            runId: "r-bad",
            runResultDigest: String(repeating: "e", count: 64),
            status: .blocked,
            trace: CalculationTrace(
                moduleId: .m04,
                mode: .detailed,
                blockers: [CalculationWarning(severity: .blocker, code: "INVALID_U", message: "Zero clean U")]
            )
        )
        let blockedBundle = DiagnosticToolDetailView.buildDiagnosticReportBundle(
            section: blockedSec,
            requestedKind: .final,
            language: .ru,
            appVersion: "1.0.0",
            coreVersion: "1.0.0",
            catalog: catalog,
            generatedAtISO: "2026-12-31T00:00:00Z"
        )
        let blockedDoc = try ReportDocumentBuilder.build(from: blockedBundle)
        XCTAssertEqual(blockedDoc.reportKind, .draft)
        XCTAssertNotNil(blockedDoc.header.draftWatermark)
    }

    func testDiversityRoomRowsBuilderHandlesCustomNamesBlankFallbackAndInvalidInput() throws {
        let rows = [
            DiversityRoomRow(name: "Молочка", peakLoadKWText: "18.0"),
            DiversityRoomRow(name: "   ", peakLoadKWText: "12,5")
        ]
        let ruEntries = try DiagnosticToolDetailView.buildDiversityEntries(from: rows, isRU: true)
        XCTAssertEqual(ruEntries.count, 2)
        XCTAssertEqual(ruEntries[0].roomId, "r1")
        XCTAssertEqual(ruEntries[0].roomName, "Молочка")
        XCTAssertEqual(ruEntries[0].peakLoad.value(in: .kilowatt), 18.0, accuracy: 1e-9)
        XCTAssertEqual(ruEntries[1].roomId, "r2")
        XCTAssertEqual(ruEntries[1].roomName, "Камера 2")
        XCTAssertEqual(ruEntries[1].peakLoad.value(in: .kilowatt), 12.5, accuracy: 1e-9)

        let enEntries = try DiagnosticToolDetailView.buildDiversityEntries(from: rows, isRU: false)
        XCTAssertEqual(enEntries[1].roomName, "Room 2")

        XCTAssertThrowsError(
            try DiagnosticToolDetailView.buildDiversityEntries(
                from: [DiversityRoomRow(name: "Bad", peakLoadKWText: "abc")],
                isRU: false
            )
        )
    }

    func testNextDefaultRoomNameAvoidsDuplicatesAfterDeletion() {
        let withGap = [
            DiversityRoomRow(name: "Камера 1", peakLoadKWText: "10.0"),
            DiversityRoomRow(name: "Камера 3", peakLoadKWText: "12.0")
        ]
        XCTAssertEqual(DiagnosticToolDetailView.nextDefaultRoomName(existing: withGap, isRU: true), "Камера 2")
        XCTAssertEqual(DiagnosticToolDetailView.nextDefaultRoomName(existing: withGap, isRU: false), "Room 2")

        let contiguous = [
            DiversityRoomRow(name: "Камера 1", peakLoadKWText: "10.0"),
            DiversityRoomRow(name: "Камера 2", peakLoadKWText: "12.0"),
            DiversityRoomRow(name: "Камера 3", peakLoadKWText: "9.0")
        ]
        XCTAssertEqual(DiagnosticToolDetailView.nextDefaultRoomName(existing: contiguous, isRU: true), "Камера 4")
        XCTAssertEqual(DiagnosticToolDetailView.nextDefaultRoomName(existing: contiguous, isRU: false), "Room 4")

        XCTAssertEqual(DiagnosticToolDetailView.nextDefaultRoomName(existing: [], isRU: true), "Камера 1")
        XCTAssertEqual(DiagnosticToolDetailView.nextDefaultRoomName(existing: [], isRU: false), "Room 1")

        let crossLang = [
            DiversityRoomRow(name: "  камера 1  ", peakLoadKWText: "5.0"),
            DiversityRoomRow(name: "Room 2", peakLoadKWText: "6.0")
        ]
        XCTAssertEqual(DiagnosticToolDetailView.nextDefaultRoomName(existing: crossLang, isRU: true), "Камера 3")
        XCTAssertEqual(DiagnosticToolDetailView.nextDefaultRoomName(existing: crossLang, isRU: false), "Room 3")
    }

    func testMultiSectionDiagnosticReportBundleBuilderPreservesAllSectionsAndBlockedDowngrade() throws {
        let catalog = ReportCatalogIdentity(
            catalogVersion: "v1.0-test",
            catalogSHA256: String(repeating: "a", count: 64),
            channel: "dev"
        )
        let m02Sec = ReportSourceSection(
            sectionId: "sec-wizard-m02",
            moduleId: .m02,
            title: "Cold Room — Heat Load M02",
            runId: "r-m02",
            runResultDigest: String(repeating: "b", count: 64),
            status: .valid,
            trace: CalculationTrace(moduleId: .m02, mode: .fast)
        )
        let m01Sec = ReportSourceSection(
            sectionId: "sec-wizard-m01",
            moduleId: .m01,
            title: "Cold Room — Cycle M01",
            runId: "r-m01",
            runResultDigest: String(repeating: "c", count: 64),
            status: .valid,
            trace: CalculationTrace(moduleId: .m01, mode: .fast)
        )
        let validDoc = try ReportDocumentBuilder.build(
            from: DiagnosticToolDetailView.buildDiagnosticReportBundle(
                sections: [m02Sec, m01Sec],
                reportTitle: "Cold Room Dossier",
                requestedKind: .final,
                language: .en,
                appVersion: "1.0.0",
                coreVersion: "1.0.0",
                catalog: catalog,
                generatedAtISO: "2026-12-31T00:00:00Z"
            )
        )
        XCTAssertEqual(validDoc.reportKind, .final)
        XCTAssertNil(validDoc.header.draftWatermark)
        XCTAssertEqual(validDoc.sections.count, 2)

        let blockedM01 = ReportSourceSection(
            sectionId: "sec-wizard-m01",
            moduleId: .m01,
            title: "Cold Room — Cycle M01",
            runId: "r-m01-bad",
            runResultDigest: String(repeating: "d", count: 64),
            status: .blocked,
            trace: CalculationTrace(
                moduleId: .m01,
                mode: .fast,
                blockers: [CalculationWarning(severity: .blocker, code: "BLOCKED", message: "Bad input")]
            )
        )
        let mixedDoc = try ReportDocumentBuilder.build(
            from: DiagnosticToolDetailView.buildDiagnosticReportBundle(
                sections: [m02Sec, blockedM01],
                reportTitle: "Cold Room Dossier",
                requestedKind: .final,
                language: .ru,
                appVersion: "1.0.0",
                coreVersion: "1.0.0",
                catalog: catalog,
                generatedAtISO: "2026-12-31T00:00:00Z"
            )
        )
        XCTAssertEqual(mixedDoc.reportKind, .draft)
        XCTAssertNotNil(mixedDoc.header.draftWatermark)
    }

    func testCalculationTraceSheetFormatShareTextIncludesStepsAssumptionsSourcesAndBlockers() {
        let traceId = UUID(uuidString: "12345678-1234-1234-1234-1234567890AB")!
        let trace = CalculationTrace(
            traceId: traceId,
            moduleId: .m01,
            mode: .fast,
            thermoBackend: "TabulatedThermoBackend",
            inputs: [TracedInput(key: "t0", label: "Evap temp", valueDisplay: "-10 °C")],
            assumptions: [
                CalculationAssumption(
                    parameter: "eta_is",
                    assumedValueDisplay: "0.70",
                    justification: "Standard fast mode",
                    normativeBasis: "EN 12900"
                )
            ],
            steps: [
                TraceStep(
                    formulaId: "cop-1",
                    description: "Cycle COP",
                    equation: "Q0 / P",
                    resultDisplay: "2.85"
                )
            ],
            warnings: [
                CalculationWarning(severity: .warning, code: "FAST_MODE", message: "Assumptions applied")
            ],
            blockers: [
                CalculationWarning(severity: .blocker, code: "TEST_BLOCK", message: "Check limit")
            ],
            sources: [
                SourceCitation(sourceId: "src-1", documentCode: "EN 12900", sectionOrPage: "§5.2")
            ]
        )

        let en = CalculationTraceSheet.formatShareText(trace: trace, isRU: false)
        XCTAssertTrue(en.contains("Calculation Trace — M01 (fast)"))
        XCTAssertTrue(en.contains("TabulatedThermoBackend"))
        XCTAssertTrue(en.contains("[TEST_BLOCK] Check limit"))
        XCTAssertTrue(en.contains("[FAST_MODE] Assumptions applied"))
        XCTAssertTrue(en.contains("Evap temp: -10 °C"))
        XCTAssertTrue(en.contains("1. Cycle COP | Q0 / P → 2.85"))
        XCTAssertTrue(en.contains("eta_is = 0.70 (EN 12900)"))
        XCTAssertTrue(en.contains("EN 12900 [src-1], §5.2"))
        XCTAssertTrue(en.contains("Trace ID: \(traceId.uuidString)"))

        let ru = CalculationTraceSheet.formatShareText(trace: trace, isRU: true)
        XCTAssertTrue(ru.contains("Трассировка расчёта — M01 (fast)"))
        XCTAssertTrue(ru.contains("Блокировки:"))
        XCTAssertTrue(ru.contains("Предупреждения:"))
        XCTAssertTrue(ru.contains("Исходные данные:"))
        XCTAssertTrue(ru.contains("Шаги расчёта:"))
        XCTAssertTrue(ru.contains("Допущения режима:"))
        XCTAssertTrue(ru.contains("Источники:"))
        XCTAssertTrue(ru.contains("Trace ID: \(traceId.uuidString)"))
    }

    func testPTTableViewFormatLivePointShareTextIncludesGlidePressuresAndSuperheatDiagnosis() {
        let withSH = PTTableView.formatLivePointShareText(
            refrigerant: .R448A,
            bubbleC: -12.4,
            dewC: -6.8,
            glideK: 5.6,
            pAbsBar: 4.12,
            pGaugeBar: 3.11,
            stationLabel: "1.01325 bar(a)",
            shscValueK: 6.5,
            isSuperheat: true,
            diagnosis: "Normal (5–8 K)",
            isRU: false
        )
        XCTAssertTrue(withSH.contains("P/T Field Ruler — R448A"))
        XCTAssertTrue(withSH.contains("Glide ΔT:"))
        XCTAssertTrue(withSH.contains("bar(a)"))
        XCTAssertTrue(withSH.contains("bar(g)"))
        XCTAssertTrue(withSH.contains("Superheat (SH):"))
        XCTAssertTrue(withSH.contains("Normal (5–8 K)"))

        let withoutSHRU = PTTableView.formatLivePointShareText(
            refrigerant: .R134a,
            bubbleC: -5.0,
            dewC: -5.0,
            glideK: 0.0,
            pAbsBar: 2.43,
            pGaugeBar: 1.42,
            stationLabel: "1.01325 bar(a)",
            shscValueK: nil,
            isSuperheat: true,
            diagnosis: nil,
            isRU: true
        )
        XCTAssertTrue(withoutSHRU.contains("Линейка P/T — R134a"))
        XCTAssertFalse(withoutSHRU.contains("Глайд ΔT:"))
        XCTAssertFalse(withoutSHRU.contains("Перегрев (SH):"))
    }

    func testPsychrometricsViewFormatShareTextIncludesAllAirPropertiesAndRisks() throws {
        let output = PsychrometricsOutput(
            dryBulbTemp: try Temperature.celsius(20.0),
            relativeHumidity: try Percentage(percent: 50.0),
            atmosphericReference: try AtmosphericReference.barAbs(1.01325),
            saturationVaporPressure: try AbsolutePressure.bar(0.0234),
            partialVaporPressure: try AbsolutePressure.bar(0.0117),
            dewPointTemp: try Temperature.celsius(9.3),
            wetBulbTemp: try Temperature.celsius(13.8),
            humidityRatio: try DimensionlessRatio(rawRatio: 0.0073),
            specificEnthalpy: try Enthalpy.kJPerKg(38.6),
            moistAirDensity: try Density.kgPerM3(1.199),
            condensationRisk: true,
            frostRisk: false
        )

        let en = PsychrometricsView.formatShareText(
            dryBulbText: "20.0",
            rhText: "50.0",
            output: output,
            stationLabel: "1.01325 bar(a)",
            isRU: false
        )
        XCTAssertTrue(en.contains("Psychrometrics (ASHRAE Ch. 1)"))
        XCTAssertTrue(en.contains("T_db: 20.0 °C | RH: 50.0 %"))
        XCTAssertTrue(en.contains("Dew Point (T_dew):"))
        XCTAssertTrue(en.contains("Wet-Bulb (T_wb):"))
        XCTAssertTrue(en.contains("g/kg_da"))
        XCTAssertTrue(en.contains("kJ/kg_da"))
        XCTAssertTrue(en.contains("kg/m³"))
        XCTAssertTrue(en.contains("Condensation Risk: YES (risk)"))
        XCTAssertTrue(en.contains("Frost / Icing Risk: No"))

        let ru = PsychrometricsView.formatShareText(
            dryBulbText: "20.0",
            rhText: "50.0",
            output: output,
            stationLabel: "1.01325 bar(a)",
            isRU: true
        )
        XCTAssertTrue(ru.contains("Психрометрия (ASHRAE Ch. 1)"))
        XCTAssertTrue(ru.contains("г/кг с.в."))
        XCTAssertTrue(ru.contains("кДж/кг с.в."))
        XCTAssertTrue(ru.contains("Риск конденсации: ДА (риск)"))
        XCTAssertTrue(ru.contains("Риск инея / обмерзания: Нет"))
    }

    func testFieldChecklistDetailViewFormatShareTextIncludesProgressCheckmarksAndBasis() {
        let checklist = FieldChecklistCatalog.commissioning
        let completedIDs: Set<String> = ["comm-1", "comm-3"]
        let engineerHeader = "ХолодСтрой • Иванов И.И."

        let ru = FieldChecklistDetailView.formatShareText(
            checklist: checklist,
            completedIDs: completedIDs,
            engineerHeader: engineerHeader,
            isRU: true
        )
        XCTAssertTrue(ru.contains(checklist.title(isRU: true)))
        XCTAssertTrue(ru.contains("Прогресс: 2 из 8"))
        XCTAssertTrue(ru.contains("Исполнитель: \(engineerHeader)"))
        XCTAssertTrue(ru.contains("[x] 1."))
        XCTAssertTrue(ru.contains("[ ] 2."))
        XCTAssertTrue(ru.contains("[x] 3."))
        XCTAssertTrue(ru.contains("Основа: \(checklist.normativeBasis)"))
        XCTAssertTrue(ru.contains("Refrigeration Toolbox"))

        let en = FieldChecklistDetailView.formatShareText(
            checklist: checklist,
            completedIDs: completedIDs,
            engineerHeader: nil,
            isRU: false
        )
        XCTAssertTrue(en.contains(checklist.title(isRU: false)))
        XCTAssertTrue(en.contains("Progress: 2 of 8"))
        XCTAssertFalse(en.contains("Engineer:"))
        XCTAssertTrue(en.contains("[x] 1."))
        XCTAssertTrue(en.contains("[ ] 2."))
        XCTAssertTrue(en.contains("[x] 3."))
        XCTAssertTrue(en.contains("Basis: \(checklist.normativeBasis)"))
        XCTAssertTrue(en.contains("Refrigeration Toolbox"))
    }

    func testCatalogBrowserViewFormatCompressorShareTextIncludesVerifiedFieldsAndSource() throws {
        let comp = try CompressorRecord(
            compressorId: "bitzer-4ees-6y",
            manufacturer: .bitzer,
            series: "ECOLINE",
            model: "4EES-6Y",
            compressorType: .reciprocatingSemihermetic,
            motorVersion: .m2,
            displacement50Hz: try VolumeFlow(value: 22.7, unit: .cubicMetersPerHour),
            maxLP: try GaugePressure.bar(19.0),
            maxHP: try GaugePressure.bar(28.0),
            oilType: "BSE32",
            oilCharge: try Volume.liter(2.0),
            maxOperatingCurrent: try ElectricCurrent.amperes(14.5),
            sourceId: "bitzer_kp_104_3"
        )

        let en = CatalogBrowserView.formatCompressorShareText(comp, isRU: false)
        XCTAssertTrue(en.contains("BITZER 4EES-6Y (ECOLINE)"))
        XCTAssertTrue(en.contains("22.7 m³/h"))
        XCTAssertTrue(en.contains("14.5 A"))
        XCTAssertTrue(en.contains("BSE32"))
        XCTAssertTrue(en.contains("2.00 L"))
        XCTAssertTrue(en.contains("19 bar(g)"))
        XCTAssertTrue(en.contains("28 bar(g)"))
        XCTAssertTrue(en.contains("bitzer_kp_104_3"))
        XCTAssertFalse(en.contains("60 Hz"))
        XCTAssertFalse(en.contains("Weight:"))

        let ru = CatalogBrowserView.formatCompressorShareText(comp, isRU: true)
        XCTAssertTrue(ru.contains("BITZER 4EES-6Y (ECOLINE)"))
        XCTAssertTrue(ru.contains("22.7 м³/ч"))
        XCTAssertTrue(ru.contains("14.5 А"))
        XCTAssertTrue(ru.contains("BSE32"))
        XCTAssertTrue(ru.contains("2.00 л"))
        XCTAssertTrue(ru.contains("19 бар(и)"))
        XCTAssertTrue(ru.contains("28 бар(и)"))
        XCTAssertTrue(ru.contains("Источник: bitzer_kp_104_3"))
    }

    func testEngineeringFormattingLocalizedErrorCoversUnitReportThermoAndSVGInRUAndEN() throws {
        let unitErr = UnitError.belowAbsoluteZero(kelvin: -5.0)
        let unitRU = EngineeringFormatting.localizedError(unitErr, isRU: true)
        XCTAssertTrue(unitRU.contains("абсолютного нуля"))
        XCTAssertTrue(unitRU.contains("-5,00"))
        XCTAssertEqual(EngineeringFormatting.localizedError(unitErr, isRU: false), unitErr.localizedDescription)

        let reportErr = ReportValidationError.noSections
        XCTAssertTrue(EngineeringFormatting.localizedError(reportErr, isRU: true).contains("RV-04"))
        XCTAssertEqual(EngineeringFormatting.localizedError(reportErr, isRU: false), reportErr.localizedDescription)

        let integrityErr = ReportValidationError.documentIntegrityMismatch(
            expected: "abcdef1234567890",
            actual: "1111222233334444"
        )
        let integrityRU = EngineeringFormatting.localizedError(integrityErr, isRU: true)
        XCTAssertTrue(integrityRU.contains("abcdef123456"))
        XCTAssertTrue(integrityRU.contains("111122223333"))

        let thermoErr = ThermoError.unitError(.nonPositiveAbsolutePressure(pascal: 0))
        XCTAssertTrue(EngineeringFormatting.localizedError(thermoErr, isRU: true).contains("> 0 Па"))

        let ratioErr = ThermoError.invalidCompressionPressureRatio(
            suction: try AbsolutePressure.bar(4.0),
            discharge: try AbsolutePressure.bar(3.0)
        )
        let ratioRU = EngineeringFormatting.localizedError(ratioErr, isRU: true)
        XCTAssertTrue(ratioRU.contains("3,00 бар(а)"))
        XCTAssertTrue(ratioRU.contains("4,00 бар(а)"))

        let svgErr = PHDiagramSVGError.refrigerantMismatch(dome: .R448A, cycle: .R134a)
        let svgRU = EngineeringFormatting.localizedError(svgErr, isRU: true)
        XCTAssertTrue(svgRU.contains("R448A"))
        XCTAssertTrue(svgRU.contains("R134a"))

        let midpointErr = ThermoError.midpointConvergenceFailed(
            targetTemp: try Temperature.celsius(-10.0),
            iterations: 50
        )
        let midpointRU = EngineeringFormatting.localizedError(midpointErr, isRU: true)
        XCTAssertTrue(midpointRU.contains("-10,00 °C"))
        XCTAssertTrue(midpointRU.contains("50 итераций"))

        let transportErr = ThermoError.missingTransportProperty(
            refrigerant: .R448A,
            property: "viscosity",
            detail: "table gap"
        )
        let transportRU = EngineeringFormatting.localizedError(transportErr, isRU: true)
        XCTAssertTrue(transportRU.contains("viscosity"))
        XCTAssertTrue(transportRU.contains("R448A"))
        XCTAssertTrue(transportRU.contains("table gap"))
    }

    func testSymptomDetailViewFormatShareTextIncludesSignatureChecksCausesAndBasis() throws {
        let symptom = try XCTUnwrap(SymptomTroubleshooterView.symptoms.first)
        let firstCheckRU = try XCTUnwrap(symptom.checkFirstRU.first)
        let firstCause = try XCTUnwrap(symptom.causesAndFixes.first)

        let ru = SymptomDetailView.formatShareText(symptom: symptom, isRU: true)
        XCTAssertTrue(ru.contains("[\(symptom.severity.label(isRU: true))]"))
        XCTAssertTrue(ru.contains(symptom.titleRU))
        XCTAssertTrue(ru.contains(symptom.gaugeSignatureRU))
        XCTAssertTrue(ru.contains("Что проверить в первую очередь:"))
        XCTAssertTrue(ru.contains("1. \(firstCheckRU)"))
        XCTAssertTrue(ru.contains("\(firstCause.causeRU) → \(firstCause.actionRU)"))
        XCTAssertTrue(ru.contains(symptom.normativeBasis))
        XCTAssertTrue(ru.contains("Refrigeration Toolbox"))

        let en = SymptomDetailView.formatShareText(symptom: symptom, isRU: false)
        XCTAssertTrue(en.contains("[\(symptom.severity.label(isRU: false))]"))
        XCTAssertTrue(en.contains(symptom.titleEN))
        XCTAssertTrue(en.contains(symptom.gaugeSignatureEN))
        XCTAssertTrue(en.contains("Check First:"))
        XCTAssertTrue(en.contains("\(firstCause.causeEN) → \(firstCause.actionEN)"))
        XCTAssertTrue(en.contains(symptom.normativeBasis))
        XCTAssertTrue(en.contains("Refrigeration Toolbox"))
    }

    func testHandbookArticleDetailViewFormatShareTextIncludesSectionsFormulaAndBasis() throws {
        let article = try XCTUnwrap(EngineeringHandbookContent.articles.first { $0.sections.contains { $0.formula != nil } })
        let firstSection = try XCTUnwrap(article.sections.first)
        let formulaSection = try XCTUnwrap(article.sections.first { $0.formula != nil })
        let formula = try XCTUnwrap(formulaSection.formula)

        let ru = HandbookArticleDetailView.formatShareText(article: article, isRU: true)
        XCTAssertTrue(ru.contains(article.title(isRU: true)))
        XCTAssertTrue(ru.contains(article.subtitle(isRU: true)))
        XCTAssertTrue(ru.contains(firstSection.heading(isRU: true)))
        XCTAssertTrue(ru.contains(firstSection.body(isRU: true)))
        XCTAssertTrue(ru.contains("Формула: \(formula)"))
        XCTAssertTrue(ru.contains(article.normativeBasis))
        XCTAssertTrue(ru.contains("Refrigeration Toolbox"))

        let en = HandbookArticleDetailView.formatShareText(article: article, isRU: false)
        XCTAssertTrue(en.contains(article.title(isRU: false)))
        XCTAssertTrue(en.contains(article.subtitle(isRU: false)))
        XCTAssertTrue(en.contains(firstSection.heading(isRU: false)))
        XCTAssertTrue(en.contains("Formula: \(formula)"))
        XCTAssertTrue(en.contains(article.normativeBasis))
        XCTAssertTrue(en.contains("Refrigeration Toolbox"))
    }

    func testUnitConverterViewFormatShareTextIncludesCategoryInputRowsAndReferenceNote() {
        let ru = UnitConverterView.formatShareText(
            categoryTitle: "Давление",
            inputSummary: "1,000 бар (изб.)",
            rows: [
                (unit: "бар (абс.)", value: "2,0133"),
                (unit: "кПа (абс.)", value: "201,33")
            ],
            referenceNote: "P_атм = 1,01325 бар (абс.)",
            isRU: true
        )
        XCTAssertTrue(ru.contains("Refrigeration Toolbox — Конвертер величин"))
        XCTAssertTrue(ru.contains("Давление: 1,000 бар (изб.)"))
        XCTAssertTrue(ru.contains("P_атм = 1,01325 бар (абс.)"))
        XCTAssertTrue(ru.contains("• бар (абс.): 2,0133"))
        XCTAssertTrue(ru.contains("• кПа (абс.): 201,33"))

        let en = UnitConverterView.formatShareText(
            categoryTitle: "Temp",
            inputSummary: "-18.000 °C",
            rows: [
                (unit: "K", value: "255.15"),
                (unit: "°F", value: "-0.40")
            ],
            referenceNote: nil,
            isRU: false
        )
        XCTAssertTrue(en.contains("Refrigeration Toolbox — Unit Converter"))
        XCTAssertTrue(en.contains("Temp: -18.000 °C"))
        XCTAssertTrue(en.contains("• K: 255.15"))
        XCTAssertTrue(en.contains("• °F: -0.40"))
        XCTAssertFalse(en.contains("P_atm"))
        XCTAssertEqual(
            en,
            """
            Refrigeration Toolbox — Unit Converter
            Temp: -18.000 °C

            • K: 255.15
            • °F: -0.40
            """
        )
    }

    func testRetrofitComparisonPresetsAndShareTextRespectBlockedZeroNumberGuard() throws {
        let presets = RetrofitComparisonView.quickPresets
        XCTAssertEqual(presets.count, 4)
        XCTAssertEqual(Set(presets.map(\.id)).count, 4)
        for preset in presets {
            XCTAssertNotEqual(preset.currentRefrigerant, preset.targetRefrigerant)
        }

        let blocker = CalculationWarning(severity: .blocker, code: "TEST_BLOCK", message: "Blocked")
        let blocked = CalculationResult<M08Output>(
            output: nil,
            status: .blocked,
            warnings: [],
            blockers: [blocker],
            trace: CalculationTrace(
                moduleId: .m08,
                mode: .fast,
                blockers: [blocker]
            )
        )
        XCTAssertNil(
            RetrofitComparisonView.formatShareText(
                result: blocked,
                pressureScale: .absoluteBar,
                atmosphericReference: .standardSeaLevel,
                language: .ru,
                isRU: true
            )
        )

        let vm = RetrofitComparisonViewModel()
        vm.applyPreset(presets[1])
        XCTAssertEqual(vm.currentRefrigerant, .R404A)
        XCTAssertEqual(vm.targetRefrigerant, .R449A)
        XCTAssertEqual(vm.evapTempText, "-35.0")
        XCTAssertNil(vm.result)
        XCTAssertNil(vm.errorMessage)
    }

    func testScenarioComparisonPresetsAndQuickSummaryRespectBlockedGuard() {
        let presets = ScenarioComparisonView.quickPresets
        XCTAssertEqual(presets.count, 3)
        XCTAssertEqual(Set(presets.map(\.id)).count, 3)
        for preset in presets {
            XCTAssertNotEqual(preset.baselineRefrigerant, preset.alt1Refrigerant)
            XCTAssertNotEqual(preset.baselineRefrigerant, preset.alt2Refrigerant)
            XCTAssertNotEqual(preset.alt1Refrigerant, preset.alt2Refrigerant)
        }

        let vm = ScenarioComparisonViewModel()
        vm.applyPreset(presets[1])
        XCTAssertEqual(vm.baselineRefrigerant, .R404A)
        XCTAssertEqual(vm.alt1Refrigerant, .R449A)
        XCTAssertEqual(vm.alt2Refrigerant, .R717)
        XCTAssertTrue(vm.alt1Enabled)
        XCTAssertTrue(vm.alt2Enabled)
        XCTAssertEqual(vm.evapTempText, "-35.0")
        XCTAssertNil(vm.comparisonResult)
        XCTAssertNil(vm.baselineSnapshot)
        XCTAssertTrue(vm.scenarioBlockers.isEmpty)
        XCTAssertNil(vm.errorMessage)

        let blocker = CalculationWarning(severity: .blocker, code: "TEST_BLOCK", message: "Blocked")
        let blocked = CalculationResult<PlantScenarioComparisonOutput>(
            output: nil,
            status: .blocked,
            warnings: [],
            blockers: [blocker],
            trace: CalculationTrace(moduleId: .m10, mode: .detailed, blockers: [blocker])
        )
        XCTAssertNil(
            ScenarioComparisonView.formatQuickSummaryText(
                result: blocked,
                baselineSnapshot: nil,
                language: .ru,
                isRU: true
            )
        )
    }

    func testDiagnosticsHubPinnedToolsToggleAndPersistenceRoundTrip() throws {
        let suiteName = "rt_test_pinned_tools_\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var pinned: Set<String> = []
        pinned = EngineeringDiagnosticsHubView.togglePinned(toolId: "sh-sc-advisor", in: pinned)
        pinned = EngineeringDiagnosticsHubView.togglePinned(toolId: "oil-return-checker", in: pinned)
        pinned = EngineeringDiagnosticsHubView.togglePinned(toolId: "nonexistent-tool", in: pinned)
        XCTAssertEqual(pinned, Set(["sh-sc-advisor", "oil-return-checker"]))

        EngineeringDiagnosticsHubView.savePinnedToolIDs(pinned, defaults: defaults)
        XCTAssertEqual(EngineeringDiagnosticsHubView.loadPinnedToolIDs(defaults: defaults), pinned)

        // Inject an unknown ID into storage and verify load filters it out.
        defaults.set(["sh-sc-advisor", "stale-removed-tool"], forKey: EngineeringDiagnosticsHubView.pinnedToolsDefaultsKey)
        XCTAssertEqual(EngineeringDiagnosticsHubView.loadPinnedToolIDs(defaults: defaults), Set(["sh-sc-advisor"]))

        pinned = EngineeringDiagnosticsHubView.togglePinned(toolId: "sh-sc-advisor", in: pinned)
        XCTAssertEqual(pinned, Set(["oil-return-checker"]))
    }

    func testChartAccessibilitySummariesUseDeterministicRUAndENNumberFormatting() {
        let envRU = OperatingEnvelopeChartView.formatAccessibilitySummary(
            evapTempC: -10.5,
            condTempC: 42.3,
            referenceLabel: "Пар (dew)",
            zoneCount: 3,
            isRU: true
        )
        XCTAssertEqual(envRU, "t₀ -10,5 °C (Пар (dew)), tc 42,3 °C, перепад 52,8 K, зон: 3")

        let envEN = OperatingEnvelopeChartView.formatAccessibilitySummary(
            evapTempC: -10.5,
            condTempC: 42.3,
            referenceLabel: "Dew",
            zoneCount: 3,
            isRU: false
        )
        XCTAssertEqual(envEN, "t₀ -10.5 °C (Dew), tc 42.3 °C, lift 52.8 K, zones: 3")

        let seasonalRU = SeasonalEnergyChartView.formatAccessibilitySummary(
            binCount: 12,
            totalKWh: 4820.5,
            outOfBoundsCount: 0,
            isRU: true
        )
        XCTAssertEqual(seasonalRU, "12 бинов, суммарно 4820,5 кВт·ч")
        XCTAssertFalse(seasonalRU.contains("вне конверта"))

        let seasonalEN = SeasonalEnergyChartView.formatAccessibilitySummary(
            binCount: 12,
            totalKWh: 4820.5,
            outOfBoundsCount: 2,
            isRU: false
        )
        XCTAssertEqual(seasonalEN, "12 bins, total 4820.5 kWh, out of envelope: 2")
    }

    func testPHDiagramAccessibilitySummaryUsesDeterministicRUAndENFormatting() {
        let points = [
            (id: "1", enthalpyKJPerKg: 395.4, pressureAbsBar: 3.45),
            (id: "2", enthalpyKJPerKg: 438.2, pressureAbsBar: 18.20)
        ]
        XCTAssertEqual(
            PHDiagramChartView.formatAccessibilitySummary(points: points, isRU: true),
            "1: 395,4 кДж/кг, 3,45 бар(а); 2: 438,2 кДж/кг, 18,20 бар(а)"
        )
        XCTAssertEqual(
            PHDiagramChartView.formatAccessibilitySummary(points: points, isRU: false),
            "1: 395.4 kJ/kg, 3.45 bar(a); 2: 438.2 kJ/kg, 18.20 bar(a)"
        )
    }

    func testColdRoomWizardAirCoolerGuidanceUsesDeterministicRUAndENFormatting() {
        let chillRU = ColdRoomToCompressorWizardView.airCoolerGuidance(roomTempC: 4.0, t0C: -4.0, isRU: true)
        XCTAssertTrue(chillRU.contains("ΔT₁ ≈ 8 К"))
        XCTAssertTrue(chillRU.contains("4 мм"))

        let chillEN = ColdRoomToCompressorWizardView.airCoolerGuidance(roomTempC: 4.0, t0C: -4.0, isRU: false)
        XCTAssertTrue(chillEN.contains("ΔT₁ ≈ 8 K"))
        XCTAssertTrue(chillEN.contains("4 mm"))

        let freezeRU = ColdRoomToCompressorWizardView.airCoolerGuidance(roomTempC: -18.0, t0C: -26.0, isRU: true)
        XCTAssertTrue(freezeRU.contains("ΔT₁ ≈ 8 К"))
        XCTAssertTrue(freezeRU.contains("7–10 мм"))

        let freezeEN = ColdRoomToCompressorWizardView.airCoolerGuidance(roomTempC: -18.0, t0C: -26.0, isRU: false)
        XCTAssertTrue(freezeEN.contains("ΔT₁ ≈ 8 K"))
        XCTAssertTrue(freezeEN.contains("7–10 mm"))
    }

    func testPTTableViewModelFilteredRowsMatchesCommaAndDotDecimalQueries() throws {
        let pAbs = try AbsolutePressure.bar(3.45)
        let row = M11SaturationPoint(
            pressureAbs: pAbs,
            pressureGauge: pAbs.gauge(relativeTo: .standardSeaLevel),
            bubbleTemp: try Temperature.celsius(-10.2),
            dewTemp: try Temperature.celsius(-5.4),
            midpointTemp: try Temperature.celsius(-7.8),
            glide: try TemperatureDelta.kelvinDelta(4.8)
        )
        let vm = PTTableViewModel()
        vm.filterText = "3,45"
        XCTAssertEqual(vm.filteredRows(from: [row]).count, 1)

        vm.filterText = "3.45"
        XCTAssertEqual(vm.filteredRows(from: [row]).count, 1)

        vm.filterText = "-10,2"
        XCTAssertEqual(vm.filteredRows(from: [row]).count, 1)

        vm.filterText = "9.99"
        XCTAssertEqual(vm.filteredRows(from: [row]).count, 0)
    }

    func testBarometerErrorOutOfPhysicalRangeUsesDeterministicRUAndENFormatting() {
        let ru = BarometerError.outOfPhysicalRange(1.2345).localizedDescription(isRU: true)
        XCTAssertTrue(ru.contains("1,2345 бар (абс.)"))
        let en = BarometerError.outOfPhysicalRange(1.2345).localizedDescription(isRU: false)
        XCTAssertTrue(en.contains("1.2345 bar(a)"))
    }

    func testEngineeringFormattingElectricCurrentUsesLocalizedUnit() throws {
        let current = try ElectricCurrent.amperes(14.5)
        XCTAssertEqual(EngineeringFormatting.electricCurrent(current, language: .ru), "14,50 А")
        XCTAssertEqual(EngineeringFormatting.electricCurrent(current, language: .en), "14.50 A")
    }

    @MainActor
    func testRetrofitViewModelMatchesPresetChecksAllPresetFields() {
        let preset = RetrofitComparisonView.quickPresets[0]
        let vm = RetrofitComparisonViewModel()
        vm.applyPreset(preset)
        XCTAssertTrue(vm.matchesPreset(preset))
        vm.superheatText = "12.0"
        XCTAssertFalse(vm.matchesPreset(preset))
    }

    @MainActor
    func testScenarioViewModelMatchesPresetChecksAllPresetFields() {
        let preset = ScenarioComparisonView.quickPresets[0]
        let vm = ScenarioComparisonViewModel()
        vm.applyPreset(preset)
        XCTAssertTrue(vm.matchesPreset(preset))
        vm.alt1Enabled = false
        XCTAssertFalse(vm.matchesPreset(preset))
    }

    func testEngineeringFormattingCoversAllTypedQuantitiesInRUAndEN() throws {
        let p = Pressure.absolute(try AbsolutePressure.bar(5.01325))
        XCTAssertEqual(
            EngineeringFormatting.pressure(p, preferredScale: .absoluteBar, atmosphericReference: .standardSeaLevel, language: .ru),
            "5,013 бар(а)"
        )
        XCTAssertEqual(
            EngineeringFormatting.pressure(p, preferredScale: .absoluteBar, atmosphericReference: .standardSeaLevel, language: .en),
            "5.013 bar(a)"
        )
        XCTAssertEqual(
            EngineeringFormatting.pressure(p, preferredScale: .gaugeBar, atmosphericReference: .standardSeaLevel, language: .ru),
            "4,000 бар(и)"
        )
        XCTAssertEqual(
            EngineeringFormatting.pressure(p, preferredScale: .gaugeBar, atmosphericReference: .standardSeaLevel, language: .en),
            "4.000 bar(g)"
        )
        XCTAssertEqual(EngineeringFormatting.pressureAbsolute(p.asAbsolute, language: .ru), "5,013 бар(а)")
        XCTAssertEqual(EngineeringFormatting.pressureAbsolute(p.asAbsolute, language: .en), "5.013 bar(a)")
        XCTAssertEqual(
            EngineeringFormatting.pressureGauge(p.asGauge(relativeTo: .standardSeaLevel), language: .ru),
            "4,000 бар(и)"
        )
        XCTAssertEqual(
            EngineeringFormatting.pressureGauge(p.asGauge(relativeTo: .standardSeaLevel), language: .en),
            "4.000 bar(g)"
        )

        let t = try Temperature.celsius(-10.5)
        XCTAssertEqual(EngineeringFormatting.temperature(t, unit: .celsius, language: .ru), "-10,50 °C")
        XCTAssertEqual(EngineeringFormatting.temperature(t, unit: .celsius, language: .en), "-10.50 °C")
        XCTAssertEqual(EngineeringFormatting.temperature(t, unit: .kelvin, language: .ru), "262,65 K")
        XCTAssertEqual(EngineeringFormatting.temperature(t, unit: .kelvin, language: .en), "262.65 K")
        XCTAssertEqual(EngineeringFormatting.temperature(t, unit: .fahrenheit, language: .ru), "13,10 °F")
        XCTAssertEqual(EngineeringFormatting.temperature(t, unit: .fahrenheit, language: .en), "13.10 °F")

        let dt = try TemperatureDelta.kelvinDelta(7.25)
        XCTAssertEqual(EngineeringFormatting.temperatureDelta(dt, language: .ru), "7,25 ΔK")
        XCTAssertEqual(EngineeringFormatting.temperatureDelta(dt, language: .en), "7.25 ΔK")

        let qTh = try ThermalPower.kW(12.345)
        XCTAssertEqual(EngineeringFormatting.thermalPower(qTh, language: .ru), "12,345 кВт (тепл.)")
        XCTAssertEqual(EngineeringFormatting.thermalPower(qTh, language: .en), "12.345 kW (th)")

        let pMech = try MechanicalPower.kW(4.567)
        XCTAssertEqual(EngineeringFormatting.mechanicalPower(pMech, language: .ru), "4,567 кВт (вал)")
        XCTAssertEqual(EngineeringFormatting.mechanicalPower(pMech, language: .en), "4.567 kW (mech)")

        let pEl = try ElectricalPower.kW(5.123)
        XCTAssertEqual(EngineeringFormatting.electricalPower(pEl, language: .ru), "5,123 кВт (эл.)")
        XCTAssertEqual(EngineeringFormatting.electricalPower(pEl, language: .en), "5.123 kW (el)")

        let mDot = try MassFlow.kgPerHour(123.45)
        XCTAssertEqual(EngineeringFormatting.massFlow(mDot, language: .ru), "123,45 кг/ч")
        XCTAssertEqual(EngineeringFormatting.massFlow(mDot, language: .en), "123.45 kg/h")

        let vDot = try VolumeFlow.m3PerHour(18.75)
        XCTAssertEqual(EngineeringFormatting.volumeFlow(vDot, language: .ru), "18,75 м³/ч")
        XCTAssertEqual(EngineeringFormatting.volumeFlow(vDot, language: .en), "18.75 m³/h")

        let angle = try Angle.degrees(15.5)
        XCTAssertEqual(EngineeringFormatting.angle(angle, language: .ru), "15,5 °")
        XCTAssertEqual(EngineeringFormatting.angle(angle, language: .en), "15.5 °")

        let cop = try COP(rawValue: 2.845)
        XCTAssertEqual(EngineeringFormatting.cop(cop, language: .ru), "2,845")
        XCTAssertEqual(EngineeringFormatting.cop(cop, language: .en), "2.845")

        let pct = try Percentage(percent: 62.5)
        XCTAssertEqual(EngineeringFormatting.percentage(pct, language: .ru), "62,5 %")
        XCTAssertEqual(EngineeringFormatting.percentage(pct, language: .en), "62.5 %")
    }

    func testEngineeringFormattingLocalizedErrorCoversUnitAndReportErrorsInRUAndEN() {
        let absErr = UnitError.nonPositiveAbsolutePressure(pascal: -5.0)
        let absRU = EngineeringFormatting.localizedError(absErr, isRU: true)
        XCTAssertTrue(absRU.contains("Абсолютное давление"))
        XCTAssertTrue(absRU.contains("-5,0 Па (абс.)"))
        XCTAssertEqual(
            EngineeringFormatting.localizedError(absErr, isRU: false),
            absErr.localizedDescription
        )

        let tempErr = UnitError.belowAbsoluteZero(kelvin: -1.0)
        let tempRU = EngineeringFormatting.localizedError(tempErr, isRU: true)
        XCTAssertTrue(tempRU.contains("Температура ниже абсолютного нуля"))
        XCTAssertTrue(tempRU.contains("-1,00 K"))

        let reportRU = EngineeringFormatting.localizedError(ReportValidationError.noSections, isRU: true)
        XCTAssertTrue(reportRU.contains("RV-04"))

        let svgRU = EngineeringFormatting.localizedError(PHDiagramSVGError.emptyDomeCurve, isRU: true)
        XCTAssertTrue(svgRU.contains("lg p–h"))
    }

    func testPTTableViewFormatLiveReadoutFormatsRUAndENWithOptionalSHSC() {
        let ru = PTTableView.formatLiveReadout(
            refrigerant: .R448A,
            pGaugeBar: 3.45,
            pAbsBar: 4.46,
            bubbleC: -10.2,
            dewC: -5.4,
            glideK: 4.8,
            shscDeltaK: 7.5,
            isSuperheat: true,
            isRU: true
        )
        XCTAssertTrue(ru.contains("R448A • 3,45 бар(и) / 4,46 бар(а)"))
        XCTAssertTrue(ru.contains("Кипение (bubble): -10,2 °C • Роса (dew): -5,4 °C • Глайд: 4,80 К"))
        XCTAssertTrue(ru.contains("Перегрев (SH): 7,5 К"))

        let en = PTTableView.formatLiveReadout(
            refrigerant: .R448A,
            pGaugeBar: 3.45,
            pAbsBar: 4.46,
            bubbleC: -10.2,
            dewC: -5.4,
            glideK: 4.8,
            shscDeltaK: 3.2,
            isSuperheat: false,
            isRU: false
        )
        XCTAssertTrue(en.contains("R448A • 3.45 bar(g) / 4.46 bar(a)"))
        XCTAssertTrue(en.contains("Bubble: -10.2 °C • Dew: -5.4 °C • Glide: 4.80 K"))
        XCTAssertTrue(en.contains("Subcooling (SC): 3.2 K"))

        let noSHSC = PTTableView.formatLiveReadout(
            refrigerant: .R134a,
            pGaugeBar: 2.0,
            pAbsBar: 3.01,
            bubbleC: 0.5,
            dewC: 0.5,
            glideK: 0.0,
            shscDeltaK: nil,
            isSuperheat: true,
            isRU: false
        )
        XCTAssertEqual(noSHSC.split(separator: "\n").count, 2)
    }

    func testModuleWorkspaceFormatSwitchgearSummaryIncludesSelectedPartNumbers() {
        let msp = M13ElectricalApparatusCatalog.siemensMSPs[0]
        let cont = M13ElectricalApparatusCatalog.siemensContactors[0]
        let r1 = M13ElectricalApparatusCatalog.siemensRCBOs1PN[0]
        let rec = M13BrandSwitchgearRecommendation(
            brand: .siemens,
            motorStarterProtector: msp,
            mspRecommendedSetting: nil,
            contactor: cont,
            contactorCount: 2,
            rcbo1PN: r1,
            rcbo3PN: nil
        )

        let ru = ModuleWorkspaceView.formatSwitchgearSummary(rec: rec, isRU: true)
        XCTAssertTrue(ru.contains("Siemens SIRIUS / SENTRON"))
        XCTAssertTrue(ru.contains("MSP: \(msp.orderNumber) (\(msp.frameSize))"))
        XCTAssertTrue(ru.contains("Контактор: \(cont.orderNumber) × 2"))
        XCTAssertTrue(ru.contains("RCBO 1P+N: \(r1.typeDesignation) (\(r1.orderNumber))"))

        let en = ModuleWorkspaceView.formatSwitchgearSummary(rec: rec, isRU: false)
        XCTAssertTrue(en.contains("Contactor: \(cont.orderNumber) × 2"))
    }
}
#endif
