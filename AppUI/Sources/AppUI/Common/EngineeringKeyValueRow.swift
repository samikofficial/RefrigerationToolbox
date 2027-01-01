import CalculationCore
import SwiftUI

/// Reusable SwiftUI key-value readout row reusing `AppTheme` tokens.
/// Pure presentation component; renders `—` when `status == .blocked` or `value == nil`.
public struct EngineeringKeyValueRow: View {
    public let label: String
    public let value: String?
    public let unit: String?
    public let status: CalculationStatus?

    public init(
        label: String,
        value: String?,
        unit: String? = nil,
        status: CalculationStatus? = nil
    ) {
        self.label = label
        self.value = value
        self.unit = unit
        self.status = status
    }

    private var valueColor: Color {
        if let status {
            return status == .valid ? .primary : AppTheme.color(for: status)
        }
        return .primary
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer(minLength: 8)

            if status == .blocked || value == nil {
                Text("—")
                    .font(AppTheme.metricCompactFont)
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.statusBlocked)
            } else if let value {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(AppTheme.metricCompactFont)
                        .monospacedDigit()
                        .foregroundStyle(valueColor)
                    if let unit, !unit.isEmpty {
                        Text(unit)
                            .font(AppTheme.metricCompactFont)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}
