import CalculationCore
import CoreGraphics
import CoreUnits
import Foundation
import PDFKit
import ReportEngine
import UIKit

/// Native iOS PDF renderer for canonical `EngineeringReportDocument` (`ReportEngine`).
///
/// Enforces `RV-05` & `RV-07`:
/// - `.draft` documents ALWAYS render a prominent diagonal + header watermark.
/// - Never alters or omits assumptions, diagnostics, formula traces, or `sourcesRegister`.
public enum PDFReportRenderer {
    public struct PageLayout: Sendable {
        public let pageSize: CGSize
        public let margin: CGFloat

        /// Standard A4 portrait in PDF points (72 dpi).
        public static let a4 = PageLayout(pageSize: CGSize(width: 595.2, height: 841.8), margin: 42.0)

        public var contentWidth: CGFloat { pageSize.width - margin * 2.0 }
        public var maxY: CGFloat { pageSize.height - margin - 24.0 }
    }

    public static func renderPDFData(
        _ document: EngineeringReportDocument,
        organizationHeader: String? = nil,
        layout: PageLayout = .a4
    ) -> Data {
        let bounds = CGRect(origin: .zero, size: layout.pageSize)
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: document.header.projectName,
            kCGPDFContextCreator as String: "Refrigeration Toolbox Core \(document.header.coreVersion)",
            kCGPDFContextSubject as String: "Engineering Report (\(document.reportKind.rawValue.uppercased())) SHA-256: \(document.integrity.documentSHA256)"
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: bounds, format: format)
        let isRU = document.language == .ru

