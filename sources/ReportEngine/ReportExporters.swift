import CalculationCore
import CanonicalCoding
import CoreUnits
import Foundation

// MARK: - Canonical JSON Exporter

public enum CanonicalJSONReportExporter {
    public static func export(_ document: EngineeringReportDocument, pretty: Bool = false) throws -> Data {
        try CanonicalJSON.encode(document, pretty: pretty)
    }
}

// MARK: - CSV BOM Exporter (.rfc4180 and .excelRU)

public enum CSVDialect: String, Sendable, Hashable, Codable {
    case rfc4180
    case excelRU
}

public enum CSVBOMExporter {
    public static func export(items: [M10BOMItem], dialect: CSVDialect) -> Data {
        let sep = dialect == .excelRU ? ";" : ","
        var lines: [String] = []
        let header = [
            "line_number",
            "module",
            "category",
            "name",
            "manufacturer_or_standard",
            "model_or_sizing_spec",
            "quantity",
            "has_catalog_part_number",
            "source_id"
        ].joined(separator: sep)
        lines.append(header)

        for item in items {
            let qtyDisplay: String
            if dialect == .excelRU {
                qtyDisplay = item.quantity.displayString.replacingOccurrences(of: ".", with: ",")
            } else {
                qtyDisplay = item.quantity.displayString
            }
            let row = [
                "\(item.lineNumber)",
                item.moduleId.rawValue,
                item.category.rawValue,
                escapeCSV(item.name, separator: sep),
                escapeCSV(item.manufacturerOrStandard, separator: sep),
                escapeCSV(item.modelOrSizingSpec, separator: sep),
                escapeCSV(qtyDisplay, separator: sep),
                item.hasCatalogPartNumber ? "true" : "false",
                escapeCSV(item.sourceId ?? "", separator: sep)
            ].joined(separator: sep)
            lines.append(row)
        }

        let body = lines.joined(separator: "\r\n")
        if dialect == .excelRU {
            var data = Data([0xEF, 0xBB, 0xBF]) // UTF-8 BOM for Russian Excel
            data.append(Data(body.utf8))
            return data
        }
        return Data(body.utf8)
    }

