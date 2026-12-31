import CalculationCore
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Clean iOS 18 industrial design tokens for Refrigeration Toolbox.
/// Pure presentation styling — never alters engineering calculations or status semantics.
public enum AppTheme {
    // MARK: - Brand & Surface Colors
    public static let accent = Color(red: 0.08, green: 0.45, blue: 0.72)
    public static let accentTeal = Color(red: 0.07, green: 0.54, blue: 0.60)
    public static let pageBackground = Color(uiColor: .systemGroupedBackground)
    public static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)
    public static let subtleBorder = Color.primary.opacity(0.06)
    public static let cardCornerRadius: CGFloat = 16
    public static let cardPadding: CGFloat = 16
    public static let sectionSpacing: CGFloat = 20

    // MARK: - Hero Gradients
    public static let heroGradient = LinearGradient(
        colors: [
            Color(red: 0.04, green: 0.18, blue: 0.29),
            Color(red: 0.08, green: 0.45, blue: 0.72)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let heroSecondaryGradient = LinearGradient(
        colors: [
            Color(red: 0.05, green: 0.30, blue: 0.36),
            Color(red: 0.11, green: 0.54, blue: 0.60)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: - Semantic Calculation Status Colors
    public static let statusValid = Color.green
    public static let statusWarning = Color.orange
    public static let statusBlocked = Color.red

    // MARK: - Instrument LP / HP Semantic Colors
    public static let lowPressure = Color(red: 0.08, green: 0.45, blue: 0.78)
    public static let highPressure = Color(red: 0.85, green: 0.36, blue: 0.16)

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
    /// Applies the standard iOS 18 card container style with subtle hairline border.
    func engineeringCard() -> some View {
        self
            .padding(AppTheme.cardPadding)
            .background(AppTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                    .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
            )
    }

    /// Styles numeric readouts with monospaced digits for stable column alignment.
    func engineeringMetricStyle() -> some View {
        self
            .font(AppTheme.metricFont)
            .monospacedDigit()
    }
}

/// Centralized tactile feedback helper for field controls.
/// Compiles cleanly on non-UIKit platforms as safe no-ops.
@MainActor
public enum AppHaptics {
    public static func selection() {
        #if canImport(UIKit)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }

    public static func impactLight() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    public static func impactMedium() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }

    public static func notifySuccess() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }

    public static func notifyWarning() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        #endif
    }
}
