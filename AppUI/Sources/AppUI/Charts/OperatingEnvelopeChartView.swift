import Charts
import EquipmentDatabase
import SwiftUI
import ThermoEngine

/// Operating envelope chart (`T0` vs `Tc`) with polygon zones and active operating point.
public struct OperatingEnvelopeChartView: View {
    public let evapTempC: Double
    public let condTempC: Double
    public let reference: TemperatureReference
    public let zones: [EnvelopeZoneRecord]
    public let isRU: Bool

    public init(
        evapTempC: Double,
        condTempC: Double,
        reference: TemperatureReference,
        zones: [EnvelopeZoneRecord] = [],
        isRU: Bool
    ) {
        self.evapTempC = evapTempC
        self.condTempC = condTempC
        self.reference = reference
        self.zones = zones
        self.isRU = isRU
    }

    private struct PlotVertex: Identifiable {
        let id: String
        let zoneId: String
        let tEvapC: Double
        let tCondC: Double
        let color: Color
    }

    private var plotVertices: [PlotVertex] {
        var result: [PlotVertex] = []
        for zone in zones {
            guard let first = zone.vertices.first else { continue }
            let closed = zone.vertices + [first]
            let zoneColor = color(for: zone.zoneKind)
            for (idx, v) in closed.enumerated() {
                result.append(
                    PlotVertex(
                        id: "\(zone.zoneId)-\(idx)",
                        zoneId: zone.zoneId,
                        tEvapC: v.tEvap.value(in: .celsius),
                        tCondC: v.tCond.value(in: .celsius),
                        color: zoneColor
                    )
                )
            }
        }
        return result
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Chart {
                ForEach(plotVertices) { pt in
                    LineMark(
                        x: .value("T0 (°C)", pt.tEvapC),
                        y: .value("Tc (°C)", pt.tCondC),
                        series: .value("Zone", pt.zoneId)
                    )
                    .foregroundStyle(pt.color)
                }

                PointMark(
                    x: .value("T0 (°C)", evapTempC),
                    y: .value("Tc (°C)", condTempC)
                )
                .symbolSize(90)
                .foregroundStyle(.red)
                .annotation(position: .top) {
                    Text(String(format: "(%.1f, %.1f) °C", evapTempC, condTempC))
                        .font(.caption2.monospacedDigit().bold())
                }
            }
            .chartXAxisLabel("T₀ (°C) [\(reference.rawValue)]")
            .chartYAxisLabel("Tc (°C)")
            .accessibilityLabel(isRU ? "Рабочий конверт компрессора" : "Compressor operating envelope")

            if zones.isEmpty {
                Text(
                    isRU
                        ? "Выберите компрессор из каталога для отображения границ конверта."
                        : "Select a catalog compressor to display verified envelope polygons."
                )
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
    }

    private func color(for kind: EnvelopeZoneKind) -> Color {
        switch kind {
        case .unrestricted: return .green
        case .additionalCoolingRequired: return .yellow
        case .minimumSuperheatRequired: return .orange
        case .additionalCoolingAndMinSuperheat: return .orange
        case .dischargeTempProtection: return .red
        case .limitedCapacityControl: return .purple
        }
    }
}
