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
            return isRU ? "Термодинамический цикл и p-h" : "Thermodynamic Cycle & p-h"
        case .coldRoomLoad:
            return isRU ? "Тепловой расчёт камеры" : "Cold Room Heat Load"
        case .compressorSelection:
            return isRU ? "Подбор компрессоров" : "Compressor Selection"
        case .refrigerantsPTSHSCAndCharge:
            return isRU ? "Хладагенты, P/T, SH/SC и заправка" : "Refrigerants, P/T, SH/SC & Charge"
        case .heatExchangersPipingVessels:
            return isRU ? "Теплообменники, ТРВ, трубы и сосуды" : "Heat Exchangers, Valves, Pipes & Vessels"
        case .annualCOPAndEnergy:
            return isRU ? "Годовой COP и энергозатраты" : "Annual COP & Energy Cost"
        case .productCoolingFreezing:
            return isRU ? "Охлаждение и заморозка продуктов" : "Product Cooling & Freezing"
        case .electricalAndAutomation:
            return isRU ? "Электрика и автоматика" : "Electrical & Automation"
        case .marineSystems:
            return isRU ? "Судовые установки (РМРС)" : "Marine Refrigeration (RMRS)"
        case .chillersAndIndustrial:
            return isRU ? "Чиллеры и промышленные ХС" : "Chillers & Industrial Systems"
        }
    }

    public func subtitle(isRU: Bool) -> String {
        switch self {
        case .cycleAndPH:
            return isRU ? "M01 (1-ступ.) / M07 (2-ступ. SHK и ECO)" : "M01 (1-stage) / M07 (2-stage & ECO)"
        case .coldRoomLoad:
            return isRU ? "M02 — ограждения, продукт, инфильтрация" : "M02 — envelope, product, infiltration"
        case .compressorSelection:
            return isRU ? "M03 — одиночный, параллель, ЧРП, конверт" : "M03 — single, parallel, VFD, envelope"
        case .refrigerantsPTSHSCAndCharge:
            return isRU ? "M11 (P/T, SH/SC) / M08 (заправка EN 378, ретрофит)" : "M11 (P/T, SH/SC) / M08 (EN 378 charge, retrofit)"
        case .heatExchangersPipingVessels:
            return isRU ? "M04 (исп./конд.) / M05 (ТРВ/трубы) / M06 (сосуды)" : "M04 (HX) / M05 (valves/pipes) / M06 (vessels)"
        case .annualCOPAndEnergy:
            return isRU ? "M09 — бины наружного воздуха РФ, тарифы RUB" : "M09 — climate bins, seasonal COP & tariffs"
        case .productCoolingFreezing:
            return isRU ? "M12 — теплофизика и время заморозки Планка" : "M12 — thermophysics & Plank freezing time"
        case .electricalAndAutomation:
            return isRU ? "M13 — FLA/LRA, ПУЭ-7 кабели, уставки HP/LP" : "M13 — FLA/LRA, PUE-7 cables, HP/LP setpoints"
        case .marineSystems:
            return isRU ? "M14 — крен/дифферент, CuNi 90/10, резерв" : "M14 — inclination, CuNi 90/10, redundancy"
        case .chillersAndIndustrial:
            return isRU ? "M15 — гликоли MEG/MPG, SEER/IPLV, R717/R290" : "M15 — MEG/MPG glycols, SEER/IPLV, R717/R290"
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

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.shield.fill")
                            .foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isRU ? "Офлайн-ядро RefrigerationCore" : "Offline RefrigerationCore")
                                .font(.subheadline.weight(.semibold))
                            Text(
                                isRU
                                    ? "Шкала: \(env.unitPreferences.pressureScale.rawValue) • \(env.unitPreferences.atmosphericStationLabel)"
                                    : "Scale: \(env.unitPreferences.pressureScale.rawValue) • \(env.unitPreferences.atmosphericStationLabel)"
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                    NavigationLink {
                        PTTableView()
                    } label: {
                        Label(
                            isRU ? "Быстрая линейка P/T (9 хладагентов)" : "Quick P/T Field Ruler (9 Refrigerants)",
                            systemImage: "ruler.fill"
                        )
                        .font(.subheadline.weight(.medium))
                    }
                    NavigationLink {
                        UnitConverterView()
                    } label: {
                        Label(
                            isRU ? "Конвертер величин (CoreUnits)" : "Engineering Unit Converter (CoreUnits)",
                            systemImage: "arrow.left.arrow.right.square"
                        )
                        .font(.subheadline.weight(.medium))
                    }
                    NavigationLink {
                        PsychrometricsView()
                    } label: {
                        Label(
                            isRU ? "Психрометрия влажного воздуха (ASHRAE)" : "Moist Air Psychrometrics (ASHRAE)",
                            systemImage: "humidity.fill"
                        )
                        .font(.subheadline.weight(.medium))
                    }
                    NavigationLink {
                        EngineeringDiagnosticsHubView()
                    } label: {
                        Label(
                            isRU ? "Диагностика и утилиты (CalculationCore)" : "Diagnostics & Field Advisors",
                            systemImage: "stethoscope"
                        )
                        .font(.subheadline.weight(.medium))
                    }
                }

                Section(isRU ? "10 инженерных разделов" : "10 Engineering Modules") {
                    ForEach(EngineeringSection.allCases) { section in
                        NavigationLink(value: section) {
                            HStack(spacing: 14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Color.accentColor.opacity(0.12))
                                        .frame(width: 40, height: 40)
                                    Image(systemName: section.iconName)
                                        .foregroundStyle(Color.accentColor)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("\(section.indexNumber). \(section.title(isRU: isRU))")
                                        .font(.headline)
                                    Text(section.subtitle(isRU: isRU))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .navigationTitle(isRU ? "Калькуляторы" : "Modules")
            .navigationDestination(for: EngineeringSection.self) { section in
                ModuleWorkspaceView(section: section)
            }
        }
    }
}
