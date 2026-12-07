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
                Section(isRU ? "Метаданные расчёта" : "Calculation Metadata") {
                    LabeledContent("Module", value: trace.moduleId.rawValue)
                    LabeledContent(isRU ? "Режим" : "Mode", value: trace.mode.rawValue)
                    if let backend = trace.thermoBackend {
                        LabeledContent("Thermo Backend", value: backend)
                    }
                    LabeledContent("Trace ID", value: trace.traceId.uuidString)
                        .font(.caption.monospaced())
                }

                if !trace.blockers.isEmpty {
                    Section(isRU ? "Блокировки (Blockers)" : "Blockers") {
                        ForEach(trace.blockers.indices, id: \.self) { idx in
                            let b = trace.blockers[idx]
                            VStack(alignment: .leading, spacing: 4) {
                                Text(b.code)
                                    .font(.caption.monospaced().bold())
                                    .foregroundStyle(.red)
                                Text(b.message)
                                    .font(.subheadline)
                            }
                        }
                    }
                }

                if !trace.warnings.isEmpty {
                    Section(isRU ? "Предупреждения (Warnings)" : "Warnings") {
                        ForEach(trace.warnings.indices, id: \.self) { idx in
                            let w = trace.warnings[idx]
                            VStack(alignment: .leading, spacing: 4) {
                                Text(w.code)
                                    .font(.caption.monospaced().bold())
                                    .foregroundStyle(.orange)
                                Text(w.message)
                                    .font(.subheadline)
                            }
                        }
                    }
                }

                if !trace.assumptions.isEmpty {
                    Section(isRU ? "Допущения Быстрого режима" : "Fast Mode Assumptions") {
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

                Section(isRU ? "Исходные данные" : "Recorded Inputs") {
                    ForEach(trace.inputs.indices, id: \.self) { idx in
                        let item = trace.inputs[idx]
                        LabeledContent(item.label, value: item.valueDisplay)
                            .monospacedDigit()
                    }
                }

                if !trace.steps.isEmpty {
                    Section(isRU ? "Шаги и формулы" : "Formula Steps") {
                        ForEach(trace.steps.indices, id: \.self) { idx in
                            let step = trace.steps[idx]
                            VStack(alignment: .leading, spacing: 4) {
                                Text("[\(step.formulaId)] \(step.description)")
                                    .font(.subheadline.weight(.semibold))
                                Text(step.equation)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                Text("⇒ \(step.resultDisplay)")
                                    .font(.caption.monospacedDigit().bold())
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section(isRU ? "Источники данных" : "Data Sources") {
                    ForEach(trace.sources.indices, id: \.self) { idx in
                        let src = trace.sources[idx]
                        VStack(alignment: .leading, spacing: 3) {
                            Text(src.sourceId)
                                .font(.caption.monospaced().bold())
                            Text(src.documentCode)
                                .font(.subheadline)
                            if let section = src.sectionOrPage {
                                Text(section)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if let sha = src.sha256 {
                                Text("SHA-256: \(sha)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(isRU ? "Трассировка и источники" : "Trace & Sources")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(isRU ? "Готово" : "Done") { dismiss() }
                }
            }
        }
    }
}