    private static func escapeCSV(_ value: String, separator: String) -> String {
        if value.contains(separator) || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}

// MARK: - Plain Text Exporter

public enum PlainTextReportExporter {
    public static func export(_ document: EngineeringReportDocument) -> String {
        var out: [String] = []
        let isRU = document.language == .ru

        out.append("============================================================")
        out.append("REFRIGERATION TOOLBOX — \(isRU ? "ИНЖЕНЕРНЫЙ ОТЧЁТ" : "ENGINEERING REPORT")")
        out.append("\(isRU ? "Проект" : "Project"): \(document.header.projectName)")
        out.append("\(isRU ? "Тип" : "Kind"): \(document.reportKind.rawValue.uppercased()) | SHA-256: \(document.integrity.documentSHA256)")
        if let watermark = document.header.draftWatermark {
            out.append("[\(watermark)]")
        }
        out.append("\(isRU ? "Дата (UTC)" : "Generated (UTC)"): \(document.header.generatedAtISO) | Core: \(document.header.coreVersion)")
        if let cat = document.header.catalog {
            out.append("\(isRU ? "Каталог" : "Catalog"): \(cat.catalogVersion) (\(cat.channel)) [\(cat.catalogSHA256)]")
        }
        out.append("============================================================")

        for sec in document.sections {
            out.append("")
            out.append("--- \(sec.sectionId): \(sec.title) ---")
            if let runId = sec.runId, let digest = sec.runResultDigest {
                out.append("RunID: \(runId) | Digest: \(digest)")
            }
            for block in sec.blocks {
                switch block {
                case .inputs(let rows):
                    out.append(isRU ? "[Исходные данные]" : "[Inputs]")
                    for row in rows {
                        out.append("  - \(row.label): \(row.renderedValue(language: document.language))")
                    }
                case .assumptions(let assumptions):
                    out.append(isRU ? "[Допущения Быстрого режима]" : "[Fast Mode Assumptions]")
                    for a in assumptions {
                        out.append("  * \(a.parameter) = \(a.assumedValueDisplay) (\(a.normativeBasis))")
                    }
                case .formulaSteps(let steps):
                    out.append(isRU ? "[Расчётные формулы]" : "[Formula Steps]")
                    for st in steps {
                        out.append("  [\(st.formulaId)] \(st.description): \(st.equation) => \(st.resultDisplay)")
                    }
                case .statePoints(let points):
                    out.append(isRU ? "[Точки цикла]" : "[State Points]")
                    for pt in points {
                        let pAbs = String(format: "%.3f", pt.pressureAbs.value(in: .bar))
                        let pG = String(format: "%.3f", pt.pressureGauge.value(in: .bar))
                        let tC = String(format: "%.2f", pt.temperature.value(in: .celsius))
                        let hK = String(format: "%.2f", pt.enthalpy.value(in: .kilojoulePerKg))
                        out.append("  \(pt.pointId) (\(pt.description)): P=\(pAbs) bar(a) / \(pG) bar(g), T=\(tC) °C, h=\(hK) kJ/kg")
                    }
                case .results(let rows):
                    out.append(isRU ? "[Результаты]" : "[Results]")
                    for row in rows {
                        out.append("  - \(row.label): \(row.renderedValue(language: document.language))")
                    }
                case .diagnostics(let diags):
                    out.append(isRU ? "[Диагностика]" : "[Diagnostics]")
                    for d in diags {
                        out.append("  [\(d.severity.rawValue.uppercased())/\(d.code)] \(d.message)")
                    }
                case .lineage(let rows):
                    out.append(isRU ? "[Связи проекта]" : "[Lineage]")
                    for l in rows {
                        out.append("  - \(l.upstreamPort) (\(l.upstreamRunId)) -> \(l.downstreamPort): \(l.valueDisplay)")
                    }
                case .chart(let chart):
                    out.append("[Chart: \(chart.title) (\(chart.points.count) pts)]")
                case .missingSection(let mId, let reason):
                    out.append("[\(mId.rawValue) OMITTED]: \(reason)")
                }
            }
        }

        if !document.billOfMaterials.isEmpty {
            out.append("")
            out.append("--- \(isRU ? "СПЕЦИФИКАЦИЯ ОБОРУДОВАНИЯ (BOM)" : "BILL OF MATERIALS (BOM)") ---")
            for item in document.billOfMaterials {
                out.append("  #\(item.lineNumber) [\(item.moduleId.rawValue)] \(item.name) | \(item.manufacturerOrStandard) | \(item.modelOrSizingSpec) | \(item.quantity.displayString)")
            }
        }

        out.append("")
        out.append("--- \(isRU ? "РЕЕСТР ИСТОЧНИКОВ" : "SOURCES REGISTER") ---")
        for src in document.sourcesRegister {
            out.append("  - \(src.citation.sourceId): \(src.citation.documentCode) [\(src.verificationStatus)]")
        }

        return out.joined(separator: "\n")
    }
}

// MARK: - Self-Contained HTML + Inline SVG Exporter

public enum HTMLReportExporter {
    public static func export(_ document: EngineeringReportDocument) -> Data {
        let isRU = document.language == .ru
        var html: [String] = []
        html.append("<!DOCTYPE html>")
        html.append("<html lang=\"\(escapeHTML(document.language.rawValue))\">")
        html.append("<head>")
        html.append("<meta charset=\"utf-8\">")
        html.append("<title>\(escapeHTML(document.header.projectName))</title>")
        html.append("""
        <style>
        body { font-family: -apple-system, "Segoe UI", Roboto, Arial, sans-serif; margin: 24px; color: #1b1f23; line-height: 1.45; }
        h1, h2, h3 { color: #0f2942; }
        .watermark { background: #fff3cd; border: 2px solid #d97706; padding: 10px 14px; font-weight: 700; margin-bottom: 16px; }
        table { border-collapse: collapse; width: 100%; margin: 10px 0 18px; }
        th, td { border: 1px solid #d0d7de; padding: 6px 8px; text-align: left; font-size: 13px; }
        th { background: #f3f6f9; }
        .badge-warning { color: #92400e; font-weight: 600; }
        .badge-blocker { color: #991b1b; font-weight: 700; }
        </style>
        """)
        html.append("</head>")
        html.append("<body>")
        html.append("<h1>\(escapeHTML(document.header.projectName))</h1>")
        if let wm = document.header.draftWatermark {
            html.append("<div class=\"watermark\">\(escapeHTML(wm))</div>")
        }
        html.append("<p><strong>\(isRU ? "Статус" : "Kind"):</strong> \(escapeHTML(document.reportKind.rawValue.uppercased())) | <strong>SHA-256:</strong> <code>\(escapeHTML(document.integrity.documentSHA256))</code></p>")
        html.append("<p><strong>\(isRU ? "Дата (UTC)" : "Generated (UTC)"):</strong> \(escapeHTML(document.header.generatedAtISO)) | <strong>Core:</strong> \(escapeHTML(document.header.coreVersion))</p>")

        for sec in document.sections {
            html.append("<section id=\"\(escapeHTML(sec.sectionId))\">")
            html.append("<h2>\(escapeHTML(sec.sectionId)): \(escapeHTML(sec.title))</h2>")
            for block in sec.blocks {
                switch block {
                case .inputs(let rows):
                    html.append("<h3>\(isRU ? "Исходные данные" : "Inputs")</h3>")
                    html.append(renderRowsTable(rows, language: document.language))
                case .assumptions(let assumptions):
                    html.append("<h3>\(isRU ? "Допущения Быстрого режима" : "Fast Mode Assumptions")</h3><ul>")
                    for a in assumptions {
                        html.append("<li><strong>\(escapeHTML(a.parameter))</strong> = \(escapeHTML(a.assumedValueDisplay)) — \(escapeHTML(a.justification)) [\(escapeHTML(a.normativeBasis))]</li>")
                    }
                    html.append("</ul>")
                case .formulaSteps(let steps):
                    html.append("<h3>\(isRU ? "Формулы и шаги" : "Formula Steps")</h3><table><tr><th>ID</th><th>Description</th><th>Equation</th><th>Result</th></tr>")
                    for s in steps {
                        html.append("<tr><td>\(escapeHTML(s.formulaId))</td><td>\(escapeHTML(s.description))</td><td><code>\(escapeHTML(s.equation))</code></td><td>\(escapeHTML(s.resultDisplay))</td></tr>")
                    }
                    html.append("</table>")
                case .statePoints(let pts):
                    html.append("<h3>\(isRU ? "Точки цикла" : "State Points")</h3><table><tr><th>Point</th><th>P bar(a)</th><th>P bar(g)</th><th>T °C</th><th>h kJ/kg</th></tr>")
                    for pt in pts {
                        html.append("<tr><td>\(escapeHTML(pt.pointId))</td><td>\(String(format: "%.3f", pt.pressureAbs.value(in: .bar)))</td><td>\(String(format: "%.3f", pt.pressureGauge.value(in: .bar)))</td><td>\(String(format: "%.2f", pt.temperature.value(in: .celsius)))</td><td>\(String(format: "%.2f", pt.enthalpy.value(in: .kilojoulePerKg)))</td></tr>")
                    }
                    html.append("</table>")
                case .results(let rows):
                    html.append("<h3>\(isRU ? "Результаты" : "Results")</h3>")
                    html.append(renderRowsTable(rows, language: document.language))
                case .diagnostics(let diags):
                    html.append("<h3>\(isRU ? "Предупреждения и блокировки" : "Diagnostics")</h3><ul>")
                    for d in diags {
                        let cls = d.severity == .blocker ? "badge-blocker" : "badge-warning"
                        html.append("<li class=\"\(cls)\">[\(escapeHTML(d.code))] \(escapeHTML(d.message))</li>")
                    }
                    html.append("</ul>")
                case .lineage(let rows):
                    html.append("<h3>\(isRU ? "Связи проекта" : "Lineage")</h3><ul>")
                    for l in rows {
                        html.append("<li>\(escapeHTML(l.upstreamPort)) &rarr; \(escapeHTML(l.downstreamPort)): \(escapeHTML(l.valueDisplay))</li>")
                    }
                    html.append("</ul>")
                case .chart(let chart):
                    html.append(renderInlineSVG(chart))
                case .missingSection(let mId, let reason):
                    html.append("<p><em>[\(escapeHTML(mId.rawValue))] \(escapeHTML(reason))</em></p>")
                }
            }
            html.append("</section>")
        }

        if let phSVG = document.embeddedPHDiagramSVG,
           (try? ReportDocumentBuilder.validateSafeSVG(phSVG)) != nil
        {
            html.append("<section class=\"ph-diagram\"><h2>\(isRU ? "Диаграмма lg p - h" : "lg p - h Diagram")</h2>")
            html.append(phSVG)
            html.append("</section>")
        }

        if !document.billOfMaterials.isEmpty {
            html.append("<h2>\(isRU ? "Спецификация (BOM)" : "Bill of Materials")</h2>")
            html.append("<table><tr><th>#</th><th>Module</th><th>Name</th><th>Spec</th><th>Qty</th><th>Source</th></tr>")
            for item in document.billOfMaterials {
                html.append("<tr><td>\(item.lineNumber)</td><td>\(escapeHTML(item.moduleId.rawValue))</td><td>\(escapeHTML(item.name))</td><td>\(escapeHTML(item.modelOrSizingSpec))</td><td>\(escapeHTML(item.quantity.displayString))</td><td>\(escapeHTML(item.sourceId ?? ""))</td></tr>")
            }
            html.append("</table>")
        }

        html.append("<h2>\(isRU ? "Источники данных" : "Data Sources")</h2><ul>")
        for s in document.sourcesRegister {
            html.append("<li><code>\(escapeHTML(s.citation.sourceId))</code> — \(escapeHTML(s.citation.documentCode)) [\(escapeHTML(s.verificationStatus))]</li>")
        }
        html.append("</ul></body></html>")

        return Data(html.joined(separator: "\n").utf8)
    }

