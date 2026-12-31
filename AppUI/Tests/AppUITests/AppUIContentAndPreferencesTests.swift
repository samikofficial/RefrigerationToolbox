#if canImport(SwiftUI) && canImport(XCTest)
import CoreUnits
import Foundation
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
}
#endif
