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

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Chart {
                ForEach(zones, id: \.zoneId) { zone in
                    let closed = zone.vertices + (zone.vertices.first.map { [$0] } ?? [])
                    ForEach(closed.indices, id: \.self) { idx in
                        let v = closed[idx]
                        LineMark(
                            x: .value("T0 (°C)", v.tEvap.value(in: .celsius)),
                            y: .value("Tc (°C)", v.tCond.value(in: .celsius)),
                            series: .value("Zone", zone.zoneId)
                        )
                        .foregroundStyle(color(for: zone.kind))
                    }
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
