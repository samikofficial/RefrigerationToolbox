import CalculationCore
import SwiftUI

/// Reusable collapsible calculation trace & source-citation section (`AGENTS.md` §2.6–2.7).
/// Reuses `AppTheme` tokens and `StatusPillBadge`; zero bare colors, zero `do/catch` in `@ViewBuilder`.
public struct EngineeringTraceSection: View {
    public let trace: CalculationTrace
    public let status: CalculationStatus
    public let isRU: Bool

    @State private var isExpanded: Bool

    public init(
        trace: CalculationTrace,
        status: CalculationStatus,
        isRU: Bool = true,
        initiallyExpanded: Bool = false
    ) {
        self.trace = trace
        self.status = status
        self.isRU = isRU
        self._isExpanded = State(initialValue: initiallyExpanded)
    }

    public var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 10) {
                if !trace.blockers.isEmpty {
                    issueGroup(
                        title: isRU ? "Блокировки" : "Blockers",
                        items: trace.blockers,
                        tint: AppTheme.statusBlocked
                    )
                }

                if !trace.warnings.isEmpty {
                    issueGroup(
                        title: isRU ? "Предупреждения" : "Warnings",
                        items: trace.warnings,
                        tint: AppTheme.statusWarning
                    )
                }

                if !trace.assumptions.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(isRU ? "Допущения режима" : "Assumptions")
                            .font(AppTheme.metricCompactFont)
                            .foregroundStyle(.secondary)
                        ForEach(trace.assumptions.indices, id: \.self) { idx in
                            let item = trace.assumptions[idx]
                            Text("• \(item.parameter): \(item.assumedValueDisplay) (\(item.normativeBasis))")
                                .font(.caption2)
                                .foregroundStyle(.primary)
                        }
                    }
                }

                if !trace.steps.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(isRU ? "Шаги расчёта" : "Calculation Steps")
                            .font(AppTheme.metricCompactFont)
                            .foregroundStyle(.secondary)
                        ForEach(trace.steps.indices, id: \.self) { idx in
                            let step = trace.steps[idx]
                            VStack(alignment: .leading, spacing: 2) {
                                Text("[\(step.formulaId)] \(step.description)")
                                    .font(.caption2.weight(.semibold))
                                Text("\(step.equation) → \(step.resultDisplay)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !trace.sources.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(isRU ? "Источники данных" : "Sources & Citations")
                            .font(AppTheme.metricCompactFont)
                            .foregroundStyle(.secondary)
                        ForEach(trace.sources.indices, id: \.self) { idx in
                            let src = trace.sources[idx]
                            Text(citationLine(src))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(.top, 6)
        } label: {
            HStack(spacing: 8) {
                Text(isRU ? "Как это посчитано и источники" : "Calculation Trace & Sources")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 4)
                StatusPillBadge(status: status, isRU: isRU)
            }
        }
        .engineeringCard()
    }

    private func issueGroup(title: String, items: [CalculationWarning], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(AppTheme.metricCompactFont)
                .foregroundStyle(tint)
            ForEach(items.indices, id: \.self) { idx in
                let item = items[idx]
                Text("[\(item.code)] \(item.message)")
                    .font(.caption2)
                    .foregroundStyle(tint)
            }
        }
    }

    private func citationLine(_ src: SourceCitation) -> String {
        var parts = [src.documentCode]
        if let version = src.version, !version.isEmpty { parts.append(version) }
        if let section = src.sectionOrPage, !section.isEmpty { parts.append(section) }
        return "• " + parts.joined(separator: " • ")
    }
}
