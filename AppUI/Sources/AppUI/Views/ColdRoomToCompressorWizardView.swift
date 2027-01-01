import CalculationCore
import CoreUnits
import EquipmentDatabase
import ReportEngine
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
        let roomTempC: Double?
        let t0C: Double?
        let tcC: Double?
        let evapRating: M04StandardRatingAssessment?
        let condRating: M04StandardRatingAssessment?
        let topCompressorSwitchgear: (label: String, mraA: Double, selection: M13SwitchgearSelection)?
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
    @State private var includeProductLoad: Bool = true
    @State private var selectedProductId: String = "beef_lean"

    // Detailed mode fields
    @State private var insulationMMText: String = "100"
    @State private var dailyTurnoverText: String = "1500"
    @State private var storedMassText: String = "8000"
    @State private var incomingTempText: String = "18"
    @State private var deltaTEvapText: String = "7"
    @State private var deltaTCondText: String = "12"

    @State private var outcome: WizardOutcome?
    @State private var exportedSections: [ReportSourceSection] = []
    @State private var showReportExportSheet: Bool = false
    @State private var reportExportError: String?
    private let autoEvaluate: Bool

    public init(autoEvaluate: Bool = false) {
        self.autoEvaluate = autoEvaluate
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                QuickGuideBanner(
                    title: isRU ? "Как рассчитать камеру" : "How to size a cold room",
                    steps: isRU
                        ? [
                            "Выберите тип камеры (охлаждение, морозильная, шоковая или овощи).",
                            "Укажите внутренние габариты и хладагент; загрузку продукта можно отключить.",
                            "Нажмите «Рассчитать и подобрать» — получите теплопритоки и список подходящих компрессоров."
                        ]
                        : [
                            "Select a chamber preset (chilled, freezer, blast, or produce).",
                            "Enter internal dimensions and refrigerant; product load is optional.",
                            "Tap Calculate & Screen to get the heat load breakdown and matching compressors."
                        ]
                )

                // Danfoss Coolselector-style chamber presets (8 practical regimes)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chamberPresetChip(title: isRU ? "Молочка +2°C" : "Dairy +2°C", temp: "2", insMM: "80", dT: "7")
                        chamberPresetChip(title: isRU ? "Охлаждение 0°C" : "Chilled 0°C", temp: "0", insMM: "80", dT: "7")
                        chamberPresetChip(title: isRU ? "Мясо/птица 0°C" : "Beef/Poultry 0°C", temp: "0", insMM: "80", dT: "6")
                        chamberPresetChip(title: isRU ? "Рыба −2°C" : "Fish −2°C", temp: "-2", insMM: "100", dT: "6")
                        chamberPresetChip(title: isRU ? "Овощи +4°C" : "Produce +4°C", temp: "4", insMM: "80", dT: "6")
                        chamberPresetChip(title: isRU ? "Цветы +6°C" : "Flowers +6°C", temp: "6", insMM: "60", dT: "6")
                        chamberPresetChip(title: isRU ? "Морозильная −18°C" : "Freezer −18°C", temp: "-18", insMM: "120", dT: "8")
                        chamberPresetChip(title: isRU ? "Шоковая −35°C" : "Blast −35°C", temp: "-35", insMM: "150", dT: "8")
                    }
                }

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
                    if !env.unitPreferences.favoriteRefrigerants.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(env.unitPreferences.favoriteRefrigerants, id: \.self) { ref in
                                    let isSelected = (refrigerant == ref)
                                    Button {
                                        AppHaptics.selection()
                                        refrigerant = ref
                                    } label: {
                                        Text(ref.rawValue)
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(isSelected ? AppTheme.accent : AppTheme.pageBackground)
                                            .foregroundStyle(isSelected ? .white : .primary)
                                            .clipShape(Capsule())
                                            .overlay(
                                                Capsule()
                                                    .strokeBorder(isSelected ? AppTheme.accent : AppTheme.subtleBorder, lineWidth: 1)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                                }
                            }
                        }
                    }
                    if let foods = env.foodPropertiesDataset, !foods.products.isEmpty {
                        Divider()
                        Toggle(isRU ? "Учитывать загрузку продукта" : "Include product load", isOn: $includeProductLoad)
                            .font(.subheadline)
                            .tint(AppTheme.accent)

                        if includeProductLoad {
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
                }
                .engineeringCard()

                // Detailed Card
                if isDetailed {
                    VStack(alignment: .leading, spacing: 14) {
                        Label(isRU ? "Изоляция, продукт и перепады температур" : "Insulation, Product & ΔT", systemImage: "slider.horizontal.3")
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Text(isRU ? "Толщина ППУ (мм)" : "Insulation (mm)")
                                    .font(.subheadline)
                                HelpInfoButton(
                                    title: isRU ? "Толщина теплоизоляции" : "Insulation thickness",
                                    summary: isRU
                                        ? "Сэндвич-панели ППУ (пенополиуретан) снижают приток тепла через стены, пол и потолок."
                                        : "Polyurethane panel thickness reduces heat transmission across walls, floor, and ceiling.",
                                    typicalRange: isRU ? "0 °C: 80 мм • -18 °C: 100–120 мм • -35 °C: 150 мм" : "0 °C: 80 mm • -18 °C: 100–120 mm"
                                )
                            }
                            HStack(spacing: 6) {
                                ForEach(["60", "80", "100", "120", "150"], id: \.self) { mm in
                                    Button {
                                        AppHaptics.selection()
                                        insulationMMText = mm
                                    } label: {
                                        Text(mm)
                                            .font(.caption.monospacedDigit().weight(.semibold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 7)
                                            .background(insulationMMText == mm ? AppTheme.accent : AppTheme.pageBackground)
                                            .foregroundStyle(insulationMMText == mm ? .white : .primary)
                                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(insulationMMText == mm ? .isSelected : [])
                                }
                            }
                        }
                        if includeProductLoad {
                            Divider()
                            inputRow(title: isRU ? "Суточный оборот" : "Daily Turnover", unit: isRU ? "кг" : "kg", text: $dailyTurnoverText)
                            Divider()
                            inputRow(title: isRU ? "Масса хранения" : "Stored Mass", unit: isRU ? "кг" : "kg", text: $storedMassText)
                            Divider()
                            inputRow(title: isRU ? "Т поступления продукта" : "Product In Temp", unit: "°C", text: $incomingTempText)
                        }
                        Divider()
                        inputRow(
                            title: isRU ? "Разность в испарителе" : "Evap ΔT",
                            unit: isRU ? "К" : "ΔK",
                            text: $deltaTEvapText,
                            helpTitle: isRU ? "Перепад температур в испарителе (ΔT)" : "Evaporator Temperature Difference (ΔT)",
                            helpSummary: isRU
                                ? "На сколько градусов температура кипения хладагента t₀ ниже температуры воздуха в камере. Определяет режим: t₀ = t_кам − ΔT."
                                : "Difference between cold room air temperature and evaporating temperature (t₀ = t_room − ΔT).",
                            helpRange: isRU ? "Охлаждение: 6–8 К • Заморозка: 7–10 К • Овощи (высокая влажность): 5–6 К" : "Chilled: 6–8 K • Freezer: 7–10 K • High RH produce: 5–6 K"
                        )
                        Divider()
                        inputRow(
                            title: isRU ? "Разность в конденсаторе" : "Cond ΔT",
                            unit: isRU ? "К" : "ΔK",
                            text: $deltaTCondText,
                            helpTitle: isRU ? "Перепад температур в конденсаторе (ΔT)" : "Condenser Temperature Difference (ΔT)",
                            helpSummary: isRU
                                ? "На сколько градусов температура конденсации tc выше температуры наружного воздуха. Определяет режим: tc = t_окр + ΔT."
                                : "Difference between condensing temperature and ambient air temperature (tc = t_amb + ΔT).",
                            helpRange: isRU ? "Воздушный конденсатор: 10–15 К • Водяной: 5–10 К" : "Air-cooled: 10–15 K • Water-cooled: 5–10 K"
                        )
                    }
                    .engineeringCard()
                }

                // Action Button
                Button {
                    AppHaptics.impactLight()
                    reportExportError = nil
                    outcome = Self.evaluate(
                        env: env,
                        lengthText: lengthText,
                        widthText: widthText,
                        heightText: heightText,
                        chamberTempText: chamberTempText,
                        ambientTempText: ambientTempText,
                        refrigerant: refrigerant,
                        includeProductLoad: includeProductLoad,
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
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isRU ? "Подбор камеры" : "Cold Room Wizard")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    AppHaptics.selection()
                    resetToDefaults()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .accessibilityLabel(isRU ? "Сбросить параметры камеры" : "Reset cold room inputs")
            }
        }
        .onAppear {
            if autoEvaluate && outcome == nil {
                outcome = Self.evaluate(
                    env: env,
                    lengthText: lengthText,
                    widthText: widthText,
                    heightText: heightText,
                    chamberTempText: chamberTempText,
                    ambientTempText: ambientTempText,
                    refrigerant: refrigerant,
                    includeProductLoad: includeProductLoad,
                    selectedProductId: selectedProductId,
                    insulationMMText: insulationMMText,
                    dailyTurnoverText: dailyTurnoverText,
                    storedMassText: storedMassText,
                    incomingTempText: incomingTempText,
                    deltaTEvapText: deltaTEvapText,
                    deltaTCondText: deltaTCondText,
                    isRU: isRU
                )
            }
        }
        .sheet(isPresented: $showReportExportSheet) {
            if !exportedSections.isEmpty {
                DiagnosticReportExportSheet(
                    sections: exportedSections,
                    reportTitle: isRU ? "Расчёт холодильной камеры (M02 + M01)" : "Cold Room Sizing Dossier (M02 + M01)",
                    fileIdentifier: "cold-room-wizard"
                )
            }
        }
    }

    private func buildWizardReportSections(outcome: WizardOutcome, isRU: Bool) -> (sections: [ReportSourceSection], errors: [String]) {
        var result: [ReportSourceSection] = []
        var errors: [String] = []
        if let loadRes = outcome.loadResult {
            do {
                let m02 = try ReportSectionAdapter.adaptM02(
                    loadRes,
                    sectionId: "sec-wizard-m02",
                    title: isRU ? "Холодильная камера — теплопритоки M02" : "Cold Room — Heat Load M02"
                )
                result.append(m02)
            } catch {
                errors.append("M02: \(EngineeringFormatting.localizedError(error, isRU: isRU))")
            }
        }
        if let cycleRes = outcome.cycleResult {
            do {
                let m01 = try ReportSectionAdapter.adaptM01(
                    cycleRes,
                    sectionId: "sec-wizard-m01",
                    title: isRU ? "Холодильная камера — цикл M01" : "Cold Room — Cycle M01",
                    atmosphericReference: env.unitPreferences.atmosphericReference
                )
                result.append(m01)
            } catch {
                errors.append("M01: \(EngineeringFormatting.localizedError(error, isRU: isRU))")
            }
        }
        return (result, errors)
    }

    private func resetToDefaults() {
        isDetailed = false
        lengthText = "6.0"
        widthText = "4.0"
        heightText = "3.0"
        chamberTempText = "0"
        ambientTempText = "32"
        refrigerant = .R448A
        includeProductLoad = true
        selectedProductId = "beef_lean"
        insulationMMText = "100"
        dailyTurnoverText = "1500"
        storedMassText = "8000"
        incomingTempText = "18"
        deltaTEvapText = "7"
        deltaTCondText = "12"
        outcome = nil
        exportedSections = []
        reportExportError = nil
    }

    @ViewBuilder
    private func chamberPresetChip(title: String, temp: String, insMM: String, dT: String) -> some View {
        let isActive = chamberTempText == temp && insulationMMText == insMM && deltaTEvapText == dT
        Button {
            AppHaptics.selection()
            chamberTempText = temp
            insulationMMText = insMM
            deltaTEvapText = dT
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isActive ? AppTheme.accent : AppTheme.cardBackground)
                .foregroundStyle(isActive ? .white : .primary)
                .clipShape(Capsule())
                .overlay(
                    Capsule().strokeBorder(isActive ? AppTheme.accent : AppTheme.subtleBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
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
    private func inputRow(
        title: String,
        unit: String,
        text: Binding<String>,
        helpTitle: String? = nil,
        helpSummary: String? = nil,
        helpRange: String? = nil
    ) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.subheadline)
            if let helpTitle, let helpSummary {
                HelpInfoButton(title: helpTitle, summary: helpSummary, typicalRange: helpRange)
            }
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
                    isRU ? "Расчёт камеры заблокирован" : "Cold room load blocked",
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
                let lang: ReportLanguage = isRU ? .ru : .en
                HStack {
                    Text(isRU ? "Требуемая холодопроизводительность" : "Required Cooling Capacity")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    if let t0 = outcome.t0C, let tc = outcome.tcC {
                        let t0Str = EngineeringFormatting.formatNumber(t0, decimals: 0, language: lang)
                        let tcStr = EngineeringFormatting.formatNumber(tc, decimals: 0, language: lang)
                        Text(
                            isRU
                                ? "t₀ = \(t0Str) °C / tc = \(tcStr) °C (роса)"
                                : "t₀=\(t0Str)° / tc=\(tcStr)° (dew)"
                        )
                        .font(.caption.monospacedDigit().weight(.medium))
                        .foregroundStyle(.white.opacity(0.9))
                    }
                }
                let qReqStr = EngineeringFormatting.formatNumber(loadOut.requiredEquipmentCapacity.value(in: .kilowatt), decimals: 2, language: lang)
                Text("\(qReqStr) \(isRU ? "кВт" : "kW")")
                    .font(.largeTitle.monospacedDigit().bold())
                    .foregroundStyle(.white)

                HStack(spacing: 16) {
                    miniStat(label: isRU ? "Огражд." : "Walls", value: loadOut.q1Transmission.value(in: .kilowatt), isRU: isRU)
                    miniStat(label: isRU ? "Продукт" : "Product", value: loadOut.q2ProductCooling.value(in: .kilowatt), isRU: isRU)
                    miniStat(label: isRU ? "Инфильтр." : "Infiltr.", value: loadOut.q3Infiltration.value(in: .kilowatt), isRU: isRU)
                    miniStat(label: isRU ? "Внутр." : "Internal", value: loadOut.q4Operational.value(in: .kilowatt), isRU: isRU)
                    HelpInfoButton(help: EngineeringHelpCatalog.coldRoomHeatLoad, isRU: isRU, iconColor: .white.opacity(0.9))
                }
            }
            .padding(AppTheme.cardPadding)
            .background(AppTheme.heroGradient)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))

            // DIN EN 328 Air Cooler / Fin-Pitch Guidance
            if let roomT = outcome.roomTempC, let t0 = outcome.t0C {
                let guidance = Self.airCoolerGuidance(roomTempC: roomT, t0C: t0, isRU: isRU)
                VStack(alignment: .leading, spacing: 4) {
                    Label(isRU ? "Ориентир по воздухоохладителю (DIN EN 328)" : "Air-Cooler Guidance (DIN EN 328)", systemImage: "wind")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text(guidance)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .engineeringCard()
            }

            // M01 Cycle Blockers OR Screened Candidates
            if let cycRes = outcome.cycleResult, cycRes.status == .blocked || cycRes.output == nil {
                VStack(alignment: .leading, spacing: 6) {
                    Label(
                        isRU ? "Расчёт цикла заблокирован — подбор не выполнен" : "Cycle calculation blocked — screening suppressed",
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
                        HStack(spacing: 6) {
                            Text(
                                isRU
                                    ? "Подходящие компрессоры (\(outcome.matches.count))"
                                    : "Candidates Vₕ ≥ V_suc (\(outcome.matches.count))"
                            )
                            .font(.headline)
                            HelpInfoButton(
                                title: isRU ? "Геометрическая подача и расход пара" : "Displacement (Vₕ) vs Suction Flow (V_suc)",
                                summary: isRU
                                    ? "Vₕ (м³/ч) — объём цилиндров компрессора, описываемый поршнями за час. V_suc (м³/ч) — объём пара хладагента, который нужно откачать из испарителя для заданного холода."
                                    : "Vₕ (m³/h) is the theoretical swept displacement of the compressor. V_suc (m³/h) is the actual refrigerant vapor volume flow required by the cycle.",
                                typicalRange: isRU ? "Из-за потерь (ηᵥ < 1) подача Vₕ всегда должна превышать V_suc в 1,15–1,45 раза." : "Due to volumetric losses (ηᵥ < 1), Vₕ must exceed V_suc (typically 1.15–1.45×)."
                            )
                        }
                        Text(
                            isRU
                                ? "Предварительный отбор: геометрическая подача Vₕ не меньше расхода пара V_suc. Реальную мощность и конверт уточняйте по каталогу."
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
                                ? "Нет одиночной совместимой модели с достаточной подачей (Vₕ ≥ V_suc)."
                                : "No single compatible model satisfies Vₕ ≥ V_suc."
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .engineeringCard()
                    } else {
                        ForEach(outcome.matches) { item in
                            let lang: ReportLanguage = isRU ? .ru : .en
                            let ratioStr = EngineeringFormatting.formatNumber(item.ratio, decimals: 2, language: lang)
                            let ratioLabel = isRU ? "Запас подачи \(ratioStr)×" : "Vₕ/Vₛ \(ratioStr)×"
                            let vhStr = EngineeringFormatting.formatNumber(item.displacementM3H, decimals: 1, language: lang)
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
                                    Text(ratioLabel)
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(AppTheme.accentTeal.opacity(0.14))
                                        .foregroundStyle(AppTheme.accentTeal)
                                        .clipShape(Capsule())
                                }
                                HStack(spacing: 14) {
                                    Text(isRU ? "Подача Vₕ: \(vhStr) м³/ч" : "Vₕ: \(vhStr) m³/h")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    if let iMax = item.record.maxOperatingCurrent {
                                        let iMaxStr = EngineeringFormatting.formatNumber(iMax.value(in: .ampere), decimals: 1, language: lang)
                                        Text(isRU ? "Макс. ток: \(iMaxStr) А" : "I_max: \(iMaxStr) A")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                    }
                                    if let oil = item.record.oilType {
                                        Text(oil)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                if let rating = item.bitzerGridRating {
                                    let q0Str = EngineeringFormatting.formatNumber(rating.coolingCapacity.value(in: .kilowatt), decimals: 2, language: lang)
                                    let pelStr = EngineeringFormatting.formatNumber(rating.powerInput.value(in: .kilowatt), decimals: 2, language: lang)
                                    let copStr = EngineeringFormatting.formatNumber(rating.cop.rawValue, decimals: 2, language: lang)
                                    Text(
                                        isRU
                                            ? "KP-101-2-RUS: Холод Q₀ \(q0Str) кВт • Эл. мощность \(pelStr) кВт • COP \(copStr)"
                                            : "KP-101-2-RUS: Q₀ \(q0Str) kW • P_el \(pelStr) kW • COP \(copStr)"
                                    )
                                    .font(.caption.monospacedDigit().weight(.medium))
                                    .foregroundStyle(AppTheme.statusValid)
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

                    // Heat Exchangers (EN 328 / EN 327 — Güntner / thermofin®)
                    if outcome.evapRating != nil || outcome.condRating != nil {
                        VStack(alignment: .leading, spacing: 10) {
                            Label(
                                isRU ? "Теплообменники (EN 328 / EN 327)" : "Heat Exchangers (EN 328 / EN 327)",
                                systemImage: "wind.snow"
                            )
                            .font(.subheadline.weight(.semibold))

                            if let evap = outcome.evapRating {
                                let lang: ReportLanguage = isRU ? .ru : .en
                                let evapQStr = EngineeringFormatting.formatNumber(evap.equivalentNominalCapacity.value(in: .kilowatt), decimals: 2, language: lang)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(
                                        isRU
                                            ? "ВОП (\(evap.condition.rawValue)): экв. \(evapQStr) кВт • ламели \(evap.recommendedFinSpacingMm ?? "—")"
                                            : "Evap (\(evap.condition.rawValue)): eq. \(evapQStr) kW • fin pitch \(evap.recommendedFinSpacingMm ?? "—")"
                                    )
                                    .font(.caption.monospacedDigit().weight(.medium))
                                    let evapSeries = evap.matchingSeries.isEmpty
                                        ? (isRU ? "Нет серий в локальном каталоге" : "No bundled series")
                                        : evap.matchingSeries.map { "\($0.manufacturer.rawValue) \($0.seriesCode)" }.joined(separator: ", ")
                                    Text((isRU ? "Серии: " : "Series: ") + evapSeries)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            if let cond = outcome.condRating {
                                let lang: ReportLanguage = isRU ? .ru : .en
                                let condQStr = EngineeringFormatting.formatNumber(cond.equivalentNominalCapacity.value(in: .kilowatt), decimals: 2, language: lang)
                                Divider()
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(
                                        isRU
                                            ? "Конденсатор (\(cond.condition.rawValue)): экв. \(condQStr) кВт"
                                            : "Condenser (\(cond.condition.rawValue)): eq. \(condQStr) kW"
                                    )
                                    .font(.caption.monospacedDigit().weight(.medium))
                                    let condSeries = cond.matchingSeries.isEmpty
                                        ? (isRU ? "Нет серий в локальном каталоге" : "No bundled series")
                                        : cond.matchingSeries.map { "\($0.manufacturer.rawValue) \($0.seriesCode)" }.joined(separator: ", ")
                                    Text((isRU ? "Серии: " : "Series: ") + condSeries)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Text(
                                isRU
                                    ? "Точный подбор модели — в Güntner GPC / каталогах thermofin® (без выдуманных кВт)."
                                    : "Exact model selection requires Güntner GPC / thermofin® sheets (zero fabricated kW)."
                            )
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        }
                        .engineeringCard()
                    }

                    // Top Compressor Switchgear (Siemens / ABB, 400 V 3~ DOL)
                    if let sw = outcome.topCompressorSwitchgear {
                        let na = isRU ? "н/д" : "n/a"
                        let sMSP = sw.selection.siemens.motorStarterProtector?.orderNumber ?? na
                        let sCont = sw.selection.siemens.contactor?.orderNumber ?? na
                        let aMSP = sw.selection.abb.motorStarterProtector?.orderNumber ?? na
                        let aCont = sw.selection.abb.contactor?.orderNumber ?? na
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Label(
                                    isRU ? "Автоматика щита (400 В 3~, DOL)" : "Panel Switchgear (400 V 3~, DOL)",
                                    systemImage: "bolt.shield"
                                )
                                .font(.subheadline.weight(.semibold))
                                Spacer()
                                let mraStr = EngineeringFormatting.formatNumber(sw.mraA, decimals: 1, language: isRU ? .ru : .en)
                                Text(isRU ? "MRA \(mraStr) А" : "MRA \(mraStr) A")
                                    .font(.caption2.monospacedDigit().weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                            Text(sw.label)
                                .font(.caption.weight(.medium))
                            Text("Siemens: \(sMSP) / \(sCont)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.teal)
                            Text("ABB: \(aMSP) / \(aCont)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.red)
                            Text(
                                isRU
                                    ? "Предварительный подбор по MRA (400 В 3~, DOL). Пусковой ток LRA и отсечка не проверены — уточните в модуле M13."
                                    : "Preliminary sizing from MRA (400 V 3~, DOL). Inrush LRA / magnetic trip not checked — verify in M13."
                            )
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        }
                        .engineeringCard()
                    }

                    Button {
                        reportExportError = nil
                        let (sections, errors) = buildWizardReportSections(outcome: outcome, isRU: isRU)
                        if !sections.isEmpty {
                            exportedSections = sections
                            showReportExportSheet = true
                            if !errors.isEmpty {
                                let detail = errors.joined(separator: "; ")
                                reportExportError = isRU
                                    ? "Частичный экспорт отчёта: \(detail)"
                                    : "Partial report export: \(detail)"
                            }
                        } else {
                            reportExportError = errors.isEmpty
                                ? (isRU ? "Нет данных для экспорта." : "No calculation data to export.")
                                : (isRU
                                    ? "Не удалось подготовить отчёт: \(errors.joined(separator: "; "))"
                                    : "Failed to prepare report: \(errors.joined(separator: "; "))")
                        }
                    } label: {
                        Label(
                            isRU ? "Экспорт отчёта (PDF / HTML / JSON)" : "Export Report (PDF / HTML / JSON)",
                            systemImage: "doc.richtext"
                        )
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)

                    if let exportErr = reportExportError {
                        Label(exportErr, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(AppTheme.statusBlocked)
                    }

                    // Share Cold Room Summary
                    ShareLink(
                        item: wizardShareText(outcome: outcome, loadOut: loadOut, isRU: isRU)
                    ) {
                        Label(
                            isRU ? "Поделиться расчётом" : "Share Summary",
                            systemImage: "square.and.arrow.up"
                        )
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(AppTheme.cardBackground)
                        .foregroundStyle(AppTheme.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
                        )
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
    private func miniStat(label: String, value: Double, isRU: Bool) -> some View {
        let lang: ReportLanguage = isRU ? .ru : .en
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
            Text(EngineeringFormatting.formatNumber(value, decimals: 2, language: lang))
                .font(.caption.monospacedDigit().bold())
                .foregroundStyle(.white)
        }
        .accessibilityElement(children: .combine)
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
        includeProductLoad: Bool,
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
                roomTempC: nil,
                t0C: nil,
                tcC: nil,
                evapRating: nil,
                condRating: nil,
                topCompressorSwitchgear: nil,
                assumptionsList: [],
                errorMessage: isRU ? "Справочник продуктов (food_thermal_properties_v1.json) не загружен." : "Food properties dataset (food_thermal_properties_v1.json) is not loaded."
            )
        }

        guard let lVal = parse(lengthText), lVal > 0, lVal.isFinite,
              let wVal = parse(widthText), wVal > 0, wVal.isFinite,
              let hVal = parse(heightText), hVal > 0, hVal.isFinite,
              let tCh = parse(chamberTempText), tCh.isFinite,
              let tAmb = parse(ambientTempText), tAmb.isFinite,
              let insMM = parse(insulationMMText), insMM > 0, insMM.isFinite,
              let turnover = parse(dailyTurnoverText), turnover >= 0, turnover.isFinite,
              let stored = parse(storedMassText), stored >= 0, stored.isFinite,
              let tIn = parse(incomingTempText), tIn.isFinite,
              let dTEvap = parse(deltaTEvapText), dTEvap > 0, dTEvap.isFinite,
              let dTCond = parse(deltaTCondText), dTCond > 0, dTCond.isFinite else {
            return WizardOutcome(
                loadResult: nil,
                cycleResult: nil,
                matches: [],
                noSeriesForRefrigerant: false,
                roomTempC: nil,
                t0C: nil,
                tcC: nil,
                evapRating: nil,
                condRating: nil,
                topCompressorSwitchgear: nil,
                assumptionsList: [],
                errorMessage: isRU ? "Проверьте введённые числа (размеры и ΔT должны быть > 0)." : "Check numeric inputs (dimensions & ΔT must be > 0)."
            )
        }

        let effTurnover = includeProductLoad ? turnover : 0.0
        let effStored = includeProductLoad ? stored : 0.0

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
                productDailyTurnover: try Mass.kg(effTurnover),
                storedProductMass: try Mass.kg(effStored),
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
                    roomTempC: nil,
                    t0C: nil,
                    tcC: nil,
                    evapRating: nil,
                    condRating: nil,
                    topCompressorSwitchgear: nil,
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
            let evapRating = try? M04HeatExchangerCatalog.evaluateStandardRating(
                role: .evaporator,
                refrigerant: refrigerant,
                heatDuty: loadOut.requiredEquipmentCapacity,
                airInletTemp: try Temperature.celsius(tCh),
                deltaT1: try TemperatureDelta.kelvinDelta(dTEvap),
                airDensityCorrectionRatio: try DimensionlessRatio(rawRatio: 1.0)
            )
            let condRating: M04StandardRatingAssessment?
            if cycRes.status != .blocked, let cycOut = cycRes.output, let qCond = cycOut.condenserHeatRejection {
                condRating = try? M04HeatExchangerCatalog.evaluateStandardRating(
                    role: .condenser,
                    refrigerant: refrigerant,
                    heatDuty: qCond,
                    airInletTemp: try Temperature.celsius(tAmb),
                    deltaT1: try TemperatureDelta.kelvinDelta(dTCond),
                    airDensityCorrectionRatio: try DimensionlessRatio(rawRatio: 1.0)
                )
            } else {
                condRating = nil
            }
            let topCompressorSwitchgear: (label: String, mraA: Double, selection: M13SwitchgearSelection)?
            if let top = matches.first, let mra = top.record.maxOperatingCurrent {
                let loadItem = M13ElectricalLoadItem(
                    id: top.record.model,
                    category: .compressor,
                    maxOperatingCurrentMRA: mra,
                    startingMethod: .directOnLine
                )
                let loadEval = M13LoadElectricalResult(
                    id: top.record.model,
                    runningCurrent: mra,
                    voltageScaledLRA: nil,
                    effectiveStartingCurrent: mra,
                    requiredContactorAC3Current: mra,
                    requiredContactorCount: 1
                )
                let sel = M13ElectricalApparatusSelector.select(
                    load: loadItem,
                    result: loadEval,
                    phaseCount: .threePhase
                )
                topCompressorSwitchgear = (
                    label: "\(top.record.manufacturer.rawValue) \(top.record.model)",
                    mraA: mra.value(in: .ampere),
                    selection: sel
                )
            } else {
                topCompressorSwitchgear = nil
            }
            let assumptions = isRU ? [
                "Продукт: \(food.nameRU) (источник: \(foods.header.sourceId); теплота дыхания не учтена).",
                "Камера (быстрый режим): ППУ \(insMM) мм, оборот \(turnover) кг/сут, хранение \(stored) кг, T_пост \(tIn) °C, RH 85%/60%, свет 0.24 кВт, вентиляторы 0.50 кВт.",
                "Цикл M01: ΔT_исп = \(dTEvap) ΔK, ΔT_конд = \(dTCond) ΔK, привязка dew point, SH = 7 ΔK, SC = 3 ΔK, η_is = 70 %, η_em = 90 %.",
                "EN 328 / EN 327: уровень моря (коэффициент плотности воздуха ρ/ρ₀ = 1.0).",
                "Автоматика щита: ориентир по MRA при 400 В 3~, прямой пуск DOL; пусковой ток LRA и магнитная отсечка не проверены (уточните в M13).",
                "Отбор строго по Vₕ ≥ V_suc (50 Гц) — реальное Q₀ не проверено (ηᵥ < 1)."
            ] : [
                "Product: \(food.nameEN) (source: \(foods.header.sourceId); respiration heat not included).",
                "Room (quick mode): insulation \(insMM) mm, turnover \(turnover) kg/d, stored \(stored) kg, T_in \(tIn) °C, RH 85%/60%, lighting 0.24 kW, fans 0.50 kW.",
                "M01 cycle: ΔT_evap = \(dTEvap) ΔK, ΔT_cond = \(dTCond) ΔK, dew point ref, SH = 7 ΔK, SC = 3 ΔK, η_is = 70%, η_em = 90%.",
                "EN 328 / EN 327: sea-level air density ratio (ρ/ρ₀ = 1.0).",
                "Switchgear preview: sized from MRA at 400 V 3~ DOL; inrush LRA and magnetic trip not checked (verify in M13).",
                "Screened strictly by Vₕ ≥ V_suc (50 Hz) — actual Q₀ not verified (ηᵥ < 1)."
            ]
            return WizardOutcome(
                loadResult: loadRes,
                cycleResult: cycRes,
                matches: matches,
                noSeriesForRefrigerant: !hasApprovedSeries,
                roomTempC: tCh,
                t0C: t0C,
                tcC: tcC,
                evapRating: evapRating,
                condRating: condRating,
                topCompressorSwitchgear: topCompressorSwitchgear,
                assumptionsList: assumptions,
                errorMessage: nil
            )
        } catch {
            return WizardOutcome(
                loadResult: nil,
                cycleResult: nil,
                matches: [],
                noSeriesForRefrigerant: false,
                roomTempC: nil,
                t0C: nil,
                tcC: nil,
                evapRating: nil,
                condRating: nil,
                topCompressorSwitchgear: nil,
                assumptionsList: [],
                errorMessage: EngineeringFormatting.localizedError(error, isRU: isRU)
            )
        }
    }

    public static func airCoolerGuidance(roomTempC: Double, t0C: Double, isRU: Bool) -> String {
        let dt = max(0, roomTempC - t0C)
        let cls: String
        if roomTempC >= 5.0 {
            cls = "EN 328 SC1"
        } else if roomTempC >= -5.0 {
            cls = "EN 328 SC2"
        } else if roomTempC >= -22.0 {
            cls = "EN 328 SC3"
        } else {
            cls = "EN 328 SC4"
        }
        let pitch: String
        let defrost: String
        if roomTempC >= 2.0 {
            pitch = isRU ? "4 мм" : "4 mm"
            defrost = isRU ? "воздушная оттайка" : "air defrost"
        } else if roomTempC >= -10.0 {
            pitch = isRU ? "6–7 мм" : "6–7 mm"
            defrost = isRU ? "ТЭН / воздушная оттайка" : "electric / air defrost"
        } else {
            pitch = isRU ? "7–10 мм" : "7–10 mm"
            defrost = isRU ? "ТЭН / гор. газ" : "electric / hot-gas defrost"
        }
        let dtStr = EngineeringFormatting.formatNumber(dt, decimals: 0, language: isRU ? .ru : .en)
        return isRU
            ? "\(cls): ΔT₁ ≈ \(dtStr) К, шаг ламелей \(pitch), \(defrost)."
            : "\(cls): ΔT₁ ≈ \(dtStr) K, fin pitch \(pitch), \(defrost)."
    }

    private func wizardShareText(outcome: WizardOutcome, loadOut: M02ColdRoomOutput, isRU: Bool) -> String {
        let lang: ReportLanguage = isRU ? .ru : .en
        let pUnit = isRU ? "кВт" : "kW"
        let lenUnit = isRU ? "м" : "m"
        let flowUnit = isRU ? "м³/ч" : "m³/h"
        let refTag = isRU ? "роса" : "dew"
        let qReq = "\(EngineeringFormatting.formatNumber(loadOut.requiredEquipmentCapacity.value(in: .kilowatt), decimals: 2, language: lang)) \(pUnit)"
        let q1 = EngineeringFormatting.formatNumber(loadOut.q1Transmission.value(in: .kilowatt), decimals: 2, language: lang)
        let q2 = EngineeringFormatting.formatNumber(loadOut.q2ProductCooling.value(in: .kilowatt), decimals: 2, language: lang)
        let q3 = EngineeringFormatting.formatNumber(loadOut.q3Infiltration.value(in: .kilowatt), decimals: 2, language: lang)
        let q4 = EngineeringFormatting.formatNumber(loadOut.q4Operational.value(in: .kilowatt), decimals: 2, language: lang)
        var lines = [
            isRU ? "Refrigeration Toolbox — Подбор камеры" : "Refrigeration Toolbox — Cold Room Sizing",
            "\(lengthText)×\(widthText)×\(heightText) \(lenUnit) | T_cam = \(chamberTempText) °C | T_amb = \(ambientTempText) °C | \(refrigerant.rawValue)",
            "Q₀ = \(qReq) (Q1=\(q1), Q2=\(q2), Q3=\(q3), Q4=\(q4) \(pUnit))"
        ]
        if let t0 = outcome.t0C, let tc = outcome.tcC {
            let t0Str = EngineeringFormatting.formatNumber(t0, decimals: 0, language: lang)
            let tcStr = EngineeringFormatting.formatNumber(tc, decimals: 0, language: lang)
            lines.append("t₀ = \(t0Str) °C / tc = \(tcStr) °C (\(refTag))")
        }
        if !outcome.matches.isEmpty {
            lines.append(isRU ? "Кандидаты (запас подачи Vₕ ≥ V_suc):" : "Matched candidates (Vₕ ≥ V_suc):")
            for item in outcome.matches.prefix(5) {
                let tag = item.envelopeVerified ? (isRU ? "границы подтверждены" : "verified bounds") : (isRU ? "конверт не верифицирован" : "envelope unverified")
                let vhStr = EngineeringFormatting.formatNumber(item.displacementM3H, decimals: 1, language: lang)
                lines.append("• \(item.record.manufacturer.rawValue) \(item.record.model) — Vₕ \(vhStr) \(flowUnit) (\(tag))")
            }
        }
        if let evap = outcome.evapRating {
            let evapQStr = EngineeringFormatting.formatNumber(evap.equivalentNominalCapacity.value(in: .kilowatt), decimals: 2, language: lang)
            lines.append(
                isRU
                    ? "ВОП (\(evap.condition.rawValue)): \(evapQStr) \(pUnit) (ламели \(evap.recommendedFinSpacingMm ?? "—"))"
                    : "Evap (\(evap.condition.rawValue)): \(evapQStr) \(pUnit) (fin \(evap.recommendedFinSpacingMm ?? "—"))"
            )
        }
        if let cond = outcome.condRating {
            let condQStr = EngineeringFormatting.formatNumber(cond.equivalentNominalCapacity.value(in: .kilowatt), decimals: 2, language: lang)
            lines.append(
                isRU
                    ? "Конденсатор (\(cond.condition.rawValue)): \(condQStr) \(pUnit)"
                    : "Cond (\(cond.condition.rawValue)): \(condQStr) \(pUnit)"
            )
        }
        if let sw = outcome.topCompressorSwitchgear {
            let na = isRU ? "н/д" : "n/a"
            let sMSP = sw.selection.siemens.motorStarterProtector?.orderNumber ?? na
            let sCont = sw.selection.siemens.contactor?.orderNumber ?? na
            let aMSP = sw.selection.abb.motorStarterProtector?.orderNumber ?? na
            let aCont = sw.selection.abb.contactor?.orderNumber ?? na
            let mraStr = EngineeringFormatting.formatNumber(sw.mraA, decimals: 1, language: lang)
            lines.append(
                isRU
                    ? "Щит 400 В DOL (\(sw.label), MRA \(mraStr) А, LRA не проверен): Siemens \(sMSP)/\(sCont) | ABB \(aMSP)/\(aCont)"
                    : "Switchgear 400V DOL (\(sw.label), MRA \(mraStr) A, LRA not checked): Siemens \(sMSP)/\(sCont) | ABB \(aMSP)/\(aCont)"
            )
        }
        return lines.joined(separator: "\n")
    }

    private static func parse(_ raw: String) -> Double? {
        Double(raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "."))
    }
}
