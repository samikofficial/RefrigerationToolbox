import CalculationCore
import Charts
import CoreUnits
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

    @State private var selectedPointId: String?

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
        let label: String
        let state: ThermodynamicState
        var h: Double { state.enthalpy.value(in: .kilojoulePerKg) }
        var pAbsBar: Double { state.pressure.value(in: .bar) }
    }

    private var cyclePoints: [CyclePointItem] {
        [
            CyclePointItem(id: "1", label: "1 (Suction)", state: cycleOutput.compressorSuctionState),
            CyclePointItem(id: "2", label: "2 (Discharge)", state: cycleOutput.actualDischargeState),
            CyclePointItem(id: "3", label: "3 (Cond. Out)", state: cycleOutput.condenserOutletState),
            CyclePointItem(id: "4", label: "4 (Evap. In)", state: cycleOutput.evaporatorInletState),
            CyclePointItem(id: "1'", label: "1 (Close)", state: cycleOutput.compressorSuctionState)
        ]
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Chart {
                if let dome = domeCurve {
                    ForEach(dome.liquidLine.indices, id: \.self) { idx in
                        let pt = dome.liquidLine[idx]
                        LineMark(
                            x: .value("h (kJ/kg)", pt.enthalpy.value(in: .kilojoulePerKg)),
                            y: .value("P bar(a)", pt.pressure.value(in: .bar)),
                            series: .value("Curve", "Saturated Liquid (Q=0)")
                        )
                        .foregroundStyle(.blue.opacity(0.6))
                    }
                    ForEach(dome.vaporLine.indices, id: \.self) { idx in
                        let pt = dome.vaporLine[idx]
                        LineMark(
                            x: .value("h (kJ/kg)", pt.enthalpy.value(in: .kilojoulePerKg)),
                            y: .value("P bar(a)", pt.pressure.value(in: .bar)),
                            series: .value("Curve", "Saturated Vapor (Q=1)")
                        )
                        .foregroundStyle(.red.opacity(0.6))
                    }
                } else {
                    ForEach(saturationDomePoints.indices, id: \.self) { idx in
                        let pt = saturationDomePoints[idx]
                        LineMark(
                            x: .value("h (kJ/kg)", pt.hLiquid),
                            y: .value("P bar(a)", pt.pAbsBar),
                            series: .value("Curve", "Saturated Liquid (Q=0)")
                        )
                        .foregroundStyle(.blue.opacity(0.6))

                        LineMark(
                            x: .value("h (kJ/kg)", pt.hVapor),
                            y: .value("P bar(a)", pt.pAbsBar),
                            series: .value("Curve", "Saturated Vapor (Q=1)")
                        )
                        .foregroundStyle(.red.opacity(0.6))
                    }
                }

                ForEach(cyclePoints) { item in
                    LineMark(
                        x: .value("h (kJ/kg)", item.h),
                        y: .value("P bar(a)", item.pAbsBar),
                        series: .value("Curve", "Cycle")
                    )
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))

                    if item.id != "1'" {
                        PointMark(
                            x: .value("h (kJ/kg)", item.h),
                            y: .value("P bar(a)", item.pAbsBar)
                        )
                        .foregroundStyle(selectedPointId == item.id ? .orange : Color.accentColor)
                        .annotation(position: .top) {
                            Text(item.id)
                                .font(.caption2.bold())
                        }
                    }
                }
            }
            .chartYScale(type: .log)
            .chartXAxisLabel(isRU ? "Энтальпия h, kJ/kg" : "Enthalpy h, kJ/kg")
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel {
                        if let pAbs = value.as(Double.self) {
                            Text(String(format: "%.1f bar(a)", pAbs))
                                .font(.caption2.monospacedDigit())
                        }
                    }
                }
                AxisMarks(position: .trailing) { value in
                    AxisTick()
                    AxisValueLabel {
                        if let pAbs = value.as(Double.self),
                           let absPressure = try? AbsolutePressure.bar(pAbs) {
                            let pGauge = absPressure.gauge(relativeTo: atmosphericReference).value(in: .bar)
                            Text(String(format: "%.1f bar(g)", pGauge))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.teal)
                        }
                    }
                }
            }
            .accessibilityLabel(isRU ? "Диаграмма lg p - h холодильного цикла" : "Refrigeration cycle lg p - h diagram")

            Text(
                String(
                    format: isRU
                        ? "Ось bar(g) привязана к активному P_атм = %.5f bar(a)"
                        : "bar(g) axis bound to active P_atm = %.5f bar(a)",
                    atmosphericReference.pressure.value(in: .bar)
                )
            )
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }
}
