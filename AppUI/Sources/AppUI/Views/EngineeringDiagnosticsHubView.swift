import CalculationCore
import Foundation
import SwiftUI

/// Catalog hub exposing all 22 offline field engineering diagnostic estimators
/// with instant search and category filtering.
/// Reuses `AppTheme`, `EngineeringMetricCard`, and `EngineeringStatusBadges`
/// (zero bare colors, zero `do/catch` in `@ViewBuilder`, zero UI formulas).
public struct EngineeringDiagnosticsHubView: View {
    public enum DiagnosticCategory: String, CaseIterable, Identifiable, Sendable {
        case all
        case cycle
        case piping
        case roomsAndHX
        case waterAndTowers
        case safetyAndEnergy

        public var id: String { rawValue }

        public func title(isRU: Bool) -> String {
            switch self {
            case .all:
                return isRU ? "Все" : "All"
            case .cycle:
                return isRU ? "Цикл" : "Cycle"
            case .piping:
                return isRU ? "Трубы и ТРВ" : "Piping & Valves"
            case .roomsAndHX:
                return isRU ? "Камеры и ТО" : "Rooms & HX"
            case .waterAndTowers:
                return isRU ? "Вода и градирни" : "Water & Towers"
            case .safetyAndEnergy:
                return isRU ? "Безопасн. и тариф" : "Safety & Energy"
            }
        }
    }

    public struct DiagnosticToolItem: Identifiable, Sendable {
        public let id: String
        public let category: DiagnosticCategory
        public let titleRU: String
        public let titleEN: String
        public let estimatorType: String
        public let standardRef: String
        public let verificationLevel: VerificationBadge.Level
        public let systemImage: String
        public let summaryRU: String
        public let summaryEN: String
    }

