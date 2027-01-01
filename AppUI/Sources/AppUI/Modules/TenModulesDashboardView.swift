import CalculationCore
import CoreUnits
import ReportEngine
import SwiftUI
import ThermoEngine

/// Exact 10 engineering sections presented on the iPhone home tab,
/// mapped cleanly onto `M01`–`M15` (`04-ios-appui-architecture.md` §3.1).
public enum EngineeringSection: String, CaseIterable, Identifiable, Hashable {
    case cycleAndPH
    case coldRoomLoad
    case compressorSelection
    case refrigerantsPTSHSCAndCharge
    case heatExchangersPipingVessels
    case annualCOPAndEnergy
    case productCoolingFreezing
    case electricalAndAutomation
    case marineSystems
    case chillersAndIndustrial

    public var id: String { rawValue }

    public var indexNumber: Int {
        switch self {
        case .cycleAndPH: return 1
        case .coldRoomLoad: return 2
        case .compressorSelection: return 3
        case .refrigerantsPTSHSCAndCharge: return 4
        case .heatExchangersPipingVessels: return 5
        case .annualCOPAndEnergy: return 6
        case .productCoolingFreezing: return 7
        case .electricalAndAutomation: return 8
        case .marineSystems: return 9
        case .chillersAndIndustrial: return 10
        }
    }

    public func title(isRU: Bool) -> String {
        switch self {
        case .cycleAndPH:
            return isRU ? "Цикл и p-h" : "Cycle & p-h"
        case .coldRoomLoad:
            return isRU ? "Теплопритоки" : "Cold Room Load"
        case .compressorSelection:
            return isRU ? "Компрессоры" : "Compressors"
        case .refrigerantsPTSHSCAndCharge:
            return isRU ? "Хладагенты" : "Refrigerants"
        case .heatExchangersPipingVessels:
            return isRU ? "Трубы и ТО" : "HX & Piping"
        case .annualCOPAndEnergy:
            return isRU ? "Энергозатраты" : "Energy & COP"
        case .productCoolingFreezing:
            return isRU ? "Продукты" : "Freezing"
        case .electricalAndAutomation:
            return isRU ? "Электрика" : "Electrical"
        case .marineSystems:
            return isRU ? "Судовые ХС" : "Marine (RMRS)"
        case .chillersAndIndustrial:
            return isRU ? "Чиллеры" : "Chillers"
        }
    }

    public func subtitle(isRU: Bool) -> String {
        switch self {
        case .cycleAndPH:
            return isRU ? "1- и 2-ступенчатый цикл" : "1- & 2-stage cycle"
        case .coldRoomLoad:
            return isRU ? "Расчёт камеры" : "Room heat balance"
        case .compressorSelection:
            return isRU ? "Конверт и подбор" : "Envelope & rack"
        case .refrigerantsPTSHSCAndCharge:
            return isRU ? "Давление, перегрев, заправка" : "P/T, SH/SC, charge"
        case .heatExchangersPipingVessels:
            return isRU ? "Аппараты, клапаны, трубы" : "Valves, vessels, ΔP"
        case .annualCOPAndEnergy:
            return isRU ? "Энергия и годовой КПД" : "Seasonal COP"
        case .productCoolingFreezing:
            return isRU ? "Охлаждение и заморозка" : "Plank freezing"
        case .electricalAndAutomation:
            return isRU ? "Токи, кабели, автоматика" : "PUE-7, FLA, HP/LP"
        case .marineSystems:
            return isRU ? "Нормы РМРС" : "RMRS limits"
        case .chillersAndIndustrial:
            return isRU ? "Гликоли и пром. чиллеры" : "Glycols & SEER"
        }
    }

    public var iconName: String {
        switch self {
        case .cycleAndPH: return "chart.xyaxis.line"
        case .coldRoomLoad: return "snowflake"
        case .compressorSelection: return "gearshape.2.fill"
        case .refrigerantsPTSHSCAndCharge: return "gauge.with.dots.needle.33percent"
        case .heatExchangersPipingVessels: return "pipe.and.drop.fill"
        case .annualCOPAndEnergy: return "bolt.badge.clock.fill"
        case .productCoolingFreezing: return "thermometer.snowflake"
        case .electricalAndAutomation: return "bolt.shield.fill"
        case .marineSystems: return "ferry.fill"
        case .chillersAndIndustrial: return "building.2.fill"
        }
    }

