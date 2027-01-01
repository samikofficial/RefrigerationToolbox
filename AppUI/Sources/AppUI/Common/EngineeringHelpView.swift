import CalculationCore
import SwiftUI

/// Subtle `(?)` button that opens a clean native sheet explaining a refrigeration parameter
/// in plain language for beginners alongside typical values and normative notes for engineers.
public struct HelpInfoButton: View {
    public let title: String
    public let summary: String
    public let typicalRange: String?
    public let engineeringNote: String?
    public let iconColor: Color?

    @Environment(AppEnvironment.self) private var env
    @State private var isPresented: Bool = false

    public init(
        title: String,
        summary: String,
        typicalRange: String? = nil,
        engineeringNote: String? = nil,
        iconColor: Color? = nil
    ) {
        self.title = title
        self.summary = summary
        self.typicalRange = typicalRange
        self.engineeringNote = engineeringNote
        self.iconColor = iconColor
    }

    public init(help: ParameterHelp, isRU: Bool, iconColor: Color? = nil) {
        self.title = help.title(isRU: isRU)
        self.summary = help.summary(isRU: isRU)
        self.typicalRange = help.typicalRange(isRU: isRU)
        self.engineeringNote = help.engineeringNote(isRU: isRU)
        self.iconColor = iconColor
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        Button {
            AppHaptics.selection()
            isPresented = true
        } label: {
            Image(systemName: "questionmark.circle")
                .font(.subheadline)
                .foregroundStyle(iconColor ?? .secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isRU ? "Справка: \(title)" : "Help: \(title)")
        .sheet(isPresented: $isPresented) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(summary)
                            .font(.body)
                            .foregroundStyle(.primary)

                        if let typicalRange {
                            VStack(alignment: .leading, spacing: 4) {
                                Label(
                                    isRU ? "Типичные значения" : "Typical range",
                                    systemImage: "ruler"
                                )
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.accent)
                                Text(typicalRange)
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.primary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(AppTheme.accent.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        if let engineeringNote {
                            VStack(alignment: .leading, spacing: 4) {
                                Label(
                                    isRU ? "Инженерное пояснение" : "Engineering note",
                                    systemImage: "info.circle"
                                )
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                Text(engineeringNote)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(AppTheme.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .padding(AppTheme.cardPadding)
                }
                .background(AppTheme.pageBackground)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(isRU ? "Понятно" : "Done") {
                            isPresented = false
                        }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }
}

/// Compact collapsible step-by-step guide card for beginners without cluttering the screen for pros.
public struct QuickGuideBanner: View {
    public let title: String
    public let steps: [String]
    @State private var isExpanded: Bool

    public init(title: String, steps: [String], initiallyExpanded: Bool = false) {
        self.title = title
        self.steps = steps
        self._isExpanded = State(initialValue: initiallyExpanded)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: isExpanded ? 10 : 0) {
            Button {
                AppHaptics.selection()
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "lightbulb.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isExpanded ? .isSelected : [])

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(idx + 1).")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(AppTheme.accent)
                                .frame(width: 16, alignment: .leading)
                            Text(step)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
        )
    }
}

/// Human-friendly display labels replacing raw `M01`–`M15` engineering IDs in UI controls.
public extension ModuleID {
    func humanTitle(isRU: Bool) -> String {
        switch self {
        case .m01: return isRU ? "1-ступенчатый" : "1-Stage"
        case .m02: return isRU ? "Теплопритоки" : "Cold Room"
        case .m03: return isRU ? "Компрессор" : "Compressor"
        case .m04: return isRU ? "Аппараты ТО" : "Heat Exchangers"
        case .m05: return isRU ? "ТРВ и арматура" : "Valves"
        case .m06: return isRU ? "Трубопроводы" : "Piping"
        case .m07: return isRU ? "2-ступенчатый" : "2-Stage"
        case .m08: return isRU ? "Заправка" : "Charge"
        case .m09: return isRU ? "Энергозатраты" : "Energy & COP"
        case .m10: return isRU ? "Реакция схемы" : "System Matrix"
        case .m11: return isRU ? "Таблица P/T" : "P/T & SH/SC"
        case .m12: return isRU ? "Продукты" : "Freezing"
        case .m13: return isRU ? "Электрика" : "Electrical"
        case .m14: return isRU ? "Судовые ХС" : "Marine"
        case .m15: return isRU ? "Чиллеры" : "Chillers"
        }
    }
}
