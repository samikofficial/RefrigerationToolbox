import CalculationCore
import Charts
import ReportEngine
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
            .chartYAxisLabel(isRU ? "Электроэнергия, кВт·ч" : "Electrical Energy, kWh")
            .accessibilityLabel(isRU ? "Энергопотребление и COP по бинам" : "Bin energy consumption and COP")
            .accessibilityValue(accessibilitySummary)
        }
    }

    public static func formatAccessibilitySummary(
        binCount: Int,
        totalKWh: Double,
        outOfBoundsCount: Int,
        isRU: Bool
    ) -> String {
        let lang: ReportLanguage = isRU ? .ru : .en
        let formattedTotal = EngineeringFormatting.formatNumber(totalKWh, decimals: 1, language: lang)
        if isRU {
            let base = "\(binCount) бинов, суммарно \(formattedTotal) кВт·ч"
            return outOfBoundsCount > 0
                ? "\(base), вне конверта: \(outOfBoundsCount)"
                : base
        } else {
            let base = "\(binCount) bins, total \(formattedTotal) kWh"
            return outOfBoundsCount > 0
                ? "\(base), out of envelope: \(outOfBoundsCount)"
                : base
        }
    }

    private var accessibilitySummary: String {
        let totalKWh = bins.reduce(0.0) { $0 + $1.totalElectricalEnergy.value(in: .kilowattHour) }
        let outOfBoundsCount = bins.filter { !$0.envelopeWithinBounds }.count
        return Self.formatAccessibilitySummary(
            binCount: bins.count,
            totalKWh: totalKWh,
            outOfBoundsCount: outOfBoundsCount,
            isRU: isRU
        )
    }
}
