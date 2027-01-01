import CalculationCore
import SwiftUI

/// Reusable SwiftUI empty-state / no-results view reusing `AppTheme` and `StatusPillBadge`.
/// Zero bare colors, zero `do/catch` in `@ViewBuilder`, zero core changes.
public struct EngineeringEmptyStateView: View {
    public let systemImage: String
    public let title: String
    public let message: String
    public let status: CalculationStatus?
    public let isRU: Bool

    public init(
        systemImage: String = "tray",
        title: String,
        message: String,
        status: CalculationStatus? = nil,
        isRU: Bool = true
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.status = status
        self.isRU = isRU
    }

    public var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(status.map(AppTheme.color(for:)) ?? AppTheme.accent)

            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)

            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if let status {
                StatusPillBadge(status: status, isRU: isRU)
            }
        }
        .padding(AppTheme.cardPadding * 1.5)
        .frame(maxWidth: .infinity)
        .engineeringCard()
        .accessibilityElement(children: .combine)
    }
}
