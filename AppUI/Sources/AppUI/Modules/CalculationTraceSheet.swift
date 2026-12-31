import CalculationCore
import SwiftUI

/// Full audit trail sheet displaying inputs, `.fast` assumptions, formula steps,
/// warnings/blockers, and `SourceCitation` records (`04-ios-appui-architecture.md` §3.2).
public struct CalculationTraceSheet: View {
    public let trace: CalculationTrace
    public let isRU: Bool
    @Environment(\.dismiss) private var dismiss

    public init(trace: CalculationTrace, isRU: Bool) {
        self.trace = trace
        self.isRU = isRU
    }

    public var body: some View {
        NavigationStack {
            List {
                if !trace.blockers.isEmpty {
                    Section(isRU ? "Что мешает расчёту" : "Blockers") {
                        ForEach(trace.blockers.indices, id: \.self) { idx in
                            let b = trace.blockers[idx]
                            VStack(alignment: .leading, spacing: 4) {
                                Text(b.message)
                                    .font(.subheadline.weight(.medium))
                                Text(b.code)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                }

                if !trace.warnings.isEmpty {
                    Section(isRU ? "Предупреждения" : "Warnings") {
                        ForEach(trace.warnings.indices, id: \.self) { idx in
                            let w = trace.warnings[idx]
                            VStack(alignment: .leading, spacing: 4) {
                                Text(w.message)
                                    .font(.subheadline)
                                Text(w.code)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }

                if !trace.steps.isEmpty {
                    Section(isRU ? "Как это посчитано (шаги и формулы)" : "How It Was Calculated") {
                        ForEach(trace.steps.indices, id: \.self) { idx in
                            let step = trace.steps[idx]
                            VStack(alignment: .leading, spacing: 5) {
                                Text("\(idx + 1). \(step.description)")
                                    .font(.subheadline.weight(.semibold))
                                Text(step.equation)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                Text("→ \(step.resultDisplay)")
                                    .font(.subheadline.monospacedDigit().weight(.bold))
                                    .foregroundStyle(AppTheme.accent)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                if !trace.assumptions.isEmpty {
                    Section(isRU ? "Принятые допущения режима" : "Applied Assumptions") {
                        ForEach(trace.assumptions.indices, id: \.self) { idx in
                            let a = trace.assumptions[idx]
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(a.parameter)
                                        .font(.subheadline.bold())
                                    Spacer()
                                    Text(a.assumedValueDisplay)
                                        .font(.subheadline.monospacedDigit())
                                }
                                Text(a.justification)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(a.normativeBasis)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section(isRU ? "Исходные данные расчёта" : "Recorded Inputs") {
                    ForEach(trace.inputs.indices, id: \.self) { idx in
                        let item = trace.inputs[idx]
                        LabeledContent(item.label, value: item.valueDisplay)
                            .monospacedDigit()
                    }
                }

                Section(isRU ? "Источники и стандарты" : "Sources & Standards") {
                    ForEach(trace.sources.indices, id: \.self) { idx in
                        let src = trace.sources[idx]
                        VStack(alignment: .leading, spacing: 3) {
                            Text(src.documentCode)
                                .font(.subheadline.weight(.medium))
                            if let section = src.sectionOrPage {
                                Text(section)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Text(src.sourceId)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    DisclosureGroup(isRU ? "Технические данные аудита" : "Technical Audit Metadata") {
                        LabeledContent(isRU ? "Модуль" : "Module", value: trace.moduleId.rawValue)
                        LabeledContent(isRU ? "Режим" : "Mode", value: trace.mode.rawValue)
                        if let backend = trace.thermoBackend {
                            LabeledContent(isRU ? "Движок свойств" : "Thermo Backend", value: backend)
                        }
                        LabeledContent("Trace ID", value: trace.traceId.uuidString)
                            .font(.caption2.monospaced())
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(isRU ? "Как это посчитано" : "Calculation Breakdown")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(isRU ? "Готово" : "Done") { dismiss() }
                }
            }
        }
    }
}