    public var badgeColor: Color {
        switch self {
        case .cycleAndPH: return AppTheme.accent
        case .coldRoomLoad: return Color(red: 0.12, green: 0.56, blue: 0.82)
        case .compressorSelection: return AppTheme.accentTeal
        case .refrigerantsPTSHSCAndCharge: return Color(red: 0.25, green: 0.45, blue: 0.80)
        case .heatExchangersPipingVessels: return Color(red: 0.16, green: 0.52, blue: 0.65)
        case .annualCOPAndEnergy: return Color(red: 0.22, green: 0.60, blue: 0.45)
        case .productCoolingFreezing: return Color(red: 0.20, green: 0.52, blue: 0.78)
        case .electricalAndAutomation: return Color(red: 0.42, green: 0.38, blue: 0.76)
        case .marineSystems: return Color(red: 0.08, green: 0.38, blue: 0.58)
        case .chillersAndIndustrial: return Color(red: 0.18, green: 0.46, blue: 0.60)
        }
    }

    public var subModules: [ModuleID] {
        switch self {
        case .cycleAndPH: return [.m01, .m07]
        case .coldRoomLoad: return [.m02]
        case .compressorSelection: return [.m03]
        case .refrigerantsPTSHSCAndCharge: return [.m11, .m08]
        case .heatExchangersPipingVessels: return [.m04, .m05, .m06]
        case .annualCOPAndEnergy: return [.m09]
        case .productCoolingFreezing: return [.m12]
        case .electricalAndAutomation: return [.m13]
        case .marineSystems: return [.m14]
        case .chillersAndIndustrial: return [.m15]
        }
    }
}

