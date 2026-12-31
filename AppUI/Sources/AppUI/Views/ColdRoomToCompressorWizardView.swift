import CalculationCore
import CoreUnits
import EquipmentDatabase
import SwiftUI
import ThermoEngine

/// Danfoss Coolselector2-style end-to-end wizard:
/// user enters cold room parameters (Quick or Detailed) → M02 computes required cooling load `Q₀`
/// using real `foodPropertiesDataset` (zero fabricated citations) → M01 computes cycle duty
/// → refrigerant-compatible catalog candidates are screened strictly by `Vₕ ≥ V_suc`.
public struct ColdRoomToCompressorWizardView: View {
    private struct WizardOutcome {
        let loadResult: CalculationResult<M02ColdRoomOutput>?
        let cycleResult: CalculationResult<M01CycleOutput>?
        let matches: [CompressorQuickSelectorView.MatchedCompressor]
        let noSeriesForRefrigerant: Bool
        let t0C: Double?
        let tcC: Double?
        let assumptionsList: [String]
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
    @State private var selectedProductId: String = "beef_lean"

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
                    if let foods = env.foodPropertiesDataset, !foods.products.isEmpty {
                        Divider()
                        HStack {
                            Text(isRU ? "Продукт" : "Product")
                                .font(.subheadline)
                            Spacer()
                            Picker("", selection: $selectedProductId) {
                                ForEach(foods.products, id: \.productId) { item in
                                    Text(isRU ? item.nameRU : item.nameEN).tag(item.productId)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(AppTheme.accent)
                        }
                    }
                }
                .engineeringCard()

                // Detailed Card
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
                        selectedProductId: selectedProductId,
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
                        Text(isRU ? "Рассчитать и подобрать" : "Calculate & Screen")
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .engineeringCard()
        } else if let loadRes = outcome.loadResult, loadRes.status == .blocked || loadRes.output == nil {
            VStack(alignment: .leading, spacing: 6) {
                Label(
                    isRU ? "Расчёт камеры (M02) заблокирован" : "Cold room load (M02) blocked",
                    systemImage: "xmark.octagon.fill"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.statusBlocked)
                ForEach(loadRes.blockers.indices, id: \.self) { idx in
                    Text("• \(loadRes.blockers[idx].code): \(loadRes.blockers[idx].message)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .engineeringCard()
        } else if let loadRes = outcome.loadResult, let loadOut = loadRes.output {
            // Hero Result Card (M02 load)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(isRU ? "Требуемая холодопроизводительность" : "Required Cooling Capacity")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    if let t0 = outcome.t0C, let tc = outcome.tcC {
                        Text(String(format: "t₀=%.0f° / tc=%.0f° (dew)", t0, tc))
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

            // M01 Cycle Blockers OR Screened Candidates
            if let cycRes = outcome.cycleResult, cycRes.status == .blocked || cycRes.output == nil {
                VStack(alignment: .leading, spacing: 6) {
                    Label(
                        isRU ? "Расчёт цикла (M01) заблокирован — подбор не выполнен" : "Cycle calculation (M01) blocked — screening suppressed",
                        systemImage: "xmark.octagon.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.statusBlocked)
                    ForEach(cycRes.blockers.indices, id: \.self) { idx in
                        Text("• \(cycRes.blockers[idx].code): \(cycRes.blockers[idx].message)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .engineeringCard()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            isRU
                                ? "Кандидаты Vₕ ≥ V_suc (\(outcome.matches.count))"
                                : "Candidates Vₕ ≥ V_suc (\(outcome.matches.count))"
                        )
                        .font(.headline)
                        Text(
                            isRU
                                ? "Необходимое условие Vₕ ≥ V_suc — реальное Q₀ и конверт не проверены (ηᵥ < 1)."
                                : "Necessary condition Vₕ ≥ V_suc only — actual Q₀ & envelope not verified (ηᵥ < 1)."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    if outcome.noSeriesForRefrigerant {
                        Text(
                            isRU
                                ? "В загруженном каталоге нет верифицированных серий для \(refrigerant.rawValue)."
                                : "No verified catalog series are bundled for \(refrigerant.rawValue)."
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .engineeringCard()
                    } else if outcome.matches.isEmpty {
                        Text(
                            isRU
                                ? "Нет одиночной совместимой модели с Vₕ ≥ V_suc."
                                : "No single compatible model satisfies Vₕ ≥ V_suc."
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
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
                                    Text(String(format: "Vₕ/Vₛ %.2f×", item.ratio))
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
                                Text(
                                    item.envelopeVerified
                                        ? (isRU ? "Границы сетки: подтверждены (\(item.sourceId), с. \(item.sourcePage))" : "Grid bounds: verified (\(item.sourceId), p. \(item.sourcePage))")
                                        : (isRU ? "Конверт: не верифицирован (\(item.sourceId), с. \(item.sourcePage))" : "Envelope: not verified (\(item.sourceId), p. \(item.sourcePage))")
                                )
                                    .font(.caption2)
                                    .foregroundStyle(item.envelopeVerified ? AppTheme.statusValid : .secondary)
                            }
                            .engineeringCard()
                        }
                    }
                }
            }

            // Full Transparent Assumptions & Sources (AGENTS.md §2.2 & §2.6)
            DisclosureGroup(isRU ? "Допущения и источники" : "Assumptions & Sources") {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(outcome.assumptionsList.indices, id: \.self) { idx in
                        Text("• \(outcome.assumptionsList[idx])")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(loadRes.trace.assumptions.indices, id: \.self) { idx in
                        let a = loadRes.trace.assumptions[idx]
                        Text("• M02 \(a.parameter): \(a.assumedValueDisplay)")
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
        selectedProductId: String,
        insulationMMText: String,
        dailyTurnoverText: String,
        storedMassText: String,
        incomingTempText: String,
        deltaTEvapText: String,
        deltaTCondText: String,
        isRU: Bool
    ) -> WizardOutcome {
        guard let foods = env.foodPropertiesDataset,
              let food = foods.products.first(where: { $0.productId == selectedProductId }) ?? foods.products.first else {
            return WizardOutcome(
                loadResult: nil,
                cycleResult: nil,
                matches: [],
                noSeriesForRefrigerant: false,
                t0C: nil,
                tcC: nil,
                assumptionsList: [],
                errorMessage: isRU ? "Справочник продуктов (food_thermal_properties_v1.json) не загружен." : "Food properties dataset (food_thermal_properties_v1.json) is not loaded."
            )
        }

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
                noSeriesForRefrigerant: false,
                t0C: nil,
                tcC: nil,
                assumptionsList: [],
                errorMessage: isRU ? "Проверьте введённые числа (размеры и ΔT должны быть > 0)." : "Check numeric inputs (dimensions & ΔT must be > 0)."
            )
        }

        do {
            let product = ProductThermalSpec(
                name: isRU ? food.nameRU : food.nameEN,
                specificHeatAboveFreezing: food.cpAboveFreezing,
                specificHeatBelowFreezing: food.cpBelowFreezing,
                freezingPoint: food.cryoscopicTemp,
                latentHeatOfFreezing: food.latentHeat,
                respirationHeatPerTonne: nil,
                sourceId: foods.header.sourceId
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
                return WizardOutcome(
                    loadResult: loadRes,
                    cycleResult: nil,
                    matches: [],
                    noSeriesForRefrigerant: false,
                    t0C: nil,
                    tcC: nil,
                    assumptionsList: [],
                    errorMessage: nil
                )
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
            let hasApprovedSeries = env.seriesApprovalsLoader?.hasAnyApprovedSeries(for: refrigerant.rawValue) ?? false
            var matches: [CompressorQuickSelectorView.MatchedCompressor] = []
            if cycRes.status != .blocked, let cycOut = cycRes.output, let vSuc = cycOut.suctionVolumeFlow {
                matches = CompressorQuickSelectorView.matchCompressors(
                    env: env,
                    refrigerant: refrigerant,
                    tEvapC: t0C,
                    tCondC: tcC,
                    suctionVolumeM3H: vSuc.value(in: .cubicMetersPerHour)
                )
            }
            let assumptions = isRU ? [
                "Продукт: \(food.nameRU) (источник: \(foods.header.sourceId); теплота дыхания не учтена).",
                "Камера (быстрый режим): ППУ \(insMM) мм, оборот \(turnover) кг/сут, хранение \(stored) кг, T_пост \(tIn) °C, RH 85%/60%, свет 0.24 кВт, вентиляторы 0.50 кВт.",
                "Цикл M01: ΔT_исп = \(dTEvap) ΔK, ΔT_конд = \(dTCond) ΔK, привязка dew point, SH = 7 ΔK, SC = 3 ΔK, η_is = 70 %, η_em = 90 %.",
                "Отбор строго по Vₕ ≥ V_suc (50 Гц) — реальное Q₀ не проверено (ηᵥ < 1)."
            ] : [
                "Product: \(food.nameEN) (source: \(foods.header.sourceId); respiration heat not included).",
                "Room (quick mode): insulation \(insMM) mm, turnover \(turnover) kg/d, stored \(stored) kg, T_in \(tIn) °C, RH 85%/60%, lighting 0.24 kW, fans 0.50 kW.",
                "M01 cycle: ΔT_evap = \(dTEvap) ΔK, ΔT_cond = \(dTCond) ΔK, dew point ref, SH = 7 ΔK, SC = 3 ΔK, η_is = 70%, η_em = 90%.",
                "Screened strictly by Vₕ ≥ V_suc (50 Hz) — actual Q₀ not verified (ηᵥ < 1)."
            ]
            return WizardOutcome(
                loadResult: loadRes,
                cycleResult: cycRes,
                matches: matches,
                noSeriesForRefrigerant: !hasApprovedSeries,
                t0C: t0C,
                tcC: tcC,
                assumptionsList: assumptions,
                errorMessage: nil
            )
        } catch {
            return WizardOutcome(
                loadResult: nil,
                cycleResult: nil,
                matches: [],
                noSeriesForRefrigerant: false,
                t0C: nil,
                tcC: nil,
                assumptionsList: [],
                errorMessage: error.localizedDescription
            )
        }
    }

    private static func parse(_ raw: String) -> Double? {
        Double(raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "."))
    }
}
