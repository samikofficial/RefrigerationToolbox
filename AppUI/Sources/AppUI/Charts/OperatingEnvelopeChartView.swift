import Charts
import EquipmentDatabase
import ReportEngine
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

    private var uniqueZoneKinds: [EnvelopeZoneKind] {
        var seen: Set<EnvelopeZoneKind> = []
        var ordered: [EnvelopeZoneKind] = []
        for zone in zones {
            if seen.insert(zone.zoneKind).inserted {
                ordered.append(zone.zoneKind)
            }
        }
        return ordered
    }

    private var referenceLabel: String {
        switch reference {
        case .dewPoint:
            return isRU ? "Пар (dew)" : "Dew"
        case .bubblePoint:
            return isRU ? "Жидкость (bubble)" : "Bubble"
        case .midpoint:
            return isRU ? "Средняя" : "Midpoint"
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            operatingPointPill

            Chart {
                ForEach(plotVertices) { pt in
                    LineMark(
                        x: .value("t0 (°C)", pt.tEvapC),
                        y: .value("tc (°C)", pt.tCondC),
                        series: .value("Zone", pt.zoneId)
                    )
                    .foregroundStyle(pt.color)
                }

                PointMark(
                    x: .value("t0 (°C)", evapTempC),
                    y: .value("tc (°C)", condTempC)
                )
                .symbolSize(90)
                .foregroundStyle(.red)
                .annotation(position: .top) {
                    Text(String(format: "(%.1f, %.1f) °C", evapTempC, condTempC))
                        .font(.caption2.monospacedDigit().bold())
                }
            }
            .chartXAxisLabel(
                isRU
                    ? "Кипение t₀ (°C) [\(referenceLabel)]"
                    : "Evaporation t₀ (°C) [\(referenceLabel)]"
            )
            .chartYAxisLabel(isRU ? "Конденсация tc (°C)" : "Condensation tc (°C)")
            .accessibilityLabel(isRU ? "Рабочий конверт компрессора" : "Compressor operating envelope")
            .accessibilityValue(chartAccessibilitySummary)

            if !uniqueZoneKinds.isEmpty {
                zoneLegendView
            }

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

    private var operatingPointPill: some View {
        let deltaT = condTempC - evapTempC
        return HStack(spacing: 10) {
            Circle()
                .fill(Color.red)
                .frame(width: 7, height: 7)

            Text(String(format: "t₀ %.1f °C", evapTempC))
                .font(AppTheme.metricCompactFont)
                .monospacedDigit()

            Text("•")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Text(String(format: "tc %.1f °C", condTempC))
                .font(AppTheme.metricCompactFont)
                .monospacedDigit()

            Text("•")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Text(String(format: "ΔT %.1f K", deltaT))
                .font(AppTheme.metricCompactFont)
                .monospacedDigit()
                .foregroundStyle(AppTheme.accent)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(AppTheme.cardBackground)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            String(
                format: isRU
                    ? "Рабочая точка: кипение %.1f °C, конденсация %.1f °C, перепад %.1f K"
                    : "Operating point: evaporation %.1f °C, condensation %.1f °C, lift %.1f K",
                evapTempC,
                condTempC,
                deltaT
            )
        )
    }

    private var zoneLegendView: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(uniqueZoneKinds, id: \.self) { kind in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(color(for: kind))
                        .frame(width: 12, height: 6)
                    Text(zoneTitle(for: kind))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
        )
    }

    private var chartAccessibilitySummary: String {
        let lang: ReportLanguage = isRU ? .ru : .en
        let t0 = EngineeringFormatting.formatNumber(evapTempC, decimals: 1, language: lang)
        let tc = EngineeringFormatting.formatNumber(condTempC, decimals: 1, language: lang)
        let dt = EngineeringFormatting.formatNumber(condTempC - evapTempC, decimals: 1, language: lang)
        if isRU {
            return "t₀ \(t0) °C (\(referenceLabel)), tc \(tc) °C, перепад \(dt) K, зон: \(zones.count)"
        } else {
            return "t₀ \(t0) °C (\(referenceLabel)), tc \(tc) °C, lift \(dt) K, zones: \(zones.count)"
        }
    }

    private func zoneTitle(for kind: EnvelopeZoneKind) -> String {
        switch kind {
        case .unrestricted:
            return isRU ? "Без ограничений" : "Unrestricted"
        case .additionalCoolingRequired:
            return isRU ? "Требуется доп. охлаждение" : "Additional cooling required"
        case .minimumSuperheatRequired:
            return isRU ? "Требуется мин. перегрев" : "Minimum superheat required"
        case .additionalCoolingAndMinSuperheat:
            return isRU ? "Доп. охлаждение и мин. перегрев" : "Additional cooling & min. superheat"
        case .dischargeTempProtection:
            return isRU ? "Защита по температуре нагнетания" : "Discharge temperature protection"
        case .limitedCapacityControl:
            return isRU ? "Ограниченное регулирование мощности" : "Limited capacity control"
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
