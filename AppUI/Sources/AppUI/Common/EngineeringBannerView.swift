import CalculationCore
import SwiftUI

/// Reusable SwiftUI status banner for info, warning, and blocker notices.
/// Reuses `AppTheme` tokens and `StatusPillBadge`; zero bare colors, zero `do/catch` in `@ViewBuilder`.
public struct EngineeringBannerView: View {
    public let status: CalculationStatus
    public let title: String
    public let message: String?
    public let code: String?
    public let isRU: Bool

    public init(
        status: CalculationStatus,
        title: String,
        message: String? = nil,
        code: String? = nil,
        isRU: Bool = true
    ) {
        self.status = status
        self.title = title
        self.message = message
        self.code = code
        self.isRU = isRU
    }

    private var tint: Color {
        AppTheme.color(for: status)
    }

    private var iconName: String {
        switch status {
        case .valid: return "info.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .blocked: return "xmark.octagon.fill"
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: iconName)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer(minLength: 4)
                StatusPillBadge(status: status, isRU: isRU)
            }

            if let message, !message.isEmpty {
                Text(code.map { "[\($0)] \(message)" } ?? message)
                    .font(.caption)
                    .foregroundStyle(tint)
            }
        }
        .padding(AppTheme.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.10))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .stroke(tint.opacity(0.35), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
