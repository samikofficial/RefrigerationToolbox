import CalculationCore
import SwiftUI

/// Compact semantic status pill badge reusing `AppTheme` tokens.
public struct StatusPillBadge: View {
    public let status: CalculationStatus
    public let isRU: Bool

    public init(status: CalculationStatus, isRU: Bool = true) {
        self.status = status
        self.isRU = isRU
    }

    private var tint: Color {
        AppTheme.color(for: status)
    }

    private var title: String {
        switch status {
        case .valid: return isRU ? "ВАЛИДНО" : "VALID"
        case .warning: return isRU ? "ВНИМАНИЕ" : "WARNING"
        case .blocked: return isRU ? "БЛОКИРОВАНО" : "BLOCKED"
        }
    }

    private var iconName: String {
        switch status {
        case .valid: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .blocked: return "xmark.octagon.fill"
        }
    }

    public var body: some View {
        Label(title, systemImage: iconName)
            .font(AppTheme.metricCompactFont)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.16))
            .foregroundStyle(tint)
            .clipShape(Capsule())
    }
}

/// Verification badge distinguishing `APPROVED`, `CANDIDATE`, and `BLOCKED` (`AGENTS.md` §2.9).
public struct VerificationBadge: View {
    public enum Level: String, Sendable, CaseIterable {
        case approved = "APPROVED"
        case candidate = "CANDIDATE"
        case blocked = "BLOCKED"
    }

    public let level: Level
    public let isRU: Bool

    public init(level: Level, isRU: Bool = true) {
        self.level = level
        self.isRU = isRU
    }

    private var label: String {
        switch level {
        case .approved: return isRU ? "ПРОВЕРЕНО" : "VERIFIED"
        case .candidate: return isRU ? "ПРЕДВАР." : "CANDIDATE"
        case .blocked: return isRU ? "БЛОКИР." : "BLOCKED"
        }
    }

    private var tint: Color {
        switch level {
        case .approved: return AppTheme.statusValid
        case .candidate: return AppTheme.statusWarning
        case .blocked: return AppTheme.statusBlocked
        }
    }

    private var iconName: String {
        switch level {
        case .approved: return "checkmark.seal.fill"
        case .candidate: return "clock.badge.questionmark"
        case .blocked: return "nosign"
        }
    }

    public var body: some View {
        Label(label, systemImage: iconName)
            .font(AppTheme.metricCompactFont)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.16))
            .foregroundStyle(tint)
            .clipShape(Capsule())
    }
}

/// Compressor operating envelope badge (`IN_ENVELOPE` vs `OUT_OF_ENVELOPE`).
public struct EnvelopeBadge: View {
    public enum State: String, Sendable, CaseIterable {
        case inEnvelope = "IN_ENVELOPE"
        case outOfEnvelope = "OUT_OF_ENVELOPE"
    }

    public let state: State
    public let isRU: Bool

    public init(state: State, isRU: Bool = true) {
        self.state = state
        self.isRU = isRU
    }

    private var label: String {
        switch state {
        case .inEnvelope: return isRU ? "В КОНВЕРТЕ" : "IN ENVELOPE"
        case .outOfEnvelope: return isRU ? "ВНЕ КОНВЕРТА" : "OUT OF ENVELOPE"
        }
    }

    private var tint: Color {
        switch state {
        case .inEnvelope: return AppTheme.statusValid
        case .outOfEnvelope: return AppTheme.statusBlocked
        }
    }

    private var iconName: String {
        switch state {
        case .inEnvelope: return "scope"
        case .outOfEnvelope: return "exclamationmark.octagon.fill"
        }
    }

    public var body: some View {
        Label(label, systemImage: iconName)
            .font(AppTheme.metricCompactFont)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.16))
            .foregroundStyle(tint)
            .clipShape(Capsule())
    }
}
