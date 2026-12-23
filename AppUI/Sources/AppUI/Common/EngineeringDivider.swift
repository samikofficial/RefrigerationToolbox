import SwiftUI

/// Reusable SwiftUI divider / labeled section divider reusing `AppTheme` tokens.
/// Zero bare colors, zero `do/catch` in `@ViewBuilder`, zero core changes.
public struct EngineeringDivider: View {
    public let label: String?

    public init(label: String? = nil) {
        self.label = label
    }

    public var body: some View {
        if let label, !label.isEmpty {
            HStack(spacing: 8) {
                line
                Text(label)
                    .font(AppTheme.metricCompactFont)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                line
            }
            .padding(.vertical, 2)
        } else {
            line
                .padding(.vertical, 2)
        }
    }

    private var line: some View {
        Rectangle()
            .fill(AppTheme.accent.opacity(0.20))
            .frame(height: 1)
    }
}