    public static let tools: [DiagnosticToolItem] = [
        DiagnosticToolItem(
            id: "sh-sc-advisor",
            category: .cycle,
            titleRU: "Диагностика SH / SC",
            titleEN: "SH / SC Field Advisor",
            estimatorType: "SuperheatSubcoolingAdvisor",
            standardRef: "BITZER A-501",
            verificationLevel: .candidate,
            systemImage: "thermometer.medium",
            summaryRU: "Классификация нормы, недозаправки, перезаправки, риска залива и засорения ТРВ.",
            summaryEN: "Classifies normal, undercharge, overcharge, slugging risk, and restriction."
        ),
        DiagnosticToolItem(
            id: "condensation-checker",
            category: .roomsAndHX,
            titleRU: "Контроль конденсации",
            titleEN: "Moisture Condensation Checker",
            estimatorType: "MoistureCondensationChecker",
            standardRef: "ASHRAE Ch. 1",
            verificationLevel: .candidate,
            systemImage: "drop.triangle",
            summaryRU: "Проверка запаса до точки росы (T пов. − T росы) и риска обмерзания.",
            summaryEN: "Checks dew-point margin (T surf − T dew) and condensation/frost risk."
        ),
        DiagnosticToolItem(
            id: "defrost-estimator",
            category: .roomsAndHX,
            titleRU: "Энергия оттайки",
            titleEN: "Defrost Energy Estimator",
            estimatorType: "DefrostEnergyEstimator",
            standardRef: "ASHRAE Defrost Load",
            verificationLevel: .candidate,
            systemImage: "snowflake.slash",
            summaryRU: "Суточное энергопотребление и эквивалентный теплоприток оттайки.",
            summaryEN: "Daily defrost energy and equivalent cold-room heat load."
        ),
        DiagnosticToolItem(
            id: "heat-recovery-estimator",
            category: .roomsAndHX,
            titleRU: "Рекуперация тепла",
            titleEN: "Heat Recovery Estimator",
            estimatorType: "HeatRecoveryEstimator",
            standardRef: "First-Law Balance",
            verificationLevel: .candidate,
            systemImage: "flame",
            summaryRU: "Оценка утилизации теплоты перегрева/конденсации для ГВС.",
            summaryEN: "Desuperheating/condenser heat recovery and DHW mass flow check."
        ),
        DiagnosticToolItem(
            id: "energy-tariff-estimator",
            category: .safetyAndEnergy,
            titleRU: "Тарифы электроэнергии РФ",
            titleEN: "RF Energy Tariff Estimator",
            estimatorType: "EnergyTariffEstimator",
            standardRef: "PP RF No. 442",
            verificationLevel: .candidate,
            systemImage: "rublesign.circle",
            summaryRU: "Одно-, двух- и трёхзонный расчёт суточной стоимости электроэнергии.",
            summaryEN: "Single-, two-, and three-zone daily electricity cost estimator."
        ),
        DiagnosticToolItem(
            id: "oil-return-checker",
            category: .piping,
            titleRU: "Скорость возврата масла",
            titleEN: "Oil Return Velocity",
            estimatorType: "OilReturnVelocityChecker",
            standardRef: "ASHRAE Ch. 2 • BITZER A-501",
            verificationLevel: .candidate,
            systemImage: "arrow.up.circle",
            summaryRU: "Проверка минимальной скорости пара на всасывающей линии для возврата масла.",
            summaryEN: "Checks minimum suction-line vapor velocity for reliable oil return."
        ),
        DiagnosticToolItem(
            id: "flash-gas-checker",
            category: .piping,
            titleRU: "Вскипание в жидкостной",
            titleEN: "Liquid-Line Flash Gas",
            estimatorType: "LiquidLineFlashGasChecker",
            standardRef: "ASHRAE Ch. 2",
            verificationLevel: .candidate,
            systemImage: "drop.degreesign",
            summaryRU: "Проверка потерь давления на трение и подъём относительно точки пузырька перед ТРВ/ЭРВ.",
            summaryEN: "Checks static head and friction pressure drop vs T_bubble at the TXV/EEV inlet."
        ),
        DiagnosticToolItem(
            id: "insulation-thickness",
            category: .roomsAndHX,
            titleRU: "Толщина изоляции",
            titleEN: "Anti-Condensation Insulation",
            estimatorType: "InsulationThicknessEstimator",
            standardRef: "ISO 12241 • ASHRAE Ch. 23",
            verificationLevel: .candidate,
            systemImage: "square.stack.3d.up",
            summaryRU: "Минимальная толщина теплоизоляции для предотвращения конденсации на поверхности.",
            summaryEN: "Minimum insulation thickness to prevent surface condensation."
        ),
        DiagnosticToolItem(
            id: "pulldown-time",
            category: .roomsAndHX,
            titleRU: "Время выхода на режим",
            titleEN: "Cold-Room Pull-Down Time",
            estimatorType: "ColdRoomPullDownTimeEstimator",
            standardRef: "ASHRAE Ch. 24",
            verificationLevel: .candidate,
            systemImage: "clock.arrow.circlepath",
            summaryRU: "Оценка времени охлаждения продукта при заданном избытке холодопроизводительности.",
            summaryEN: "Estimates sensible product pull-down duration from net cooling capacity."
        ),
        DiagnosticToolItem(
            id: "condenser-fouling",
            category: .roomsAndHX,
            titleRU: "Загрязнение конденсатора",
            titleEN: "Condenser Fouling Impact",
            estimatorType: "CondenserFoulingImpactEstimator",
            standardRef: "TEMA • AHRI 450",
            verificationLevel: .candidate,
            systemImage: "aqi.medium",
            summaryRU: "Оценка роста температуры конденсации и перерасхода мощности при загрязнении.",
            summaryEN: "Evaluates condensing temperature rise and compressor power penalty from fouling."
        ),
        DiagnosticToolItem(
            id: "txv-eev-kv",
            category: .piping,
            titleRU: "Подбор Kv ТРВ / ЭРВ",
            titleEN: "TXV / EEV Orifice Kv",
            estimatorType: "EvaporatorSuperheatValveSizingEstimator",
            standardRef: "IEC 60534-2-1 • EN 12284",
            verificationLevel: .candidate,
            systemImage: "dial.medium",
            summaryRU: "Расчёт коэффициента пропускной способности Kv (м³/ч) для дросселирующих клапанов.",
            summaryEN: "Calculates incompressible liquid flow coefficient Kv (m³/h) for TXV/EEV sizing."
        ),
        DiagnosticToolItem(
            id: "prv-sizing",
            category: .safetyAndEnergy,
            titleRU: "Предохранительный клапан (ППК)",
            titleEN: "Pressure Relief Valve (PRV)",
            estimatorType: "PressureReliefValveSizingEstimator",
            standardRef: "EN 13136 • ASHRAE 15",
            verificationLevel: .candidate,
            systemImage: "exclamationmark.shield",
            summaryRU: "Минимальная пропускная способность ППК сосуда Q_m = f · D · L по явному коэффициенту f.",
            summaryEN: "Minimum vessel PRV discharge mass flow Q_m = f · D · L from explicit factor f."
        ),
        DiagnosticToolItem(
            id: "vfd-altitude-derating",
            category: .cycle,
            titleRU: "ЧРП и высотная коррекция",
            titleEN: "VFD & Altitude Derating",
            estimatorType: "CompressorPowerDeratingEstimator",
            standardRef: "ISO 2533 • IEC 60034-1",
            verificationLevel: .candidate,
            systemImage: "waveform.path.ecg",
            summaryRU: "Пересчёт мощности по частоте ЧРП и проверка охлаждения двигателя по высоте над уровнем моря.",
            summaryEN: "VFD frequency scaling and ISO 2533 altitude air-density motor cooling limit check."
        ),
        DiagnosticToolItem(
            id: "cooling-tower-approach",
            category: .waterAndTowers,
            titleRU: "Градирня: перепад и подход",
            titleEN: "Cooling Tower Approach",
            estimatorType: "CoolingTowerApproachEstimator",
            standardRef: "ASHRAE Ch. 40",
            verificationLevel: .candidate,
            systemImage: "wind.snow",
            summaryRU: "Расчёт перепада (Range), подхода к мокрому термометру (Approach) и теплосъёма градирни.",
            summaryEN: "Calculates cooling range, wet-bulb approach, and heat rejection of an evaporative cooling tower."
        ),
        DiagnosticToolItem(
            id: "refrigerant-charge",
            category: .cycle,
            titleRU: "Расчёт заправки контура",
            titleEN: "Refrigerant Charge Balance",
            estimatorType: "RefrigerantChargeEstimator",
            standardRef: "EN 378-1 • ASHRAE",
            verificationLevel: .candidate,
            systemImage: "cylinder.split.1x2",
            summaryRU: "Покомпонентный баланс массы хладагента (ресивер, конденсатор, испаритель) с явным коэффициентом заполнения.",
            summaryEN: "Component-level refrigerant charge balance (receiver, condenser, evaporator) using explicit fill fractions."
        ),
        DiagnosticToolItem(
            id: "pump-hydraulic-power",
            category: .waterAndTowers,
            titleRU: "Мощность насоса контура",
            titleEN: "Pump Hydraulic Power",
            estimatorType: "PumpHydraulicPowerEstimator",
            standardRef: "ISO 9906 • ASHRAE",
            verificationLevel: .candidate,
            systemImage: "drop.circle",
            summaryRU: "Гидравлическая, на валу и электрическая мощность насоса гликолевого/водяного контура.",
            summaryEN: "Hydraulic, shaft, and electrical power sizing for secondary-loop glycol/water pumps."
        ),
        DiagnosticToolItem(
            id: "subcooler-effectiveness",
            category: .cycle,
            titleRU: "Эффективность переохладителя",
            titleEN: "Subcooler / SLHX Effectiveness",
            estimatorType: "SubcoolerEffectivenessEstimator",
            standardRef: "ASHRAE SLHX",
            verificationLevel: .candidate,
            systemImage: "thermometer.snowflake",
            summaryRU: "Эффективность ε, теплосъём и подход внешнего переохладителя / РТО (SLHX).",
            summaryEN: "Effectiveness ε, subcooling duty, and cold-end approach of an external subcooler / SLHX."
        ),
        DiagnosticToolItem(
            id: "expansion-vessel-sizing",
            category: .waterAndTowers,
            titleRU: "Расширительный бак контура",
            titleEN: "Expansion Vessel Sizing",
            estimatorType: "ThermalExpansionVolumeEstimator",
            standardRef: "EN 12828 • DIN 4807",
            verificationLevel: .candidate,
            systemImage: "cylinder",
            summaryRU: "Объём теплового расширения и минимальный объём мембранного бака закрытого контура.",
            summaryEN: "Thermal expansion volume and minimum diaphragm vessel volume for closed-loop brine systems."
        ),
        DiagnosticToolItem(
            id: "pipe-heat-gain",
            category: .piping,
            titleRU: "Теплопритоки по трубе",
            titleEN: "Insulated Pipe Heat Gain",
            estimatorType: "PipeHeatGainEstimator",
            standardRef: "ISO 12241 • ASHRAE Ch. 23",
            verificationLevel: .candidate,
            systemImage: "pipe.and.drop",
            summaryRU: "Линейные и суммарные теплопритоки через цилиндрическую изоляцию трубопровода и температура поверхности.",
            summaryEN: "Heat gain per meter, total heat transfer, and outer surface temperature of insulated cylindrical pipes."
        ),
        DiagnosticToolItem(
            id: "ventilation-load",
            category: .roomsAndHX,
            titleRU: "Вентиляционная нагрузка",
            titleEN: "Ventilation / Infiltration Load",
            estimatorType: "VentilationCoolingLoadEstimator",
            standardRef: "ASHRAE Ch. 18",
            verificationLevel: .candidate,
            systemImage: "wind",
            summaryRU: "Разделение полной нагрузки наружного воздуха на явную и скрытую (влаговыпадение).",
            summaryEN: "Splits outdoor ventilation/infiltration air cooling load into sensible and latent components."
        ),
        DiagnosticToolItem(
            id: "cooling-water-blowdown",
            category: .waterAndTowers,
            titleRU: "Подпитка и продувка градирни",
            titleEN: "Cooling Tower Water Balance",
            estimatorType: "CoolingWaterBlowdownEstimator",
            standardRef: "ASHRAE Ch. 40",
            verificationLevel: .candidate,
            systemImage: "drop.halffull",
            summaryRU: "Баланс испарения, продувки, каплеуноса и подпиточной воды оборотного цикла.",
            summaryEN: "Evaporation, blowdown, drift loss, and make-up water mass balance for cooling towers."
        ),
        DiagnosticToolItem(
            id: "cooling-load-diversity",
            category: .roomsAndHX,
            titleRU: "Одновременность нагрузок камер",
            titleEN: "Multi-Room Load Diversity",
            estimatorType: "CoolingLoadDiversityEstimator",
            standardRef: "ASHRAE Ch. 16 • СП 60",
            verificationLevel: .candidate,
            systemImage: "square.grid.2x2",
            summaryRU: "Агрегация пиковых нагрузок нескольких камер с явным коэффициентом одновременности.",
            summaryEN: "Central-plant block load aggregation across multiple rooms with an explicit diversity factor."
        )
    ]