        return renderer.pdfData { context in
            var pageNumber = 0
            var cursorY: CGFloat = layout.margin

            func beginNewPage() {
                context.beginPage()
                pageNumber += 1
                cursorY = layout.margin

                if document.reportKind == .draft {
                    let watermarkText = document.header.draftWatermark
                        ?? (isRU ? "ЧЕРНОВИК — не для согласования" : "DRAFT — NOT FOR APPROVAL")
                    drawDraftWatermark(watermarkText, in: bounds, cgContext: context.cgContext)
                }

                drawFooter(
                    pageNumber: pageNumber,
                    document: document,
                    layout: layout,
                    cgContext: context.cgContext
                )
            }

            func ensureSpace(_ heightNeeded: CGFloat) {
                if cursorY + heightNeeded > layout.maxY {
                    beginNewPage()
                }
            }

            func drawLine(_ text: String, font: UIFont, color: UIColor = .label, indent: CGFloat = 0, spacingAfter: CGFloat = 4) {
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineBreakMode = .byWordWrapping
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color,
                    .paragraphStyle: paragraph
                ]
                let availableWidth = layout.contentWidth - indent
                let bounding = (text as NSString).boundingRect(
                    with: CGSize(width: availableWidth, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attrs,
                    context: nil
                )
                let needed = ceil(bounding.height) + spacingAfter
                ensureSpace(needed)

                let rect = CGRect(
                    x: layout.margin + indent,
                    y: cursorY,
                    width: availableWidth,
                    height: ceil(bounding.height)
                )
                (text as NSString).draw(in: rect, withAttributes: attrs)
                cursorY += needed
            }

            func drawDivider() {
                ensureSpace(10)
                let cg = context.cgContext
                cg.saveGState()
                cg.setStrokeColor(UIColor.separator.cgColor)
                cg.setLineWidth(0.75)
                cg.move(to: CGPoint(x: layout.margin, y: cursorY + 3))
                cg.addLine(to: CGPoint(x: layout.pageSize.width - layout.margin, y: cursorY + 3))
                cg.strokePath()
                cg.restoreGState()
                cursorY += 10
            }

            beginNewPage()

            // Header Block
            if let org = organizationHeader, !org.isEmpty, document.reportKind == .final {
                drawLine(org, font: .systemFont(ofSize: 10, weight: .semibold), color: .secondaryLabel, spacingAfter: 4)
            }

            let titlePrefix = isRU ? "REFRIGERATION TOOLBOX — ИНЖЕНЕРНЫЙ ОТЧЁТ" : "REFRIGERATION TOOLBOX — ENGINEERING REPORT"
            drawLine(titlePrefix, font: .systemFont(ofSize: 11, weight: .bold), color: UIColor(red: 0.06, green: 0.16, blue: 0.26, alpha: 1.0), spacingAfter: 2)
            drawLine(document.header.projectName, font: .systemFont(ofSize: 18, weight: .bold), spacingAfter: 6)

            if document.reportKind == .draft, let wm = document.header.draftWatermark {
                drawLine("[\(wm)]", font: .systemFont(ofSize: 11, weight: .bold), color: .systemOrange, spacingAfter: 6)
            }

            let metaLine1 = "\(isRU ? "Тип" : "Kind"): \(document.reportKind.rawValue.uppercased())  |  \(isRU ? "Дата (UTC)" : "Generated (UTC)"): \(document.header.generatedAtISO)  |  Core: \(document.header.coreVersion)"
            drawLine(metaLine1, font: .systemFont(ofSize: 9, weight: .regular), color: .secondaryLabel, spacingAfter: 2)

            if let cat = document.header.catalog {
                let catLine = "\(isRU ? "Каталог" : "Catalog"): \(cat.catalogVersion) (\(cat.channel))  |  SHA-256: \(cat.catalogSHA256)"
                drawLine(catLine, font: .systemFont(ofSize: 8.5, weight: .regular), color: .secondaryLabel, spacingAfter: 2)
            }
            drawLine("Document SHA-256: \(document.integrity.documentSHA256)", font: .monospacedSystemFont(ofSize: 8, weight: .regular), color: .secondaryLabel, spacingAfter: 6)
            drawDivider()

            // Sections
            for section in document.sections {
                ensureSpace(32)
                drawLine("\(section.sectionId): \(section.title)", font: .systemFont(ofSize: 13.5, weight: .bold), color: UIColor(red: 0.06, green: 0.16, blue: 0.26, alpha: 1.0), spacingAfter: 4)
                if let runId = section.runId, let digest = section.runResultDigest {
                    drawLine("RunID: \(runId) | Digest: \(digest)", font: .monospacedSystemFont(ofSize: 7.5, weight: .regular), color: .secondaryLabel, spacingAfter: 4)
                }

                for block in section.blocks {
                    switch block {
                    case .inputs(let rows):
                        drawLine(isRU ? "Исходные данные:" : "Inputs:", font: .systemFont(ofSize: 10.5, weight: .semibold), spacingAfter: 2)
                        for row in rows {
                            drawLine("• \(row.label): \(row.renderedValue(language: document.language))", font: .systemFont(ofSize: 9.5, weight: .regular), indent: 10, spacingAfter: 2)
                        }
                    case .assumptions(let assumptions):
                        drawLine(isRU ? "Допущения Быстрого режима:" : "Fast Mode Assumptions:", font: .systemFont(ofSize: 10.5, weight: .semibold), color: .systemOrange, spacingAfter: 2)
                        for item in assumptions {
                            drawLine("• \(item.parameter) = \(item.assumedValueDisplay) — \(item.justification) [\(item.normativeBasis)]", font: .systemFont(ofSize: 9, weight: .regular), indent: 10, spacingAfter: 2)
                        }
                    case .formulaSteps(let steps):
                        drawLine(isRU ? "Расчётные формулы:" : "Formula Steps:", font: .systemFont(ofSize: 10.5, weight: .semibold), spacingAfter: 2)
                        for st in steps {
                            drawLine("[\(st.formulaId)] \(st.description): \(st.equation) → \(st.resultDisplay)", font: .monospacedSystemFont(ofSize: 8.5, weight: .regular), indent: 10, spacingAfter: 2)
                        }
                    case .statePoints(let points):
                        drawLine(isRU ? "Точки цикла:" : "Cycle State Points:", font: .systemFont(ofSize: 10.5, weight: .semibold), spacingAfter: 2)
                        for pt in points {
                            let pAbs = String(format: "%.3f", pt.pressureAbs.value(in: .bar))
                            let pG = String(format: "%.3f", pt.pressureGauge.value(in: .bar))
                            let tC = String(format: "%.2f", pt.temperature.value(in: .celsius))
                            let hK = String(format: "%.2f", pt.enthalpy.value(in: .kilojoulePerKg))
                            drawLine("\(pt.pointId) (\(pt.description)): P=\(pAbs) bar(a) / \(pG) bar(g), T=\(tC) °C, h=\(hK) kJ/kg", font: .monospacedSystemFont(ofSize: 8.5, weight: .regular), indent: 10, spacingAfter: 2)
                        }
                    case .results(let rows):
                        drawLine(isRU ? "Результаты:" : "Results:", font: .systemFont(ofSize: 10.5, weight: .semibold), spacingAfter: 2)
                        for row in rows {
                            drawLine("• \(row.label): \(row.renderedValue(language: document.language))", font: .systemFont(ofSize: 9.5, weight: .medium), indent: 10, spacingAfter: 2)
                        }
                    case .diagnostics(let diags):
                        drawLine(isRU ? "Диагностика и предупреждения:" : "Diagnostics:", font: .systemFont(ofSize: 10.5, weight: .semibold), spacingAfter: 2)
                        for diag in diags {
                            let color: UIColor = diag.severity == .blocker ? .systemRed : (diag.severity == .warning ? .systemOrange : .secondaryLabel)
                            drawLine("[\(diag.severity.rawValue.uppercased()) / \(diag.code)] \(diag.message)", font: .systemFont(ofSize: 9, weight: .semibold), color: color, indent: 10, spacingAfter: 2)
                        }
                    case .lineage(let rows):
                        drawLine(isRU ? "Связи проекта:" : "Project Lineage:", font: .systemFont(ofSize: 10.5, weight: .semibold), spacingAfter: 2)
                        for row in rows {
                            drawLine("• \(row.upstreamPort) (\(row.upstreamRunId)) → \(row.downstreamPort): \(row.valueDisplay)", font: .systemFont(ofSize: 9, weight: .regular), indent: 10, spacingAfter: 2)
                        }
                    case .chart(let chart):
                        drawLine("[Chart: \(chart.title) — \(chart.points.count) points]", font: .systemFont(ofSize: 9, weight: .italic), color: .secondaryLabel, indent: 10, spacingAfter: 3)
                    case .missingSection(let moduleId, let reason):
                        drawLine("[\(moduleId.rawValue) \(isRU ? "ПРОПУЩЕН" : "OMITTED")]: \(reason)", font: .systemFont(ofSize: 9, weight: .italic), color: .secondaryLabel, indent: 10, spacingAfter: 3)
                    }
                }
                drawDivider()
            }

            // Bill of Materials
            if !document.billOfMaterials.isEmpty {
                ensureSpace(30)
                drawLine(isRU ? "СПЕЦИФИКАЦИЯ ОБОРУДОВАНИЯ (BOM)" : "BILL OF MATERIALS (BOM)", font: .systemFont(ofSize: 13, weight: .bold), color: UIColor(red: 0.06, green: 0.16, blue: 0.26, alpha: 1.0), spacingAfter: 4)
                for item in document.billOfMaterials {
                    drawLine("#\(item.lineNumber) [\(item.moduleId.rawValue)] \(item.name) | \(item.manufacturerOrStandard) | \(item.modelOrSizingSpec) | \(item.quantity.displayString)", font: .systemFont(ofSize: 9, weight: .regular), indent: 8, spacingAfter: 2)
                }
                drawDivider()
            }

            // Sources Register (RV-03 / RV-07)
            ensureSpace(30)
            drawLine(isRU ? "РЕЕСТР ИСТОЧНИКОВ" : "SOURCES REGISTER", font: .systemFont(ofSize: 13, weight: .bold), color: UIColor(red: 0.06, green: 0.16, blue: 0.26, alpha: 1.0), spacingAfter: 4)
            for src in document.sourcesRegister {
                let shaText = src.citation.sha256.map { " | SHA: \($0)" } ?? ""
                drawLine("• \(src.citation.sourceId): \(src.citation.documentCode) [\(src.verificationStatus)]\(shaText)", font: .systemFont(ofSize: 8.5, weight: .regular), indent: 8, spacingAfter: 2)
            }
        }
    }

    public static func pdfDocument(
        from document: EngineeringReportDocument,
        organizationHeader: String? = nil
    ) -> PDFDocument? {
        let data = renderPDFData(document, organizationHeader: organizationHeader)
        return PDFDocument(data: data)
    }

    // MARK: - Private Drawing Helpers

    private static func drawDraftWatermark(_ text: String, in bounds: CGRect, cgContext: CGContext) {
        cgContext.saveGState()
        cgContext.translateBy(x: bounds.midX, y: bounds.midY)
        cgContext.rotate(by: -.pi / 5.0)

        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 34, weight: .heavy),
            .foregroundColor: UIColor.systemRed.withAlphaComponent(0.11)
        ]
        let nsText = text as NSString
        let size = nsText.size(withAttributes: attrs)
        let rect = CGRect(x: -size.width / 2.0, y: -size.height / 2.0, width: min(size.width, bounds.width * 1.1), height: size.height)
        nsText.draw(in: rect, withAttributes: attrs)
        cgContext.restoreGState()
    }

    private static func drawFooter(
        pageNumber: Int,
        document: EngineeringReportDocument,
        layout: PageLayout,
        cgContext: CGContext
    ) {
        let footerAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 7.5, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel
        ]
        let shortSHA = String(document.integrity.documentSHA256.prefix(16))
        let left = "Refrigeration Toolbox | \(document.reportKind.rawValue.uppercased()) | SHA-256: \(shortSHA)..."
        let right = document.language == .ru ? "Стр. \(pageNumber)" : "Page \(pageNumber)"

        let y = layout.pageSize.height - layout.margin + 4
        (left as NSString).draw(at: CGPoint(x: layout.margin, y: y), withAttributes: footerAttrs)
        let rightSize = (right as NSString).size(withAttributes: footerAttrs)
        (right as NSString).draw(at: CGPoint(x: layout.pageSize.width - layout.margin - rightSize.width, y: y), withAttributes: footerAttrs)
    }
}