public struct TenModulesDashboardView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var heroRefrigerant: Refrigerant = .R404A
    @State private var heroTempC: Double = -10.0

    private let heroRefrigerants: [Refrigerant] = [.R404A, .R448A, .R134a, .R290, .R717]

    private let instrumentGradient = LinearGradient(
        colors: [
            Color(red: 0.043, green: 0.075, blue: 0.133), // #0B1322
            Color(red: 0.067, green: 0.145, blue: 0.251)  // #112540
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let lang: ReportLanguage = isRU ? .ru : .en

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // 1. Compact 2027 Brand Header Bar
                    brandHeaderBar(isRU: isRU)

                    // 2. Hero Bento #1: Live Interactive P/T Instrument Cockpit
                    liveInstrumentCard(isRU: isRU, lang: lang)

                    // 3. Hero Bento #2: Side-by-Side Primary Action Deck
                    HStack(spacing: 12) {
                        NavigationLink {
                            ColdRoomToCompressorWizardView()
                        } label: {
                            bentoActionCard(
                                icon: "cube.transparent.fill",
                                accent: AppTheme.accent,
                                badge: isRU ? "СП 109 / ГОСТ" : "EN / GOST",
                                title: isRU ? "Камера" : "Cold Room",
                                subtitle: isRU ? "Теплопритоки → подбор" : "Heat load → match"
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            CompressorQuickSelectorView()
                        } label: {
                            bentoActionCard(
                                icon: "gearshape.2.fill",
                                accent: AppTheme.accentTeal,
                                badge: isRU ? "259 МОДЕЛЕЙ" : "259 MODELS",
                                title: isRU ? "Подбор" : "Selector",
                                subtitle: isRU ? "Мощность Q₀ → варианты" : "Duty Q₀ → options"
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // 4. Field Utilities — 4-Up Balanced Dock
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(isRU ? "Полевые утилиты" : "Field Utilities")
                                .font(.title3.weight(.bold))
                                .tracking(-0.3)
                            Spacer()
                            NavigationLink {
                                EngineeringHandbookView()
                            } label: {
                                HStack(spacing: 4) {
                                    Text(isRU ? "Учебник" : "Handbook")
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.semibold))
                                }
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppTheme.accent)
                            }
                        }

                        HStack(spacing: 10) {
                            NavigationLink { PTTableView() } label: {
                                utilityDockTile(title: "P/T", icon: "ruler.fill", color: AppTheme.accent)
                            }
                            .buttonStyle(.plain)

                            NavigationLink { PsychrometricsView() } label: {
                                utilityDockTile(title: isRU ? "Воздух" : "Air", icon: "humidity.fill", color: AppTheme.accentTeal)
                            }
                            .buttonStyle(.plain)

                            NavigationLink { UnitConverterView() } label: {
                                utilityDockTile(title: isRU ? "Единицы" : "Units", icon: "arrow.left.arrow.right", color: .indigo)
                            }
                            .buttonStyle(.plain)

                            NavigationLink { EngineeringDiagnosticsHubView() } label: {
                                utilityDockTile(title: isRU ? "22 теста" : "22 Tools", icon: "stethoscope", color: AppTheme.statusWarning)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // 5. Engineering Modules — Clean Grouped Inset List
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Text(isRU ? "Инженерные расчёты" : "Engineering Modules")
                                .font(.title3.weight(.bold))
                                .tracking(-0.3)
                            Text("10")
                                .font(.caption2.monospacedDigit().weight(.bold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(AppTheme.elevatedSurface)
                                .clipShape(Capsule())
                            Spacer()
                        }

                        VStack(spacing: 0) {
                            ForEach(Array(EngineeringSection.allCases.enumerated()), id: \.element.id) { idx, section in
                                NavigationLink(value: section) {
                                    groupedModuleRow(section: section, isRU: isRU)
                                }
                                .buttonStyle(.plain)

                                if idx < EngineeringSection.allCases.count - 1 {
                                    Divider()
                                        .padding(.leading, 62)
                                }
                            }
                        }
                        .background(AppTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
                        )
                    }
                }
                .padding(.horizontal, AppTheme.cardPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(AppTheme.pageBackground)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: EngineeringSection.self) { section in
                ModuleWorkspaceView(section: section)
            }
        }
    }

    // MARK: - Top Brand Header Bar

    @ViewBuilder
    private func brandHeaderBar(isRU: Bool) -> some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(AppTheme.accent.opacity(0.16))
                    .frame(width: 30, height: 30)
                Image(systemName: "snowflake")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.accent)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("RefToolbox")
                    .font(.headline.weight(.bold))
                    .tracking(-0.3)
                    .foregroundStyle(.primary)
                HStack(spacing: 5) {
                    Circle()
                        .fill(AppTheme.statusValid)
                        .frame(width: 6, height: 6)
                    Text(isRU ? "ОФЛАЙН" : "OFFLINE")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            HStack(spacing: 6) {
                Button {
                    AppHaptics.selection()
                    env.unitPreferences.pressureScale =
                        env.unitPreferences.pressureScale == .gaugeBar ? .absoluteBar : .gaugeBar
                } label: {
                    Text(env.unitPreferences.pressureScale == .gaugeBar ? "bar(g)" : "bar(a)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(AppTheme.cardBackground)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    isRU
                        ? "Шкала давления: \(env.unitPreferences.pressureScale == .gaugeBar ? "манометрическое бар изб." : "абсолютное бар абс.")"
                        : "Pressure scale: \(env.unitPreferences.pressureScale.rawValue)"
                )
                .accessibilityHint(isRU ? "Нажмите, чтобы переключить шкалу" : "Tap to toggle pressure scale")

                HelpInfoButton(help: EngineeringHelpCatalog.pressureScale, isRU: isRU)
            }
        }
    }

    // MARK: - Live P/T Instrument Cockpit

    private func heroLivePoint() -> (bubbleC: Double, dewC: Double, glideK: Double, pAbsBar: Double, pGaugeBar: Double)? {
        guard let tSat = try? Temperature.celsius(heroTempC),
              let pair = try? env.thermo.saturationPressures(
                  refrigerant: heroRefrigerant,
                  at: tSat,
                  reference: .dewPoint
              ) else {
            return nil
        }
        let pAbs = pair.pressure
        let pGauge = pAbs.gauge(relativeTo: env.unitPreferences.atmosphericReference)
        return (
            pair.bubbleTemp.value(in: .celsius),
            pair.dewTemp.value(in: .celsius),
            pair.glide.value(in: .kelvinDelta),
            pAbs.value(in: .bar),
            pGauge.value(in: .bar)
        )
    }

    @ViewBuilder
    private func liveInstrumentCard(isRU: Bool, lang: ReportLanguage) -> some View {
        let isGauge = env.unitPreferences.pressureScale == .gaugeBar
        let live = heroLivePoint()

        VStack(alignment: .leading, spacing: 14) {
            // Refrigerant chips + Table link
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(heroRefrigerants, id: \.self) { ref in
                            let selected = ref == heroRefrigerant
                            Button {
                                AppHaptics.selection()
                                heroRefrigerant = ref
                            } label: {
                                Text(ref.rawValue)
                                    .font(.caption2.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(selected ? Color(red: 0.04, green: 0.09, blue: 0.16) : .white.opacity(0.82))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(selected ? AppTheme.accentTeal : .white.opacity(0.10))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }

                NavigationLink {
                    PTTableView()
                } label: {
                    HStack(spacing: 2) {
                        Text(isRU ? "Таблица" : "Table")
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.82))
                }
            }

            // Dramatic KPI Readout
            if let live {
                let pressureVal = isGauge ? live.pGaugeBar : live.pAbsBar
                let pressureStr = EngineeringFormatting.formatNumber(pressureVal, decimals: 2, language: lang)
                let dewStr = EngineeringFormatting.formatNumber(live.dewC, decimals: 1, language: lang)
                let bubbleStr = EngineeringFormatting.formatNumber(live.bubbleC, decimals: 1, language: lang)
                let glideStr = EngineeringFormatting.formatNumber(live.glideK, decimals: 2, language: lang)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(pressureStr)
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(isGauge ? "bar(g)" : "bar(a)")
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(AppTheme.accentTeal)
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(dewStr) °C")
                            .font(.system(size: 21, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.95))
                        Text(
                            isRU
                                ? "кип. \(bubbleStr)° • глайд \(glideStr) К"
                                : "bub. \(bubbleStr)° • glide \(glideStr) K"
                        )
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                    }
                }
            } else {
                Text(
                    isRU
                        ? "Вне диапазона таблиц \(heroRefrigerant.rawValue)"
                        : "Outside \(heroRefrigerant.rawValue) table range"
                )
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.75))
                .padding(.vertical, 8)
            }

            // Interactive Temperature Slider
            VStack(spacing: 4) {
                Slider(value: $heroTempC, in: -45...55, step: 0.5)
                    .tint(AppTheme.accentTeal)
                    .onChange(of: heroTempC) { oldValue, newValue in
                        if (oldValue < 0 && newValue >= 0) || (oldValue > 0 && newValue <= 0) {
                            AppHaptics.impactLight()
                        }
                    }
                    .accessibilityLabel(isRU ? "Температура насыщения (роса)" : "Saturation temperature (dew)")

                HStack {
                    Text("-45°")
                    Spacer()
                    Text(isRU ? "Насыщение (dew)" : "Dew point")
                        .tracking(0.4)
                    Spacer()
                    Text("+55°")
                }
                .font(.system(size: 10, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.50))
            }
        }
        .padding(18)
        .background(instrumentGradient)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 1)
        )
    }

    // MARK: - Bento Primary Action Card

    @ViewBuilder
    private func bentoActionCard(
        icon: String,
        accent: Color,
        badge: String,
        title: String,
        subtitle: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.14))
                        .frame(width: 38, height: 38)
                    Image(systemName: icon)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(accent)
                }
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 4) {
                Text(badge)
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(accent)
                    .lineLimit(1)
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
        .background(
            ZStack(alignment: .topLeading) {
                AppTheme.cardBackground
                RadialGradient(
                    colors: [accent.opacity(0.10), .clear],
                    center: .topLeading,
                    startRadius: 4,
                    endRadius: 120
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: - 4-Up Field Utilities Dock Tile

    @ViewBuilder
    private func utilityDockTile(title: String, icon: String, color: Color) -> some View {
        VStack(spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(color.opacity(0.14))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(color)
            }
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 4)
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: - Grouped Module List Row

    @ViewBuilder
    private func groupedModuleRow(section: EngineeringSection, isRU: Bool) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(section.badgeColor.opacity(0.14))
                    .frame(width: 36, height: 36)
                Image(systemName: section.iconName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(section.badgeColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(section.title(isRU: isRU))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(section.subtitle(isRU: isRU))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Text(String(format: "%02d", section.indexNumber))
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.tertiary)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
