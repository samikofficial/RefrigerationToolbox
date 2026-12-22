import CalculationCore
import CoreUnits
import Foundation
import ThermoEngine

public enum PHDiagramSVGError: Error, Sendable, Equatable, LocalizedError {
    case emptyDomeCurve
    case invalidDimensions(width: Int, height: Int)
    case refrigerantMismatch(dome: Refrigerant, cycle: Refrigerant)
    case nonFiniteCoordinate(String)

    public var errorDescription: String? {
        switch self {
        case .emptyDomeCurve:
            return "PHDomeCurve must contain at least 2 points on both liquidLine and vaporLine."
        case let .invalidDimensions(width, height):
            return "Invalid SVG dimensions (\(width)x\(height)); minimum is 240x180."
        case let .refrigerantMismatch(dome, cycle):
            return "Cannot plot cycle for \(cycle.rawValue) on saturation dome for \(dome.rawValue)."
        case let .nonFiniteCoordinate(detail):
            return "Non-finite coordinate detected while rendering lg p-h SVG: \(detail)."
        }
    }
}

/// Deterministic, self-contained, XSS-safe vector `lg p - h` diagram SVG exporter for engineering reports.
/// Renders strictly from typed `PHDomeCurve` and `M01CycleOutput` with parallel `bar(a)` / `bar(g)` axes.
public enum PHDiagramSVGExporter {

