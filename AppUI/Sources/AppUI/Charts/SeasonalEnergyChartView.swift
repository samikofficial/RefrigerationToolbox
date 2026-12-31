import CalculationCore
import Charts
import SwiftUI

/// Seasonal energy & bin COP chart for `M09` / `M15` (`04-ios-appui-architecture.md` §4).
public struct SeasonalEnergyChartView: View {
    public let bins: [M09BinEvaluation]
    public let isRU: Bool

    public init(bins: [M09BinEvaluation], isRU: Bool) {
        self.bins = bins
        self.isRU = isRU
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Chart {
                ForEach(bins, id: \.binId) { bin in
                    BarMark(
                        x: .value("T_amb (°C)", bin.ambientTemp.value(in: .celsius)),
                        y: .value("kWh", bin.totalElectricalEnergy.value(in: .kilowattHour))
                    )
                    .foregroundStyle(bin.envelopeWithinBounds ? Color.accentColor.opacity(0.75) : AppTheme.statusBlocked.opacity(0.75))

                    if let cop = bin.binCOP {
                        LineMark(
                            x: .value("T_amb (°C)", bin.ambientTemp.value(in: .celsius)),
                            y: .value("COP", cop.rawValue * 100.0),
                            series: .value("Metric", "COP × 100")
                        )
                        .foregroundStyle(.orange)
                    }
                }
            }
            .chartXAxisLabel(isRU ? "Т наружного воздуха, °C" : "Ambient Temp, °C")
            .chartYAxisLabel(isRU ? "Электроэнергия, kWh" : "Electrical Energy, kWh")
            .accessibilityLabel(isRU ? "Энергопотребление и COP по бинам" : "Bin energy consumption and COP")
            .accessibilityValue(accessibilitySummary)
        }
    }

    private var accessibilitySummary: String {
        let totalKWh = bins.reduce(0.0) { $0 + $1.totalElectricalEnergy.value(in: .kilowattHour) }
        let outOfBoundsCount = bins.filter { !$0.envelopeWithinBounds }.count
        if isRU {
            let base = String(format: "%d бинов, суммарно %.1f кВт·ч", bins.count, totalKWh)
            return outOfBoundsCount > 0
                ? "\(base), вне конверта: \(outOfBoundsCount)"
                : base
        } else {
            let base = String(format: "%d bins, total %.1f kWh", bins.count, totalKWh)
            return outOfBoundsCount > 0
                ? "\(base), out of envelope: \(outOfBoundsCount)"
                : base
        }
    }
}