    private static func renderRowsTable(_ rows: [ReportValueRow], language: ReportLanguage) -> String {
        var s = "<table><tr><th>Parameter</th><th>Value</th></tr>"
        for row in rows {
            s += "<tr><td>\(escapeHTML(row.label))</td><td>\(escapeHTML(row.renderedValue(language: language)))</td></tr>"
        }
        s += "</table>"
        return s
    }

    private static func renderInlineSVG(_ chart: ReportChart) -> String {
        let w = 420.0
        let h = 140.0
        let pad = 24.0
        let finitePoints = chart.points.filter { $0.x.isFinite && $0.y.isFinite && $0.y >= 0.0 }
        let maxY = max(finitePoints.map(\.y).max() ?? 1.0, 1e-6)
        var svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"420\" height=\"140\" role=\"img\" aria-label=\"\(escapeHTML(chart.title))\">"
        svg += "<rect x=\"0\" y=\"0\" width=\"420\" height=\"140\" fill=\"#f8fafc\" stroke=\"#cbd5e1\"/>"
        svg += "<text x=\"12\" y=\"16\" font-size=\"11\" font-weight=\"bold\" fill=\"#0f2942\">\(escapeHTML(chart.title))</text>"
        if !finitePoints.isEmpty {
            let barW = (w - 2.0 * pad) / Double(finitePoints.count)
            for (idx, pt) in finitePoints.enumerated() {
                let bh = max(2.0, min(h - 2.5 * pad, (pt.y / maxY) * (h - 2.5 * pad)))
                let x = pad + Double(idx) * barW + 4.0
                let y = h - pad - bh
                svg += "<rect x=\"\(Int(x))\" y=\"\(Int(y))\" width=\"\(max(4, Int(barW - 8.0)))\" height=\"\(Int(bh))\" fill=\"#2563eb\"/>"
            }
        }
        svg += "</svg>"
        return svg
    }

    private static func escapeHTML(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        for ch in text {
            switch ch {
            case "&": result.append("&amp;")
            case "<": result.append("&lt;")
            case ">": result.append("&gt;")
            case "\"": result.append("&quot;")
            case "'": result.append("&#39;")
            default: result.append(ch)
            }
        }
        return result
    }
}