    public static func render(
        dome: PHDomeCurve,
        cycle: M01CycleOutput,
        atmosphericReference: AtmosphericReference = .standardSeaLevel,
        title: String? = nil,
        width: Int = 760,
        height: Int = 480
    ) throws -> String {
        guard width >= 240 && height >= 180 else {
            throw PHDiagramSVGError.invalidDimensions(width: width, height: height)
        }
        guard dome.liquidLine.count >= 2 && dome.vaporLine.count >= 2 else {
            throw PHDiagramSVGError.emptyDomeCurve
        }
        guard dome.refrigerant == cycle.refrigerant else {
            throw PHDiagramSVGError.refrigerantMismatch(dome: dome.refrigerant, cycle: cycle.refrigerant)
        }

        let cyclePoints: [(label: String, state: ThermodynamicState)] = [
            ("1", cycle.compressorSuctionState),
            ("2", cycle.actualDischargeState),
            ("3", cycle.condenserOutletState),
            ("4", cycle.evaporatorInletState)
        ]
        let isentropicPoint = cycle.isentropicDischargeState

        // Collect bounds in kJ/kg and bar(a)
        let domeH = (dome.liquidLine + dome.vaporLine).map { $0.enthalpy.value(in: .kilojoulePerKg) }
        let domeP = (dome.liquidLine + dome.vaporLine).map { $0.pressure.value(in: .bar) }
        let cycleH = cyclePoints.map { $0.state.enthalpy.value(in: .kilojoulePerKg) } + [isentropicPoint.enthalpy.value(in: .kilojoulePerKg)]
        let cycleP = cyclePoints.map { $0.state.pressure.value(in: .bar) } + [isentropicPoint.pressure.value(in: .bar)]

        let allH = domeH + cycleH
        let allP = domeP + cycleP

        guard allH.allSatisfy(\.isFinite), allP.allSatisfy({ $0.isFinite && $0 > 0 }) else {
            throw PHDiagramSVGError.nonFiniteCoordinate("Enthalpy or pressure values must be finite with P > 0 bar(a).")
        }

        let rawMinH = allH.min()!
        let rawMaxH = allH.max()!
        let padH = max(5.0, (rawMaxH - rawMinH) * 0.06)
        let minH = rawMinH - padH
        let maxH = rawMaxH + padH

        let rawMinLogP = log10(allP.min()!)
        let rawMaxLogP = log10(allP.max()!)
        let padLogP = max(0.08, (rawMaxLogP - rawMinLogP) * 0.08)
        let minLogP = rawMinLogP - padLogP
        let maxLogP = rawMaxLogP + padLogP

        let marginLeft = 86.0
        let marginRight = 90.0
        let marginTop = 44.0
        let marginBottom = 56.0
        let plotW = Double(width) - marginLeft - marginRight
        let plotH = Double(height) - marginTop - marginBottom

        func mapX(_ hKJ: Double) throws -> Double {
            guard hKJ.isFinite else { throw PHDiagramSVGError.nonFiniteCoordinate("h=\(hKJ)") }
            return marginLeft + ((hKJ - minH) / (maxH - minH)) * plotW
        }

        func mapY(_ pBar: Double) throws -> Double {
            guard pBar.isFinite && pBar > 0 else { throw PHDiagramSVGError.nonFiniteCoordinate("P=\(pBar)") }
            let lp = log10(pBar)
            return marginTop + (1.0 - (lp - minLogP) / (maxLogP - minLogP)) * plotH
        }

        func fmt(_ v: Double) -> String { String(format: "%.2f", v) }

        func polylinePoints(_ pts: [(Double, Double)]) -> String {
            pts.map { "\(fmt($0.0)),\(fmt($0.1))" }.joined(separator: " ")
        }

        let liqCoords = try dome.liquidLine.map { (try mapX($0.enthalpy.value(in: .kilojoulePerKg)), try mapY($0.pressure.value(in: .bar))) }
        let vapCoords = try dome.vaporLine.map { (try mapX($0.enthalpy.value(in: .kilojoulePerKg)), try mapY($0.pressure.value(in: .bar))) }

        var cycleCoords: [(Double, Double)] = []
        for (_, st) in cyclePoints {
            cycleCoords.append((try mapX(st.enthalpy.value(in: .kilojoulePerKg)), try mapY(st.pressure.value(in: .bar))))
        }
        let closedCycleCoords = cycleCoords + [cycleCoords[0]]
        let s1Coord = cycleCoords[0]
        let s2sCoord = (try mapX(isentropicPoint.enthalpy.value(in: .kilojoulePerKg)), try mapY(isentropicPoint.pressure.value(in: .bar)))

        let atmBar = atmosphericReference.pressure.value(in: .bar)
        let headerTitle = escapeXML(title ?? "lg p-h Diagram — \(cycle.refrigerant.rawValue)")
        let backendNote = escapeXML("Backend: \(dome.backendId) | Patm: \(String(format: "%.5f", atmBar)) bar(a)")

        var svg: [String] = []
        svg.append("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \(width) \(height)\" width=\"\(width)\" height=\"\(height)\" role=\"img\" aria-label=\"\(headerTitle)\">")
        svg.append("  <rect x=\"0\" y=\"0\" width=\"\(width)\" height=\"\(height)\" fill=\"#ffffff\"/>")
        svg.append("  <rect x=\"\(fmt(marginLeft))\" y=\"\(fmt(marginTop))\" width=\"\(fmt(plotW))\" height=\"\(fmt(plotH))\" fill=\"#f8fafc\" stroke=\"#cbd5e1\" stroke-width=\"1\"/>")
        svg.append("  <text x=\"\(fmt(marginLeft + plotW / 2.0))\" y=\"24\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"14\" font-weight=\"600\" fill=\"#0f172a\">\(headerTitle)</text>")

        // Gridlines & parallel bar(a) / bar(g) ticks (5 log-spaced steps)
        let pSteps = 5
        for i in 0...pSteps {
            let lp = minLogP + (maxLogP - minLogP) * (Double(i) / Double(pSteps))
            let pAbs = pow(10.0, lp)
            let pGauge = pAbs - atmBar
            let y = try mapY(pAbs)
            svg.append("  <line x1=\"\(fmt(marginLeft))\" y1=\"\(fmt(y))\" x2=\"\(fmt(marginLeft + plotW))\" y2=\"\(fmt(y))\" stroke=\"#e2e8f0\" stroke-width=\"1\"/>")
            svg.append("  <text x=\"\(fmt(marginLeft - 8))\" y=\"\(fmt(y + 4))\" text-anchor=\"end\" font-family=\"sans-serif\" font-size=\"10\" fill=\"#334155\">\(String(format: "%.2f", pAbs))</text>")
            svg.append("  <text x=\"\(fmt(marginLeft + plotW + 8))\" y=\"\(fmt(y + 4))\" text-anchor=\"start\" font-family=\"sans-serif\" font-size=\"10\" fill=\"#475569\">\(String(format: "%.2f", pGauge))</text>")
        }

        // Enthalpy gridlines & labels (5 steps)
        let hSteps = 5
        for i in 0...hSteps {
            let h = minH + (maxH - minH) * (Double(i) / Double(hSteps))
            let x = try mapX(h)
            svg.append("  <line x1=\"\(fmt(x))\" y1=\"\(fmt(marginTop))\" x2=\"\(fmt(x))\" y2=\"\(fmt(marginTop + plotH))\" stroke=\"#e2e8f0\" stroke-width=\"1\"/>")
            svg.append("  <text x=\"\(fmt(x))\" y=\"\(fmt(marginTop + plotH + 16))\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"10\" fill=\"#334155\">\(String(format: "%.0f", h))</text>")
        }

        // Axis titles
        svg.append("  <text x=\"\(fmt(marginLeft + plotW / 2.0))\" y=\"\(fmt(Double(height) - 20.0))\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"11\" font-weight=\"500\" fill=\"#0f172a\">Enthalpy h, kJ/kg</text>")
        svg.append("  <text x=\"18\" y=\"\(fmt(marginTop + plotH / 2.0))\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"11\" font-weight=\"500\" fill=\"#0f172a\" transform=\"rotate(-90 18 \(fmt(marginTop + plotH / 2.0)))\">P, bar(a)</text>")
        svg.append("  <text x=\"\(fmt(Double(width) - 18))\" y=\"\(fmt(marginTop + plotH / 2.0))\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"11\" font-weight=\"500\" fill=\"#475569\" transform=\"rotate(90 \(fmt(Double(width) - 18)) \(fmt(marginTop + plotH / 2.0)))\">P, bar(g)</text>")

        // Saturation dome (liquidLine + vaporLine)
        svg.append("  <polyline fill=\"none\" stroke=\"#2563eb\" stroke-width=\"2\" points=\"\(polylinePoints(liqCoords))\"/>")
        svg.append("  <polyline fill=\"none\" stroke=\"#0284c7\" stroke-width=\"2\" points=\"\(polylinePoints(vapCoords))\"/>")

        // Dashed isentropic compression reference line (1 -> 2s)
        svg.append("  <line x1=\"\(fmt(s1Coord.0))\" y1=\"\(fmt(s1Coord.1))\" x2=\"\(fmt(s2sCoord.0))\" y2=\"\(fmt(s2sCoord.1))\" stroke=\"#94a3b8\" stroke-width=\"1.5\" stroke-dasharray=\"4,4\"/>")

        // Closed cycle polyline (1 -> 2 -> 3 -> 4 -> 1)
        svg.append("  <polyline fill=\"none\" stroke=\"#dc2626\" stroke-width=\"2.2\" points=\"\(polylinePoints(closedCycleCoords))\"/>")

        // Labeled state points
        for (idx, item) in cyclePoints.enumerated() {
            let (cx, cy) = cycleCoords[idx]
            let dx: Double = (item.label == "1" || item.label == "2") ? 8 : -12
            let dy: Double = (item.label == "2" || item.label == "3") ? -8 : 14
            svg.append("  <circle cx=\"\(fmt(cx))\" cy=\"\(fmt(cy))\" r=\"4\" fill=\"#dc2626\" stroke=\"#ffffff\" stroke-width=\"1.2\"/>")
            svg.append("  <text x=\"\(fmt(cx + dx))\" y=\"\(fmt(cy + dy))\" font-family=\"sans-serif\" font-size=\"11\" font-weight=\"700\" fill=\"#991b1b\">\(escapeXML(item.label))</text>")
        }
        // Label 2s reference point
        svg.append("  <circle cx=\"\(fmt(s2sCoord.0))\" cy=\"\(fmt(s2sCoord.1))\" r=\"3\" fill=\"#64748b\"/>")
        svg.append("  <text x=\"\(fmt(s2sCoord.0 - 16))\" y=\"\(fmt(s2sCoord.1 - 8))\" font-family=\"sans-serif\" font-size=\"9\" fill=\"#475569\">2s</text>")

        // Footer provenance
        svg.append("  <text x=\"\(fmt(marginLeft))\" y=\"\(fmt(Double(height) - 6.0))\" font-family=\"sans-serif\" font-size=\"9\" fill=\"#64748b\">\(backendNote)</text>")
        svg.append("</svg>")
        return svg.joined(separator: "\n")
    }

    private static func escapeXML(_ input: String) -> String {
        input
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}
