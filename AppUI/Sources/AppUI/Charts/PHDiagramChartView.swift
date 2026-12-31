import CalculationCore
import Charts
import CoreUnits
import ReportEngine
import SwiftUI
import ThermoEngine

/// Interactive `lg p - h` diagram rendered strictly from typed `M01CycleOutput` states.
/// Binds both `bar(a)` (leading) and `bar(g)` (trailing) Y-axes to the active `AtmosphericReference`.
public struct PHDiagramChartView: View {
    public let cycleOutput: M01CycleOutput
    public let domeCurve: PHDomeCurve?
    public let saturationDomePoints: [(hLiquid: Double, hVapor: Double, pAbsBar: Double)]
    public let atmosphericReference: AtmosphericReference
    public let isRU: Bool

    @State private var selectedPointId: String = "1"

    public init(
        cycleOutput: M01CycleOutput,
        domeCurve: PHDomeCurve? = nil,
        saturationDomePoints: [(hLiquid: Double, hVapor: Double, pAbsBar: Double)] = [],
        atmosphericReference: AtmosphericReference,
        isRU: Bool
    ) {
        self.cycleOutput = cycleOutput
        self.domeCurve = domeCurve
        self.saturationDomePoints = saturationDomePoints
        self.atmosphericReference = atmosphericReference
        self.isRU = isRU
    }

    private struct CyclePointItem: Identifiable {
        let id: String
        let shortLabel: String
        let fullTitle: String
        let state: ThermodynamicState
        var h: Double { state.enthalpy.value(in: .kilojoulePerKg) }
        var pAbsBar: Double { state.pressure.value(in: .bar) }
    }

    private var cyclePoints: [CyclePointItem] {
        [
            CyclePointItem(
                id: "1",
                shortLabel: isRU ? "1 Всас." : "1 Suct",
                fullTitle: isRU ? "1 — Всасывание компрессора" : "1 — Compressor Suction",
                state: cycleOutput.compressorSuctionState
            ),
            CyclePointItem(
                id: "2",
                shortLabel: isRU ? "2 Нагн." : "2 Disch",
                fullTitle: isRU ? "2 — Нагнетание компрессора" : "2 — Compressor Discharge",
                state: cycleOutput.actualDischargeState
            ),
            CyclePointItem(
                id: "3",
                shortLabel: isRU ? "3 Конд." : "3 Cond",
                fullTitle: isRU ? "3 — Выход конденсатора" : "3 — Condenser Outlet",
                state: cycleOutput.condenserOutletState
            ),
            CyclePointItem(
                id: "4",
                shortLabel: isRU ? "4 Исп." : "4 Evap",
                fullTitle: isRU ? "4 — Вход испарителя" : "4 — Evaporator Inlet",
                state: cycleOutput.evaporatorInletState
            ),
            CyclePointItem(
                id: "1'",
                shortLabel: "1'",
                fullTitle: isRU ? "1 — Всасывание компрессора" : "1 — Compressor Suction",
                state: cycleOutput.compressorSuctionState
            )
        ]
    }

    private var selectablePoints: [CyclePointItem] {
        cyclePoints.filter { $0.id != "1'" }
    }

