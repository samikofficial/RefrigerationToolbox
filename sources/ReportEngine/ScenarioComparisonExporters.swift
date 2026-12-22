import CalculationCore
import CoreUnits
import Foundation

// MARK: - Shared Formatting & Escaping Helpers

private enum ScenarioExportFormatting {
    static let secondsPerJulianYear: Double = 365.25 * 24.0 * 3600.0

    static func escapeHTML(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    static func formatNumber(_ value: Double, decimals: Int, dialect: CSVDialect) -> String {
        let raw = String(format: "%.\(decimals)f", value)
        return dialect == .excelRU ? raw.replacingOccurrences(of: ".", with: ",") : raw
    }

    static func formatNumber(_ value: Double, decimals: Int, language: ReportLanguage) -> String {
        let raw = String(format: "%.\(decimals)f", value)
        return language == .ru ? raw.replacingOccurrences(of: ".", with: ",") : raw
    }

    static func csvField(_ value: String, separator: String) -> String {
        if value.contains(separator) || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}

// MARK: - HTML Exporter (XSS-Safe, Zero External Assets, Strict .blocked Guard)

public enum ScenarioComparisonHTMLExporter {
    public static func export(
        _ result: CalculationResult<PlantScenarioComparisonOutput>,
        language: ReportLanguage = .ru
    ) -> Data {
        let e = ScenarioExportFormatting.escapeHTML
        var html = """
        <!DOCTYPE html>
        <html lang="\(language.rawValue)">
        <head>
        <meta charset="utf-8">
        <title>\(e(language == .ru ? "Сравнение сценариев установки" : "Plant Scenario Comparison"))</title>
        <style>
        body{font-family:system-ui,-apple-system,sans-serif;margin:24px;color:#111;background:#fff}
        table{border-collapse:collapse;width:100%;margin-top:12px}
        th,td{border:1px solid #cbd5e1;padding:6px 8px;text-align:left;font-size:13px}
        th{background:#f1f5f9}
        .blocked{border:2px solid #dc2626;background:#fef2f2;padding:12px;border-radius:6px;margin:12px 0}
        .warning{border:1px solid #d97706;background:#fffbeb;padding:10px;border-radius:6px;margin:12px 0}
        </style>
        </head>
        <body>
        <h1>\(e(language == .ru ? "Сравнение сценариев холодильной установки" : "Refrigeration Plant Scenario Comparison"))</h1>
        """

        // Strict .blocked zero-number guard (AGENTS.md §2.1 & §2.7)
        if result.status == .blocked || result.output == nil {
            html += "\n<div class=\"blocked\"><strong>\(e(language == .ru ? "РАСЧЁТ ЗАБЛОКИРОВАН" : "CALCULATION BLOCKED"))</strong><ul>"
            for b in result.blockers {
                html += "<li><code>\(e(b.code))</code>: \(e(b.message))</li>"
            }
            html += "</ul></div>\n</body>\n</html>\n"
            return Data(html.utf8)
        }

        if let out = result.output {
            html += "\n<p><strong>\(e(language == .ru ? "Базовый сценарий" : "Baseline")):</strong> "
            html += "\(e(out.baselineName)) (<code>\(e(out.baselineRefrigerant.rawValue))</code>), "
            html += "COP = \(e(ScenarioExportFormatting.formatNumber(out.baselineCOP.rawValue, decimals: 3, language: language)))</p>\n"

            html += "<table><thead><tr>"
            let headers = language == .ru
                ? ["Ранг", "Сценарий", "Хладагент", "ΔCOP", "ΔCOP (%)", "ΔP_el (kW)", "Экономия (kWh/год)", "Экономия (в год)", "Окупаемость (лет)", "EN 378"]
                : ["Rank", "Scenario", "Refrigerant", "ΔCOP", "ΔCOP (%)", "ΔP_el (kW)", "Energy Savings (kWh/yr)", "Cost Savings (/yr)", "Payback (yr)", "EN 378"]
            for h in headers {
                html += "<th>\(e(h))</th>"
            }
            html += "</tr></thead><tbody>\n"

            for d in out.rankedAlternatives {
                let dCOP = ScenarioExportFormatting.formatNumber(d.copDelta.rawRatio, decimals: 3, language: language)
                let dCOPPct = ScenarioExportFormatting.formatNumber(d.copChangePercent.rawRatio, decimals: 2, language: language) + "%"
                let pSav = d.electricalPowerSavings.map {
                    ScenarioExportFormatting.formatNumber($0.value(in: .kilowatt), decimals: 3, language: language)
                } ?? "—"
                let eSav = d.annualEnergySavings.map {
                    ScenarioExportFormatting.formatNumber($0.value(in: .kilowattHour), decimals: 1, language: language)
                } ?? "—"
                let cSav = d.annualCostSavings.map {
                    ScenarioExportFormatting.formatNumber($0.amount, decimals: 2, language: language) + " " + $0.currency.rawValue
                } ?? "—"
                let pb = d.simplePaybackDuration.map {
                    ScenarioExportFormatting.formatNumber($0.value(in: .second) / ScenarioExportFormatting.secondsPerJulianYear, decimals: 2, language: language)
                } ?? "—"
                let safety = d.en378SafetyStatus?.rawValue ?? "—"

                html += "<tr>"
                html += "<td>#\(d.rank)</td>"
                html += "<td>\(e(d.scenarioName))</td>"
                html += "<td><code>\(e(d.refrigerant.rawValue))</code></td>"
                html += "<td>\(e(dCOP))</td>"
                html += "<td>\(e(dCOPPct))</td>"
                html += "<td>\(e(pSav))</td>"
                html += "<td>\(e(eSav))</td>"
                html += "<td>\(e(cSav))</td>"
                html += "<td>\(e(pb))</td>"
                html += "<td>\(e(safety))</td>"
                html += "</tr>\n"
            }
            html += "</tbody></table>\n"
        }

        if !result.warnings.isEmpty {
            html += "<div class=\"warning\"><strong>\(e(language == .ru ? "Предупреждения" : "Warnings"))</strong><ul>"
            for w in result.warnings {
                html += "<li><code>\(e(w.code))</code>: \(e(w.message))</li>"
            }
            html += "</ul></div>\n"
        }

        if !result.trace.sources.isEmpty {
            html += "<h2>\(e(language == .ru ? "Источники данных" : "Data Sources"))</h2><ul>"
            for s in result.trace.sources {
                html += "<li><code>\(e(s.sourceId))</code> — \(e(s.documentCode))</li>"
            }
            html += "</ul>\n"
        }

        html += "</body>\n</html>\n"
        return Data(html.utf8)
    }
}

// MARK: - CSV Exporter (.rfc4180 & .excelRU UTF-8 BOM + ';' + ',')

public enum ScenarioComparisonCSVExporter {
    public static func export(
        _ result: CalculationResult<PlantScenarioComparisonOutput>,
        dialect: CSVDialect = .excelRU
    ) -> Data {
        let sep = dialect == .excelRU ? ";" : ","
        var lines: [String] = []
        let header = [
            "rank",
            "scenario_id",
            "scenario_name",
            "refrigerant",
            "cop_delta",
            "cop_change_pct",
            "power_savings_kw",
            "annual_energy_savings_kwh",
            "annual_cost_savings",
            "currency",
            "simple_payback_years",
            "en378_status"
        ]
        lines.append(header.joined(separator: sep))

        // Strict .blocked zero-number guard: emit only header when blocked
        if result.status != .blocked, let out = result.output {
            for d in out.rankedAlternatives {
                let fields: [String] = [
                    "\(d.rank)",
                    d.scenarioId,
                    d.scenarioName,
                    d.refrigerant.rawValue,
                    ScenarioExportFormatting.formatNumber(d.copDelta.rawRatio, decimals: 4, dialect: dialect),
                    ScenarioExportFormatting.formatNumber(d.copChangePercent.rawRatio, decimals: 2, dialect: dialect),
                    d.electricalPowerSavings.map {
                        ScenarioExportFormatting.formatNumber($0.value(in: .kilowatt), decimals: 3, dialect: dialect)
                    } ?? "",
                    d.annualEnergySavings.map {
                        ScenarioExportFormatting.formatNumber($0.value(in: .kilowattHour), decimals: 1, dialect: dialect)
                    } ?? "",
                    d.annualCostSavings.map {
                        ScenarioExportFormatting.formatNumber($0.amount, decimals: 2, dialect: dialect)
                    } ?? "",
                    d.annualCostSavings?.currency.rawValue ?? "",
                    d.simplePaybackDuration.map {
                        ScenarioExportFormatting.formatNumber($0.value(in: .second) / ScenarioExportFormatting.secondsPerJulianYear, decimals: 2, dialect: dialect)
                    } ?? "",
                    d.en378SafetyStatus?.rawValue ?? ""
                ]
                lines.append(fields.map { ScenarioExportFormatting.csvField($0, separator: sep) }.joined(separator: sep))
            }
        }

        let prefix = dialect == .excelRU ? "\u{FEFF}" : ""
        let body = prefix + lines.joined(separator: "\r\n") + "\r\n"
        return Data(body.utf8)
    }
}
