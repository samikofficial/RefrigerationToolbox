import CalculationCore
import SwiftUI

/// Industrial SwiftUI design tokens for Refrigeration Toolbox.
/// Pure presentation styling — never alters engineering calculations or status semantics.
public enum AppTheme {
    // MARK: - Brand & Surface Colors
    public static let accent = Color(red: 0.08, green: 0.45, blue: 0.72)
    public static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)
    public static let cardCornerRadius: CGFloat = 12
    public static let cardPadding: CGFloat = 12

    // MARK: - Semantic Calculation Status Colors
    public static let statusValid = Color.green
    public static let statusWarning = Color.orange
    public static let statusBlocked = Color.red

    public static func color(for status: CalculationStatus) -> Color {
        switch status {
        case .valid:
            return statusValid
        case .warning:
            return statusWarning
        case .blocked:
            return statusBlocked
        }
    }

    // MARK: - Typography Helpers
    public static let metricFont: Font = .body.monospacedDigit().weight(.semibold)
    public static let metricCompactFont: Font = .caption.monospacedDigit().weight(.semibold)
    public static let heroMetricFont: Font = .title3.monospacedDigit().weight(.bold)
}

public extension View {
    /// Applies the standard industrial card container style.
    func engineeringCard() -> some View {
        self
            .padding(AppTheme.cardPadding)
            .background(AppTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
    }

    /// Styles numeric readouts with monospaced digits for stable column alignment.
    func engineeringMetricStyle() -> some View {
        self
            .font(AppTheme.metricFont)
            .monospacedDigit()
    }
}
