import CalculationCore
import CoreUnits
import SwiftUI
import ThermoEngine

/// Explicit `bar(a)` / `bar(g)` pressure input field bound to active `AtmosphericReference`.
/// Never performs raw arithmetic in UI: all conversions go through `CoreUnits`.
public struct PressureInputField: View {
    public let title: String
    @Binding public var valueText: String
    @Binding public var scale: PressureDisplayScale
    public let atmosphericReference: AtmosphericReference
    public let isRequiredError: Bool

    public init(
        title: String,
        valueText: Binding<String>,
        scale: Binding<PressureDisplayScale>,
        atmosphericReference: AtmosphericReference,
        isRequiredError: Bool = false
    ) {
        self.title = title
        self._valueText = valueText
        self._scale = scale
        self.atmosphericReference = atmosphericReference
        self.isRequiredError = isRequiredError
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                HelpInfoButton(
                    title: "bar(a) / bar(g)",
                    summary: "bar(g) — избыточное давление, которое показывает обычный манометр (на улице = 0). bar(a) — абсолютное давление с учётом атмосферы (на уровне моря = bar(g) + 1.01325).",
                    typicalRange: "P_atm ≈ 1.01325 bar(a) на уровне моря",
                    engineeringNote: "Все термодинамические таблицы и CoolProp всегда считают в абсолютном давлении bar(a)."
                )
                Spacer()
                Picker("", selection: Binding(
                    get: { scale },
                    set: { newScale in
                        convertDisplayedValue(to: newScale)
                        scale = newScale
                    }
                )) {
                    ForEach(PressureDisplayScale.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
            }

            HStack {
                TextField("0.000", text: $valueText)
                    .keyboardType(.numbersAndPunctuation)
                    .monospacedDigit()
                    .textFieldStyle(.roundedBorder)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(isRequiredError ? Color.red : Color.clear, lineWidth: 1.5)
                    )

                Text(scale.rawValue)
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(scale == .absoluteBar ? Color.blue.opacity(0.12) : Color.teal.opacity(0.12))
                    .foregroundStyle(scale == .absoluteBar ? .blue : .teal)
                    .clipShape(Capsule())
            }

            Text(
                String(
                    format: "P_atm = %.5f bar(a)",
                    atmosphericReference.pressure.value(in: .bar)
                )
            )
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private func convertDisplayedValue(to newScale: PressureDisplayScale) {
        guard newScale != scale,
              let raw = Double(valueText.replacingOccurrences(of: ",", with: ".")),
              raw.isFinite else {
            return
        }
        do {
            switch (scale, newScale) {
            case (.absoluteBar, .gaugeBar):
                let absP = try AbsolutePressure.bar(raw)
                let gaugeP = absP.gauge(relativeTo: atmosphericReference)
                valueText = String(format: "%.3f", gaugeP.value(in: .bar))
            case (.gaugeBar, .absoluteBar):
                let gaugeP = try GaugePressure(value: raw, unit: .bar, reference: atmosphericReference)
                valueText = String(format: "%.3f", gaugeP.absolute.value(in: .bar))
            default:
                break
            }
        } catch {
            // Keep user input untouched if out of physical bounds; solver validation will report exact error.
        }
    }

    public static func parsePressure(
        text: String,
        scale: PressureDisplayScale,
        atmosphericReference: AtmosphericReference
    ) -> Pressure? {
        guard let raw = Double(text.replacingOccurrences(of: ",", with: ".")), raw.isFinite else {
            return nil
        }
        do {
            switch scale {
            case .absoluteBar:
                return .absolute(try AbsolutePressure.bar(raw))
            case .gaugeBar:
                return .gauge(try GaugePressure(value: raw, unit: .bar, reference: atmosphericReference))
            }
        } catch {
            return nil
        }
    }
}

/// Explicit `dew` (`Q=1`), `bubble` (`Q=0`), `midpoint` selector for refrigerant mixtures.
public struct TemperatureReferencePicker: View {
    @Binding public var reference: TemperatureReference
    public let refrigerant: Refrigerant
    public let isRU: Bool

    public init(reference: Binding<TemperatureReference>, refrigerant: Refrigerant, isRU: Bool) {
        self._reference = reference
        self.refrigerant = refrigerant
        self.isRU = isRU
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(isRU ? "Опорная температура смеси" : "Saturation Reference")
                    .font(.subheadline.weight(.medium))
                Spacer()
                if refrigerant.isZeotropic {
                    Text(isRU ? "Зеотроп (глайд)" : "Zeotropic")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.15))
                        .foregroundStyle(.orange)
                        .clipShape(Capsule())
                }
            }

            Picker("", selection: $reference) {
                Text("dew (Q=1)").tag(TemperatureReference.dewPoint)
                Text("bubble (Q=0)").tag(TemperatureReference.bubblePoint)
                Text("midpoint").tag(TemperatureReference.midpoint)
            }
            .pickerStyle(.segmented)
        }
    }
}

/// Numeric text field with optional red validation border for `.detailed` mode missing parameters.
public struct NumericQuantityField: View {
    public let label: String
    public let unit: String
    @Binding public var text: String
    public let isHighlightedError: Bool

    public init(label: String, unit: String, text: Binding<String>, isHighlightedError: Bool = false) {
        self.label = label
        self.unit = unit
        self._text = text
        self.isHighlightedError = isHighlightedError
    }

    public var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
            Spacer()
            TextField("—", text: $text)
                .keyboardType(.numbersAndPunctuation)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .textFieldStyle(.roundedBorder)
                .frame(width: 110)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isHighlightedError ? Color.red : Color.clear, lineWidth: 1.5)
                )
            Text(unit)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 44, alignment: .leading)
        }
    }
}
