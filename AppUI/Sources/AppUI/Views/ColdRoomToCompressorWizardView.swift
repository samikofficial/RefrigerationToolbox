import CalculationCore
import CoreUnits
import EquipmentDatabase
import SwiftUI
import ThermoEngine

/// Danfoss Coolselector2-style end-to-end wizard:
/// user enters cold room parameters (Short or Detailed) → M02 computes required cooling load `Q₀`
/// → M01 computes cycle duty → verified BITZER compressors are ranked right below.
public struct ColdRoomToCompressorWizardView: View {
    private struct WizardOutcome {
        let loadResult: CalculationResult<M02ColdRoomOutput>?
        let cycleResult: CalculationResult<M01CycleOutput>?
        let matches: [CompressorQuickSelectorView.MatchedCompressor]
        let t0C: Double?
        let tcC: Double?
        let errorMessage: String?
    }

    @Environment(AppEnvironment.self) private var env

    @State private var isDetailed: Bool = false
    @State private var lengthText: String = "6.0"
    @State private var widthText: String = "4.0"
    @State private var heightText: String = "3.0"
    @State private var chamberTempText: String = "0"
    @State private var ambientTempText: String = "32"
    @State private var refrigerant: Refrigerant = .R448A

    // Detailed mode fields
    @State private var insulationMMText: String = "100"
    @State private var dailyTurnoverText: String = "1500"
    @State private var storedMassText: String = "8000"
    @State private var incomingTempText: String = "18"
    @State private var deltaTEvapText: String = "7"
    @State private var deltaTCondText: String = "12"

    @State private var outcome: WizardOutcome?

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                Picker("", selection: $isDetailed) {
                    Text(isRU ? "Кратко" : "Quick").tag(false)
                    Text(isRU ? "Подробно" : "Detailed").tag(true)
                }
                .pickerStyle(.segmented)

                // Card 1: Room Geometry
                VStack(alignment: .leading, spacing: 14) {
                    Label(isRU ? "Габариты камеры" : "Room Dimensions", systemImage: "cube")
                        .font(.headline)

                    HStack(spacing: 10) {
                        compactField(label: isRU ? "Длина (м)" : "Length (m)", text: $lengthText)
                        compactField(label: isRU ? "Ширина (м)" : "Width (m)", text: $widthText)
                        compactField(label: isRU ? "Высота (м)" : "Height (m)", text: $heightText)
                    }
                }
                .engineeringCard()

                // Card 2: Temperatures & Refrigerant
                VStack(alignment: .leading, spacing: 14) {
                    Label(isRU ? "Режим и хладагент" : "Operating Mode & Refrigerant", systemImage: "thermometer.snowflake")
                        .font(.headline)

                    inputRow(title: isRU ? "В камере" : "Chamber Air", unit: "°C", text: $chamberTempText)
                    Divider()
                    inputRow(title: isRU ? "Снаружи" : "Ambient Air", unit: "°C", text: $ambientTempText)
                    Divider()
                    HStack {
                        Text(isRU ? "Хладагент" : "Refrigerant")
                            .font(.subheadline)
                        Spacer()
                        Picker("", selection: $refrigerant) {
                            ForEach(Refrigerant.allCases, id: \.self) { ref in
                                Text(ref.rawValue).tag(ref)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(AppTheme.accent)
                    }
                }
                .engineeringCard()

                // Detailed Card (only when user taps Подробно)
                if isDetailed {
                    VStack(alignment: .leading, spacing: 14) {
                        Label(isRU ? "Изоляция, продукт и ΔT" : "Insulation, Product & ΔT", systemImage: "slider.horizontal.3")
                            .font(.headline)

                        inputRow(title: isRU ? "Толщина ППУ" : "Insulation", unit: isRU ? "мм" : "mm", text: $insulationMMText)
                        Divider()
                        inputRow(title: isRU ? "Суточный оборот" : "Daily Turnover", unit: isRU ? "кг" : "kg", text: $dailyTurnoverText)
                        Divider()
                        inputRow(title: isRU ? "Масса хранения" : "Stored Mass", unit: isRU ? "кг" : "kg", text: $storedMassText)
                        Divider()
                        inputRow(title: isRU ? "Т поступления продукта" : "Product In Temp", unit: "°C", text: $incomingTempText)
                        Divider()
                        inputRow(title: isRU ? "ΔT испарителя" : "Evap ΔT", unit: "ΔK", text: $deltaTEvapText)
                        Divider()
                        inputRow(title: isRU ? "ΔT конденсатора" : "Cond ΔT", unit: "ΔK", text: $deltaTCondText)
                    }
                    .engineeringCard()
                }

                // Action Button
                Button {
                    outcome = Self.evaluate(
                        env: env,
                        lengthText: lengthText,
                        widthText: widthText,
                        heightText: heightText,
                        chamberTempText: chamberTempText,
                        ambientTempText: ambientTempText,
                        refrigerant: refrigerant,
                        insulationMMText: insulationMMText,
                        dailyTurnoverText: dailyTurnoverText,
                        storedMassText: storedMassText,
                        incomingTempText: incomingTempText,
                        deltaTEvapText: deltaTEvapText,
                        deltaTCondText: deltaTCondText,
                        isRU: isRU
                    )
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "bolt.fill")
                        Text(isRU ? "Рассчитать и подобрать компрессор" : "Calculate & Select Compressor")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(AppTheme.heroGradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                if let outcome {
                    resultSection(outcome: outcome, isRU: isRU)
                }
            }
            .padding(AppTheme.cardPadding)
        }
        .background(AppTheme.pageBackground)
        .navigationTitle(isRU ? "Камера → Компрессор" : "Room → Compressor")
        .navigationBarTitleDisplayMode(.large)
    }

