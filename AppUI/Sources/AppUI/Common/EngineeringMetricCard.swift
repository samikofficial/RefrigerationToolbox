import CalculationCore
import SwiftUI

/// Compact industrial KPI card reusing `AppTheme` and `EngineeringStatusBadges`.
/// Pure presentation component — never computes engineering values or hides `.blocked` states.
public struct EngineeringMetricCard: View {
    public let title: String
    public let value: String?
    public let unit: String?
    public let status: CalculationStatus
    public let subtitle: String?
    public let isRU: Bool

    public init(
        title: String,
        value: String?,
        unit: String? = nil,
        status: CalculationStatus = .valid,
        subtitle: String? = nil,
        isRU: Bool = true
    ) {
        self.title = title
        self.value = value
        self.unit = unit
        self.status = status
        self.subtitle = subtitle
        self.isRU = isRU
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer(minLength: 4)
                StatusPillBadge(status: status, isRU: isRU)
            }

            if status == .blocked || value == nil {
                Text("—")
                    .font(AppTheme.heroMetricFont)
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.statusBlocked)
            } else if let value {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value)
                        .font(AppTheme.heroMetricFont)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    if let unit, !unit.isEmpty {
                        Text(unit)
                            .font(AppTheme.metricCompactFont)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .engineeringCard()
        .accessibilityElement(children: .combine)
    }
}