    private var selectedPoint: CyclePointItem {
        selectablePoints.first(where: { $0.id == selectedPointId }) ?? selectablePoints[0]
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Chart {
                if let dome = domeCurve {
                    ForEach(dome.liquidLine.indices, id: \.self) { idx in
                        let pt = dome.liquidLine[idx]
                        LineMark(
                            x: .value("h", pt.enthalpy.value(in: .kilojoulePerKg)),
                            y: .value("P", pt.pressure.value(in: .bar)),
                            series: .value("Curve", isRU ? "Насыщенная жидкость (Q=0)" : "Saturated Liquid (Q=0)")
                        )
                        .foregroundStyle(.blue.opacity(0.6))
                    }
                    ForEach(dome.vaporLine.indices, id: \.self) { idx in
                        let pt = dome.vaporLine[idx]
                        LineMark(
                            x: .value("h", pt.enthalpy.value(in: .kilojoulePerKg)),
                            y: .value("P", pt.pressure.value(in: .bar)),
                            series: .value("Curve", isRU ? "Насыщенный пар (Q=1)" : "Saturated Vapor (Q=1)")
                        )
                        .foregroundStyle(.red.opacity(0.6))
                    }
                } else {
                    ForEach(saturationDomePoints.indices, id: \.self) { idx in
                        let pt = saturationDomePoints[idx]
                        LineMark(
                            x: .value("h", pt.hLiquid),
                            y: .value("P", pt.pAbsBar),
                            series: .value("Curve", isRU ? "Насыщенная жидкость (Q=0)" : "Saturated Liquid (Q=0)")
                        )
                        .foregroundStyle(.blue.opacity(0.6))

                        LineMark(
                            x: .value("h", pt.hVapor),
                            y: .value("P", pt.pAbsBar),
                            series: .value("Curve", isRU ? "Насыщенный пар (Q=1)" : "Saturated Vapor (Q=1)")
                        )
                        .foregroundStyle(.red.opacity(0.6))
                    }
                }

                ForEach(cyclePoints) { item in
                    LineMark(
                        x: .value("h", item.h),
                        y: .value("P", item.pAbsBar),
                        series: .value("Curve", isRU ? "Цикл" : "Cycle")
                    )
                    .foregroundStyle(AppTheme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))

                    if item.id != "1'" {
                        let isSelected = selectedPointId == item.id
                        PointMark(
                            x: .value("h", item.h),
                            y: .value("P", item.pAbsBar)
                        )
                        .symbolSize(isSelected ? 110 : 55)
                        .foregroundStyle(isSelected ? .orange : AppTheme.accent)
                        .annotation(position: .top) {
                            Text(item.id)
                                .font(.caption2.bold())
                                .foregroundStyle(isSelected ? .orange : AppTheme.accent)
                        }
                    }
                }
            }
            .chartYScale(type: .log)
            .chartXAxisLabel(isRU ? "Энтальпия h, кДж/кг" : "Enthalpy h, kJ/kg")
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel {
                        if let pAbs = value.as(Double.self) {
                            let lang: ReportLanguage = isRU ? .ru : .en
                            let pStr = EngineeringFormatting.formatNumber(pAbs, decimals: 1, language: lang)
                            Text(isRU ? "\(pStr) бар (абс.)" : "\(pStr) bar(a)")
                                .font(.caption2.monospacedDigit())
                        }
                    }
                }
                AxisMarks(position: .trailing) { value in
                    AxisTick()
                    AxisValueLabel {
                        if let pAbs = value.as(Double.self),
                           let absPressure = try? AbsolutePressure.bar(pAbs) {
                            let lang: ReportLanguage = isRU ? .ru : .en
                            let pGauge = absPressure.gauge(relativeTo: atmosphericReference).value(in: .bar)
                            let pStr = EngineeringFormatting.formatNumber(pGauge, decimals: 1, language: lang)
                            Text(isRU ? "\(pStr) бар (изб.)" : "\(pStr) bar(g)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.teal)
                        }
                    }
                }
            }
            .accessibilityLabel(isRU ? "Диаграмма lg p - h холодильного цикла" : "Refrigeration cycle lg p - h diagram")
            .accessibilityValue(chartAccessibilitySummary)

            selectorPillsBar

            selectedStateReadoutCard(for: selectedPoint)

            Text(
                isRU
                    ? "Ось бар (изб.) привязана к активному P_атм = \(EngineeringFormatting.formatNumber(atmosphericReference.pressure.value(in: .bar), decimals: 5, language: .ru)) бар (абс.)"
                    : "bar(g) axis bound to active P_atm = \(EngineeringFormatting.formatNumber(atmosphericReference.pressure.value(in: .bar), decimals: 5, language: .en)) bar(a)"
            )
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    public static func formatAccessibilitySummary(
        points: [(id: String, enthalpyKJPerKg: Double, pressureAbsBar: Double)],
        isRU: Bool
    ) -> String {
        let lang: ReportLanguage = isRU ? .ru : .en
        let hUnit = isRU ? "кДж/кг" : "kJ/kg"
        let pUnit = isRU ? "бар(а)" : "bar(a)"
        return points.map { pt in
            let hStr = EngineeringFormatting.formatNumber(pt.enthalpyKJPerKg, decimals: 1, language: lang)
            let pStr = EngineeringFormatting.formatNumber(pt.pressureAbsBar, decimals: 2, language: lang)
            return "\(pt.id): \(hStr) \(hUnit), \(pStr) \(pUnit)"
        }.joined(separator: "; ")
    }

    private var chartAccessibilitySummary: String {
        Self.formatAccessibilitySummary(
            points: selectablePoints.map { ($0.id, $0.h, $0.pAbsBar) },
            isRU: isRU
        )
    }

    private var selectorPillsBar: some View {
        HStack(spacing: 6) {
            ForEach(selectablePoints) { item in
                let isSelected = selectedPointId == item.id
                Button {
                    AppHaptics.selection()
                    selectedPointId = item.id
                } label: {
                    Text(item.shortLabel)
                        .font(.caption.weight(isSelected ? .semibold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 6)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .background(isSelected ? Color.orange : AppTheme.cardBackground)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(isSelected ? Color.orange : AppTheme.subtleBorder, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.fullTitle)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func selectedStateReadoutCard(for item: CyclePointItem) -> some View {
        let state = item.state
        let tempC = state.temperature.value(in: .celsius)
        let pAbsBar = state.pressure.value(in: .bar)
        let pGaugeBar = state.pressure.gauge(relativeTo: atmosphericReference).value(in: .bar)
        let hKJ = state.enthalpy.value(in: .kilojoulePerKg)
        let sKJ = state.entropy.value(in: .kilojoulePerKgK)
        let rho = state.density.value(in: .kgPerCubicMeter)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Color.orange)
                    .frame(width: 8, height: 8)
                Text(item.fullTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
            }

            Divider()

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12, alignment: .leading),
                    GridItem(.flexible(), spacing: 12, alignment: .leading)
                ],
                alignment: .leading,
                spacing: 8
            ) {
                readoutMetric(
                    label: isRU ? "Температура" : "Temperature",
                    value: "\(EngineeringFormatting.formatNumber(tempC, decimals: 2, language: isRU ? .ru : .en)) °C"
                )
                readoutMetric(
                    label: isRU ? "Давление (изб.)" : "Pressure (g)",
                    value: isRU
                        ? "\(EngineeringFormatting.formatNumber(pGaugeBar, decimals: 2, language: .ru)) бар (изб.)"
                        : "\(EngineeringFormatting.formatNumber(pGaugeBar, decimals: 2, language: .en)) bar(g)"
                )
                readoutMetric(
                    label: isRU ? "Давление (абс.)" : "Pressure (abs)",
                    value: isRU
                        ? "\(EngineeringFormatting.formatNumber(pAbsBar, decimals: 2, language: .ru)) бар (абс.)"
                        : "\(EngineeringFormatting.formatNumber(pAbsBar, decimals: 2, language: .en)) bar(a)"
                )
                readoutMetric(
                    label: isRU ? "Энтальпия h" : "Enthalpy h",
                    value: isRU
                        ? "\(EngineeringFormatting.formatNumber(hKJ, decimals: 2, language: .ru)) кДж/кг"
                        : "\(EngineeringFormatting.formatNumber(hKJ, decimals: 2, language: .en)) kJ/kg"
                )
                readoutMetric(
                    label: isRU ? "Энтропия s" : "Entropy s",
                    value: isRU
                        ? "\(EngineeringFormatting.formatNumber(sKJ, decimals: 4, language: .ru)) кДж/(кг·К)"
                        : "\(EngineeringFormatting.formatNumber(sKJ, decimals: 4, language: .en)) kJ/(kg·K)"
                )
                readoutMetric(
                    label: isRU ? "Плотность ρ" : "Density ρ",
                    value: isRU
                        ? "\(EngineeringFormatting.formatNumber(rho, decimals: 2, language: .ru)) кг/м³"
                        : "\(EngineeringFormatting.formatNumber(rho, decimals: 2, language: .en)) kg/m³"
                )
            }
        }
        .padding(12)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
        )
    }

    private func readoutMetric(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(AppTheme.metricCompactFont)
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
        .accessibilityElement(children: .combine)
    }
}