    @ViewBuilder
    private func compactField(label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .font(.body.monospacedDigit().weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(AppTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func inputRow(title: String, unit: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.subheadline)
            Spacer()
            TextField("0", text: text)
                .keyboardType(.numbersAndPunctuation)
                .multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit().weight(.semibold))
                .frame(width: 84)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(unit)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .leading)
        }
    }

    @ViewBuilder
    private func resultSection(outcome: WizardOutcome, isRU: Bool) -> some View {
        if let err = outcome.errorMessage {
            Label(err, systemImage: "xmark.octagon.fill")
                .font(.subheadline)
                .foregroundStyle(AppTheme.statusBlocked)
                .engineeringCard()
        } else if let loadRes = outcome.loadResult, loadRes.status != .blocked, let loadOut = loadRes.output {
            // Hero Result Card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(isRU ? "Требуемая холодопроизводительность" : "Required Cooling Capacity")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    if let t0 = outcome.t0C, let tc = outcome.tcC {
                        Text(String(format: "t₀=%.0f° / tc=%.0f°", t0, tc))
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
                Text(String(format: "%.2f %@", loadOut.requiredEquipmentCapacity.value(in: .kilowatt), isRU ? "кВт" : "kW"))
                    .font(.largeTitle.monospacedDigit().bold())
                    .foregroundStyle(.white)

                HStack(spacing: 16) {
                    miniStat(label: isRU ? "Огражд." : "Envelope", value: loadOut.q1Transmission.value(in: .kilowatt))
                    miniStat(label: isRU ? "Продукт" : "Product", value: loadOut.q2ProductCooling.value(in: .kilowatt))
                    miniStat(label: isRU ? "Инфильтр." : "Infiltr.", value: loadOut.q3Infiltration.value(in: .kilowatt))
                    miniStat(label: isRU ? "Внутр." : "Internal", value: loadOut.q4Operational.value(in: .kilowatt))
                }
            }
            .padding(AppTheme.cardPadding)
            .background(AppTheme.heroGradient)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))

            // Matched BITZER Compressors
            VStack(alignment: .leading, spacing: 10) {
                Text(
                    isRU
                        ? "Рекомендуемые компрессоры BITZER (\(outcome.matches.count))"
                        : "Recommended BITZER Compressors (\(outcome.matches.count))"
                )
                .font(.headline)

                if outcome.matches.isEmpty {
                    Text(
                        isRU
                            ? "Нет одиночной модели в каталоге под эту нагрузку."
                            : "No single catalog model covers this cooling load."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .engineeringCard()
                } else {
                    ForEach(outcome.matches) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(item.record.manufacturer.rawValue) \(item.record.model)")
                                        .font(.headline)
                                    Text(item.record.series)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(String(format: "+%.0f%%", item.reservePercent))
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(AppTheme.accentTeal.opacity(0.14))
                                    .foregroundStyle(AppTheme.accentTeal)
                                    .clipShape(Capsule())
                            }
                            HStack(spacing: 14) {
                                Text(String(format: "Vₕ: %.1f m³/h", item.displacementM3H))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                if let iMax = item.record.maxOperatingCurrent {
                                    Text(String(format: "I_max: %.1f A", iMax.value(in: .ampere)))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                if let oil = item.record.oilType {
                                    Text(oil)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .engineeringCard()
                    }
                }
            }

            // Calm Assumptions & Provenance
            DisclosureGroup(isRU ? "Допущения и источники" : "Assumptions & Sources") {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(loadRes.trace.assumptions.indices, id: \.self) { idx in
                        let a = loadRes.trace.assumptions[idx]
                        Text("• \(a.parameter): \(a.assumedValueDisplay)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    if let cyc = outcome.cycleResult {
                        ForEach(cyc.trace.sources.indices, id: \.self) { idx in
                            let s = cyc.trace.sources[idx]
                            Text("• \(s.documentCode) (\(s.sourceId))")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.top, 6)
            }
            .font(.caption.weight(.medium))
            .tint(.secondary)
            .engineeringCard()
        }
    }

    @ViewBuilder
    private func miniStat(label: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
            Text(String(format: "%.2f", value))
                .font(.caption.monospacedDigit().bold())
                .foregroundStyle(.white)
        }
    }

    // MARK: - Calculation Helper (outside @ViewBuilder)

    private static func evaluate(
        env: AppEnvironment,
        lengthText: String,
        widthText: String,
        heightText: String,
        chamberTempText: String,
        ambientTempText: String,
        refrigerant: Refrigerant,
        insulationMMText: String,
        dailyTurnoverText: String,
        storedMassText: String,
        incomingTempText: String,
        deltaTEvapText: String,
        deltaTCondText: String,
        isRU: Bool
    ) -> WizardOutcome {
        guard let lVal = parse(lengthText), lVal > 0,
              let wVal = parse(widthText), wVal > 0,
              let hVal = parse(heightText), hVal > 0,
              let tCh = parse(chamberTempText),
              let tAmb = parse(ambientTempText),
              let insMM = parse(insulationMMText), insMM > 0,
              let turnover = parse(dailyTurnoverText), turnover >= 0,
              let stored = parse(storedMassText), stored >= 0,
              let tIn = parse(incomingTempText),
              let dTEvap = parse(deltaTEvapText), dTEvap > 0,
              let dTCond = parse(deltaTCondText), dTCond > 0 else {
            return WizardOutcome(
                loadResult: nil,
                cycleResult: nil,
                matches: [],
                t0C: nil,
                tcC: nil,
                errorMessage: isRU ? "Проверьте введённые числа (размеры и ΔT должны быть > 0)." : "Check numeric inputs (dimensions & ΔT must be > 0)."
            )
        }

        do {
            let product = ProductThermalSpec(
                name: isRU ? "Охлаждённый продукт (стандарт)" : "Chilled Product (standard)",
                specificHeatAboveFreezing: try SpecificHeatCapacity(value: 3.18, unit: .kilojoulePerKgK),
                specificHeatBelowFreezing: try SpecificHeatCapacity(value: 1.72, unit: .kilojoulePerKgK),
                freezingPoint: try Temperature.celsius(-1.7),
                latentHeatOfFreezing: try Enthalpy.kJPerKg(232.0),
                respirationHeatPerTonne: nil,
                sourceId: "gost-product-meat-v1"
            )
            let loadInput = M02ColdRoomInput(
                mode: .fast,
                length: try Length.meter(lVal),
                width: try Length.meter(wVal),
                height: try Length.meter(hVal),
                chamberAirTemp: try Temperature.celsius(tCh),
                chamberRelativeHumidity: try Percentage(percent: 85.0),
                ambientTemp: try Temperature.celsius(tAmb),
                ambientRelativeHumidity: try Percentage(percent: 60.0),
                insulationThickness: try Length.millimeter(insMM),
                insulationThermalConductivity: nil,
                productDailyTurnover: try Mass.kg(turnover),
                storedProductMass: try Mass.kg(stored),
                productIncomingTemp: try Temperature.celsius(tIn),
                productTargetTemp: try Temperature.celsius(tCh),
                productSpec: product,
                atmosphericReference: env.unitPreferences.atmosphericReference,
                lightingPower: try ElectricalPower.kW(0.24),
                evaporatorFanPower: try ElectricalPower.kW(0.50)
            )
            let loadRes = M02ColdRoomLoadCalculator.calculate(input: loadInput)
            guard loadRes.status != .blocked, let loadOut = loadRes.output else {
                return WizardOutcome(loadResult: loadRes, cycleResult: nil, matches: [], t0C: nil, tcC: nil, errorMessage: nil)
            }

            let t0C = tCh - dTEvap
            let tcC = tAmb + dTCond
            let cycInput = M01CycleInput(
                mode: .fast,
                refrigerant: refrigerant,
                evaporationSpec: .temperature(try Temperature.celsius(t0C), reference: .dewPoint),
                condensationSpec: .temperature(try Temperature.celsius(tcC), reference: .dewPoint),
                usefulSuperheat: try TemperatureDelta.kelvinDelta(7.0),
                subcooling: try TemperatureDelta.kelvinDelta(3.0),
                targetCoolingCapacity: loadOut.requiredEquipmentCapacity,
                isentropicEfficiency: try Percentage(percent: 70.0),
                electromechanicalEfficiency: try Percentage(percent: 90.0),
                atmosphericReference: env.unitPreferences.atmosphericReference
            )
            let cycRes = M01CycleCalculator.calculate(input: cycInput, thermo: env.thermo)
            var matches: [CompressorQuickSelectorView.MatchedCompressor] = []
            if cycRes.status != .blocked, let cycOut = cycRes.output, let vSuc = cycOut.suctionVolumeFlow {
                matches = CompressorQuickSelectorView.matchCompressors(
                    env: env,
                    suctionVolumeM3H: vSuc.value(in: .cubicMetersPerHour)
                )
            }
            return WizardOutcome(
                loadResult: loadRes,
                cycleResult: cycRes,
                matches: matches,
                t0C: t0C,
                tcC: tcC,
                errorMessage: nil
            )
        } catch {
            return WizardOutcome(loadResult: nil, cycleResult: nil, matches: [], t0C: nil, tcC: nil, errorMessage: error.localizedDescription)
        }
    }

    private static func parse(_ raw: String) -> Double? {
        Double(raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "."))
    }
}