    public static func filteredTools(category: DiagnosticCategory, query: String) -> [DiagnosticToolItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return tools.filter { tool in
            let matchesCategory = (category == .all || tool.category == category)
            guard matchesCategory else { return false }
            guard !trimmed.isEmpty else { return true }
            return tool.titleRU.lowercased().contains(trimmed)
                || tool.titleEN.lowercased().contains(trimmed)
                || tool.summaryRU.lowercased().contains(trimmed)
                || tool.summaryEN.lowercased().contains(trimmed)
                || tool.standardRef.lowercased().contains(trimmed)
                || tool.id.lowercased().contains(trimmed)
        }
    }

    public static let pinnedToolsDefaultsKey = "rt_pinned_diagnostic_tools_v1"

    public static func loadPinnedToolIDs(defaults: UserDefaults = .standard) -> Set<String> {
        let validIDs = Set(tools.map(\.id))
        let stored = defaults.stringArray(forKey: pinnedToolsDefaultsKey) ?? []
        return Set(stored).intersection(validIDs)
    }

    public static func savePinnedToolIDs(_ ids: Set<String>, defaults: UserDefaults = .standard) {
        let validIDs = Set(tools.map(\.id))
        defaults.set(Array(ids.intersection(validIDs)).sorted(), forKey: pinnedToolsDefaultsKey)
    }

