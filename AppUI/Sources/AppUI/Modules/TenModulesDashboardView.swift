import CalculationCore
import SwiftUI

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

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.sectionSpacing) {
                    // 2027 Compact Instrument Header Bar
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(AppTheme.statusValid)
                                    .frame(width: 7, height: 7)
                                Text("RefToolbox")
                                    .font(.title3.weight(.bold))
                                    .tracking(-0.3)
                                    .foregroundStyle(.primary)
                            }
                            Text(
                                isRU
                                    ? "ОФЛАЙН • 259 МОДЕЛЕЙ"
                                    : "OFFLINE • 259 MODELS"
                            )
                            .font(.caption2.monospacedDigit().weight(.medium))
                            .tracking(0.6)
                            .foregroundStyle(.secondary)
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
                    .padding(.top, 4)

                    // 2 Precision Instrument Hero Cards
                    VStack(spacing: 12) {
                        NavigationLink {
                            ColdRoomToCompressorWizardView()
                        } label: {
                            heroCard(
                                tag: isRU ? "МАСТЕР" : "WIZARD",
                                title: isRU ? "Камера → Компрессор" : "Room → Compressor",
                                subtitle: isRU ? "Нагрузка камеры и подбор агрегата" : "Heat load & compressor match",
                                systemImage: "snowflake",
                                gradient: AppTheme.heroGradient
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            CompressorQuickSelectorView()
                        } label: {
                            heroCard(
                                tag: isRU ? "ПОДБОР" : "SELECTOR",
                                title: isRU ? "Подбор компрессора" : "Compressor Selector",
                                subtitle: isRU ? "Мощность Q₀ и режим → варианты" : "Duty Q₀ & regime → ranked list",
                                systemImage: "gearshape.2.fill",
                                gradient: AppTheme.heroSecondaryGradient
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // Quick Tools Horizontal Strip
                    VStack(alignment: .leading, spacing: 10) {
                        Text(isRU ? "ИНСТРУМЕНТЫ" : "QUICK TOOLS")
                            .font(.caption.weight(.semibold))
                            .tracking(0.8)
                            .foregroundStyle(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                NavigationLink { PTTableView() } label: {
                                    quickToolPill(title: "P/T", icon: "ruler.fill")
                                }
                                .buttonStyle(.plain)

                                NavigationLink { PsychrometricsView() } label: {
                                    quickToolPill(title: isRU ? "Психрометрия" : "Psychrometrics", icon: "humidity.fill")
                                }
                                .buttonStyle(.plain)

                                NavigationLink { UnitConverterView() } label: {
                                    quickToolPill(title: isRU ? "Конвертер" : "Converter", icon: "arrow.left.arrow.right")
                                }
                                .buttonStyle(.plain)

                                NavigationLink { EngineeringDiagnosticsHubView() } label: {
                                    quickToolPill(title: isRU ? "Диагностика" : "Diagnostics", icon: "stethoscope")
                                }
                                .buttonStyle(.plain)

                                NavigationLink { EngineeringHandbookView() } label: {
                                    quickToolPill(title: isRU ? "Учебник" : "Handbook", icon: "book.fill")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // 2-Column Module Grid
                    VStack(alignment: .leading, spacing: 10) {
                        Text(isRU ? "МОДУЛИ" : "MODULES")
                            .font(.caption.weight(.semibold))
                            .tracking(0.8)
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: gridColumns, spacing: 12) {
                            ForEach(EngineeringSection.allCases) { section in
                                NavigationLink(value: section) {
                                    moduleTile(section: section, isRU: isRU)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, AppTheme.cardPadding)
                .padding(.vertical, 12)
            }
            .background(AppTheme.pageBackground)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: EngineeringSection.self) { section in
                ModuleWorkspaceView(section: section)
            }
        }
    }

    @ViewBuilder
    private func heroCard(
        tag: String,
        title: String,
        subtitle: String,
        systemImage: String,
        gradient: LinearGradient
    ) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.white.opacity(0.11))
                    .frame(width: 44, height: 44)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(.white.opacity(0.14), lineWidth: 1)
                    )
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(tag)
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .tracking(1.0)
                    .foregroundStyle(.white.opacity(0.68))
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.80))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            ZStack {
                Circle()
                    .fill(.white.opacity(0.12))
                    .frame(width: 28, height: 28)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.90))
            }
        }
        .padding(AppTheme.cardPadding)
        .background(gradient)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func quickToolPill(title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .background(AppTheme.cardBackground)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(AppTheme.subtleBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func moduleTile(section: EngineeringSection, isRU: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(section.badgeColor.opacity(0.14))
                        .frame(width: 36, height: 36)
                    Image(systemName: section.iconName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(section.badgeColor)
                }
                Spacer()
                Text(String(format: "%02d", section.indexNumber))
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(section.title(isRU: isRU))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(section.subtitle(isRU: isRU))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        .engineeringCard()
        .accessibilityElement(children: .combine)
    }
}
