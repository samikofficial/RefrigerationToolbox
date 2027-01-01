import CalculationCore
import CoreUnits
import ReportEngine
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
    public let isRU: Bool

    public init(
        title: String,
        valueText: Binding<String>,
        scale: Binding<PressureDisplayScale>,
        atmosphericReference: AtmosphericReference,
        isRequiredError: Bool = false,
        isRU: Bool = true
    ) {
        self.title = title
        self._valueText = valueText
        self._scale = scale
        self.atmosphericReference = atmosphericReference
        self.isRequiredError = isRequiredError
        self.isRU = isRU
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                HelpInfoButton(help: EngineeringHelpCatalog.pressureScale, isRU: isRU)
                Spacer()
                Picker("", selection: Binding(
                    get: { scale },
                    set: { newScale in
                        convertDisplayedValue(to: newScale)
                        scale = newScale
                    }
                )) {
                    Text(isRU ? "изб." : "bar(g)").tag(PressureDisplayScale.gaugeBar)
                    Text(isRU ? "абс." : "bar(a)").tag(PressureDisplayScale.absoluteBar)
                }
                .pickerStyle(.segmented)
                .frame(width: 132)
            }

            HStack {
                TextField("0.000", text: $valueText)
                    .keyboardType(.numbersAndPunctuation)
                    .monospacedDigit()
                    .textFieldStyle(.roundedBorder)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(isRequiredError ? AppTheme.statusBlocked : Color.clear, lineWidth: 1.5)
                    )

                Text(shortScaleBadge(scale))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(scale == .absoluteBar ? Color.blue.opacity(0.12) : Color.teal.opacity(0.12))
                    .foregroundStyle(scale == .absoluteBar ? .blue : .teal)
                    .clipShape(Capsule())
            }

            let atmRU = EngineeringFormatting.formatNumber(atmosphericReference.pressure.value(in: .bar), decimals: 3, language: .ru)
            let atmEN = EngineeringFormatting.formatNumber(atmosphericReference.pressure.value(in: .bar), decimals: 5, language: .en)
            Text(
                isRU
                    ? "Атмосфера: \(atmRU) бар (абс.) • Манометр показывает изб. (0 на воздухе)"
                    : "P_atm = \(atmEN) bar(a) • Gauge reads 0 in open air"
            )
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private func shortScaleBadge(_ s: PressureDisplayScale) -> String {
        switch s {
        case .gaugeBar: return isRU ? "бар (изб.)" : "bar(g)"
        case .absoluteBar: return isRU ? "бар (абс.)" : "bar(a)"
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
                valueText = EngineeringFormatting.formatNumber(gaugeP.value(in: .bar), decimals: 3, language: .en)
            case (.gaugeBar, .absoluteBar):
                let gaugeP = try GaugePressure(value: raw, unit: .bar, reference: atmosphericReference)
                valueText = EngineeringFormatting.formatNumber(gaugeP.absolute.value(in: .bar), decimals: 3, language: .en)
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
            HStack(spacing: 6) {
                Text(isRU ? "Опорная температура смеси" : "Saturation Reference")
                    .font(.subheadline.weight(.medium))
                HelpInfoButton(help: EngineeringHelpCatalog.temperatureReference, isRU: isRU)
                Spacer()
                if refrigerant.isZeotropic {
                    Text(isRU ? "Смесь (глайд)" : "Zeotropic")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(AppTheme.statusWarning.opacity(0.15))
                        .foregroundStyle(AppTheme.statusWarning)
                        .clipShape(Capsule())
                }
            }

            Picker("", selection: $reference) {
                Text(isRU ? "Пар (dew)" : "dew (Q=1)").tag(TemperatureReference.dewPoint)
                Text(isRU ? "Жидкость" : "bubble (Q=0)").tag(TemperatureReference.bubblePoint)
                Text(isRU ? "Средняя" : "midpoint").tag(TemperatureReference.midpoint)
            }
            .pickerStyle(.segmented)

            if refrigerant.isZeotropic {
                Text(
                    isRU
                        ? "Перегрев (SH) считают от пара (dew), переохлаждение (SC) — от жидкости (bubble)."
                        : "Superheat (SH) uses dew point; subcooling (SC) uses bubble point."
                )
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
    }
}

/// Numeric text field with optional subtitle, contextual `(?)` help sheet,
/// and red validation border for `.detailed` mode missing parameters.
public struct NumericQuantityField: View {
    public let label: String
    public let unit: String
    @Binding public var text: String
    public let isHighlightedError: Bool
    public let subtitle: String?
    public let help: ParameterHelp?
    public let isRU: Bool

    public init(
        label: String,
        unit: String,
        text: Binding<String>,
        isHighlightedError: Bool = false,
        subtitle: String? = nil,
        help: ParameterHelp? = nil,
        isRU: Bool = true
    ) {
        self.label = label
        self.unit = unit
        self._text = text
        self.isHighlightedError = isHighlightedError
        self.subtitle = subtitle
        self.help = help
        self.isRU = isRU
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(label)
                        .font(.subheadline)
                    if let help {
                        HelpInfoButton(help: help, isRU: isRU)
                    }
                }
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 6)
            TextField("—", text: $text)
                .keyboardType(.numbersAndPunctuation)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .textFieldStyle(.roundedBorder)
                .frame(width: 102)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isHighlightedError ? AppTheme.statusBlocked : Color.clear, lineWidth: 1.5)
                )
            Text(unit)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 40, alignment: .leading)
        }
    }
}