    public static func togglePinned(toolId: String, in current: Set<String>) -> Set<String> {
        guard tools.contains(where: { $0.id == toolId }) else { return current }
        var updated = current
        if updated.contains(toolId) {
            updated.remove(toolId)
        } else {
            updated.insert(toolId)
        }
        return updated
    }

    @Environment(AppEnvironment.self) private var env
    @State private var selectedCategory: DiagnosticCategory = .all
    @State private var searchText: String = ""
    @State private var pinnedToolIDs: Set<String> = EngineeringDiagnosticsHubView.loadPinnedToolIDs()

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let filtered = Self.filteredTools(category: selectedCategory, query: searchText)
        let pinnedFiltered = filtered.filter { pinnedToolIDs.contains($0.id) }
        let otherFiltered = filtered.filter { !pinnedToolIDs.contains($0.id) }

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.cardPadding) {
                NavigationLink {
                    SymptomTroubleshooterView()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "stethoscope")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(.white.opacity(0.18))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(isRU ? "Диагност по симптомам" : "Symptom Troubleshooter")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text(isRU ? "12 типовых неисправностей • LP/HP/SH/SC" : "12 typical faults • LP/HP/SH/SC")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.88))
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .padding(AppTheme.cardPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.heroGradient)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius, style: .continuous))
                }
                .buttonStyle(.plain)

                EngineeringMetricCard(
                    title: isRU ? "Диагностических модулей" : "Diagnostic Estimators",
                    value: "\(filtered.count)",
                    unit: isRU ? "из \(Self.tools.count)" : "of \(Self.tools.count)",
                    status: .valid,
                    subtitle: isRU
                        ? "Все \(Self.tools.count) интерактивных калькуляторов работают локально без интернета."
                        : "All \(Self.tools.count) interactive calculators run locally offline.",
                    isRU: isRU
                )

                EngineeringBannerView(
                    status: .warning,
                    title: isRU ? "Предварительная оценка" : "Preliminary Estimator",
                    message: isRU
                        ? "Инструменты предназначены для быстрой полевой диагностики и ожидают независимой эталонной сверки."
                        : "Advisors provide quick field diagnostics and await independent reference sign-off.",
                    isRU: isRU
                )

                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        Text(isRU ? "Давление: бар (абс.) / бар (изб.)" : "Pressure: bar(a) / bar(g)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        HelpInfoButton(help: EngineeringHelpCatalog.pressureScale, isRU: isRU)
                    }
                    HStack(spacing: 4) {
                        Text(isRU ? "ΔP и масло" : "ΔP & oil")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        HelpInfoButton(help: EngineeringHelpCatalog.pipingDeltaP, isRU: isRU)
                    }
                    Spacer()
                }
                .padding(.horizontal, 4)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(DiagnosticCategory.allCases) { category in
                            let isSelected = (category == selectedCategory)
                            Button {
                                AppHaptics.selection()
                                selectedCategory = category
                            } label: {
                                Text(category.title(isRU: isRU))
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(isSelected ? AppTheme.accent : AppTheme.cardBackground)
                                    .foregroundStyle(isSelected ? .white : .primary)
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(isSelected ? AppTheme.accent : AppTheme.subtleBorder, lineWidth: 1)
                                    )
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 2)
                }

                if filtered.isEmpty {
                    EngineeringDivider(label: isRU ? "Утилиты" : "Tools")
                    Text(
                        isRU
                            ? "Инструменты по вашему запросу не найдены."
                            : "No diagnostic tools match your filter."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
                    .engineeringCard()
                } else {
                    if !pinnedFiltered.isEmpty {
                        EngineeringDivider(label: isRU ? "Закреплённые" : "Pinned")
                        ForEach(pinnedFiltered) { tool in
                            toolCard(tool, isRU: isRU)
                        }
                    }

                    if !otherFiltered.isEmpty {
                        EngineeringDivider(label: isRU ? "Утилиты" : "Tools")
                        ForEach(otherFiltered) { tool in
                            toolCard(tool, isRU: isRU)
                        }
                    }
                }
            }
            .padding(AppTheme.cardPadding)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(isRU ? "Диагностика" : "Diagnostics Hub")
        .searchable(
            text: $searchText,
            prompt: isRU ? "Поиск инструмента или стандарта" : "Search tool or standard"
        )
    }

    @ViewBuilder
    private func toolCard(_ tool: DiagnosticToolItem, isRU: Bool) -> some View {
        let isPinned = pinnedToolIDs.contains(tool.id)
        NavigationLink {
            DiagnosticToolDetailView(tool: tool)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                EngineeringSectionHeader(
                    title: isRU ? tool.titleRU : tool.titleEN,
                    subtitle: tool.standardRef,
                    systemImage: tool.systemImage,
                    verificationLevel: tool.verificationLevel,
                    isRU: isRU
                )
                .padding(.trailing, 36)

                Text(isRU ? tool.summaryRU : tool.summaryEN)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .engineeringCard()
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Button {
                AppHaptics.selection()
                pinnedToolIDs = Self.togglePinned(toolId: tool.id, in: pinnedToolIDs)
                Self.savePinnedToolIDs(pinnedToolIDs)
            } label: {
                Image(systemName: isPinned ? "star.fill" : "star")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isPinned ? .orange : .secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
            .padding(.trailing, 2)
            .accessibilityLabel(
                isRU
                    ? (isPinned ? "Открепить \(tool.titleRU)" : "Закрепить \(tool.titleRU)")
                    : (isPinned ? "Unpin \(tool.titleEN)" : "Pin \(tool.titleEN)")
            )
        }
    }
}
