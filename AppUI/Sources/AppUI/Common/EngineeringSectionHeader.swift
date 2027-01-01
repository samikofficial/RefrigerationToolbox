import SwiftUI

/// Reusable SwiftUI section header displaying an engineering title, optional subtitle/code,
/// and optional `VerificationBadge` (`AGENTS.md` §2.9).
/// Reuses `AppTheme` tokens; zero bare colors, zero `do/catch` in `@ViewBuilder`.
public struct EngineeringSectionHeader: View {
    public let title: String
    public let subtitle: String?
    public let systemImage: String?
    public let verificationLevel: VerificationBadge.Level?
    public let isRU: Bool

    public init(
        title: String,
        subtitle: String? = nil,
        systemImage: String? = nil,
        verificationLevel: VerificationBadge.Level? = nil,
        isRU: Bool = true
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.verificationLevel = verificationLevel
        self.isRU = isRU
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            if let systemImage, !systemImage.isEmpty {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(AppTheme.metricCompactFont)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 4)

            if let verificationLevel {
                VerificationBadge(level: verificationLevel, isRU: isRU)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}
