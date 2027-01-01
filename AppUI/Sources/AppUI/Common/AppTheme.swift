import CalculationCore
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// 2027 precision-instrument design tokens for Refrigeration Toolbox.
/// Pure presentation styling — never alters engineering calculations or status semantics.
public enum AppTheme {
    // MARK: - Dynamic Light / Dark Palette Helper
    private static func dynamicColor(
        light: (CGFloat, CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat, CGFloat)
    ) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: c.3)
        })
        #else
        return Color(red: light.0, green: light.1, blue: light.2, opacity: light.3)
        #endif
    }

    // MARK: - Brand & Surface Colors
    /// High-contrast cryo-blue accent (`#1565D8` Light / `#3B8EFF` Dark).
    public static let accent = dynamicColor(
        light: (0.082, 0.396, 0.847, 1.0),
        dark: (0.231, 0.557, 1.000, 1.0)
    )
    /// Technical teal accent (`#0D9488` Light / `#22D3C5` Dark).
    public static let accentTeal = dynamicColor(
        light: (0.051, 0.580, 0.533, 1.0),
        dark: (0.133, 0.827, 0.773, 1.0)
    )
    /// Root canvas (`#F3F5F8` Light / `#090C10` Dark obsidian-graphite).
    public static let pageBackground = dynamicColor(
        light: (0.953, 0.961, 0.973, 1.0),
        dark: (0.035, 0.047, 0.063, 1.0)
    )
    /// Primary instrument card surface (`#FFFFFF` Light / `#12171F` Dark elevated slate).
    public static let cardBackground = dynamicColor(
        light: (1.000, 1.000, 1.000, 1.0),
        dark: (0.071, 0.090, 0.122, 1.0)
    )
    /// Recessed/nested control surface (`#EDF1F6` Light / `#1A212C` Dark).
    public static let elevatedSurface = dynamicColor(
        light: (0.929, 0.945, 0.965, 1.0),
        dark: (0.102, 0.129, 0.173, 1.0)
    )
    /// Crisp hairline stroke (`#0B1220 @ 7%` Light / `white @ 10%` Dark).
    public static let subtleBorder = dynamicColor(
        light: (0.043, 0.071, 0.125, 0.07),
        dark: (1.000, 1.000, 1.000, 0.10)
    )
    /// Subtle Light-mode drop shadow color.
    fileprivate static let cardShadow = dynamicColor(
        light: (0.043, 0.071, 0.125, 0.045),
        dark: (0.000, 0.000, 0.000, 0.00)
    )

    public static let cardCornerRadius: CGFloat = 18
    public static let cardPadding: CGFloat = 16
    public static let sectionSpacing: CGFloat = 18

    // MARK: - Architectural Hero Gradients (Restrained, High-Contrast)
    public static let heroGradient = LinearGradient(
        colors: [
            Color(red: 0.043, green: 0.090, blue: 0.165), // #0B172A
            Color(red: 0.071, green: 0.200, blue: 0.357)  // #12335B
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let heroSecondaryGradient = LinearGradient(
        colors: [
            Color(red: 0.039, green: 0.122, blue: 0.141), // #0A1F24
            Color(red: 0.055, green: 0.271, blue: 0.306)  // #0E454E
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: - Semantic Calculation Status Colors
    public static let statusValid = Color.green
    public static let statusWarning = Color.orange
    public static let statusBlocked = Color.red

    // MARK: - Instrument LP / HP Semantic Colors
    public static let lowPressure = Color(red: 0.14, green: 0.50, blue: 0.92)
    public static let highPressure = Color(red: 0.90, green: 0.39, blue: 0.18)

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
    /// Applies the 2027 precision-instrument card surface with hairline border and subtle Light-mode lift.
    func engineeringCard() -> some View {
        self
            .padding(AppTheme.cardPadding)
            .background(AppTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                    .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
            )
            .shadow(color: AppTheme.cardShadow, radius: 8, x: 0, y: 2)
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
