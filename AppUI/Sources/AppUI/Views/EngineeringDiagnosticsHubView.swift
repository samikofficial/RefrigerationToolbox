import CalculationCore
import SwiftUI

/// Catalog hub exposing the field engineering diagnostic estimators
/// (`SuperheatSubcoolingAdvisor`, `MoistureCondensationChecker`, `DefrostEnergyEstimator`,
/// `HeatRecoveryEstimator`, `EnergyTariffEstimator`).
/// Reuses `AppTheme`, `EngineeringMetricCard`, and `EngineeringStatusBadges`
/// (zero bare colors, zero `do/catch` in `@ViewBuilder`, zero UI formulas).
public struct EngineeringDiagnosticsHubView: View {
    public struct DiagnosticToolItem: Identifiable, Sendable {
        public let id: String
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
            titleRU: "Диагностика SH / SC",
            titleEN: "SH / SC Field Advisor",
            estimatorType: "SuperheatSubcoolingAdvisor",
            standardRef: "BITZER A-501 • M11",
            verificationLevel: .candidate,
            systemImage: "thermometer.medium",
            summaryRU: "Классификация нормы, недозаправки, перезаправки, риска залива и засорения ТРВ.",
            summaryEN: "Classifies normal, undercharge, overcharge, slugging risk, and restriction."
        ),
        DiagnosticToolItem(
            id: "condensation-checker",
            titleRU: "Контроль конденсации",
            titleEN: "Moisture Condensation Checker",
            estimatorType: "MoistureCondensationChecker",
            standardRef: "ASHRAE Ch. 1",
            verificationLevel: .candidate,
            systemImage: "drop.triangle",
            summaryRU: "Проверка запаса до точки росы (T_surf − T_dew) и риска обмерзания.",
            summaryEN: "Checks dew-point margin (T_surf − T_dew) and condensation/frost risk."
        ),
        DiagnosticToolItem(
            id: "defrost-estimator",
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
            titleRU: "Тарифы электроэнергии РФ",
            titleEN: "RF Energy Tariff Estimator",
            estimatorType: "EnergyTariffEstimator",
            standardRef: "PP RF No. 442",
            verificationLevel: .candidate,
            systemImage: "rublesign.circle",
            summaryRU: "Одно-, двух- и трёхзонный расчёт суточной стоимости электроэнергии.",
            summaryEN: "Single-, two-, and three-zone daily electricity cost estimator."
        )
    ]

    @Environment(AppEnvironment.self) private var env

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.cardPadding) {
                EngineeringMetricCard(
                    title: isRU ? "Диагностических модулей" : "Diagnostic Estimators",
                    value: "\(Self.tools.count)",
                    unit: isRU ? "инструм." : "tools",
                    status: .valid,
                    subtitle: isRU
                        ? "Все 5 интерактивных калькуляторов работают локально в CalculationCore."
                        : "All 5 interactive calculators execute locally inside CalculationCore.",
                    isRU: isRU
                )

                EngineeringBannerView(
                    status: .warning,
                    title: isRU ? "Статус верификации: CANDIDATE" : "Verification Status: CANDIDATE",
                    message: isRU
                        ? "Инструменты доступны в ядре CalculationCore и ожидают независимой эталонной приёмки (AGENTS.md §2.9)."
                        : "Advisors execute locally in CalculationCore and await independent reference sign-off (AGENTS.md §2.9).",
                    isRU: isRU
                )

                EngineeringDivider(label: isRU ? "Диагностические утилиты" : "Field Advisors")

                ForEach(Self.tools) { tool in
                    NavigationLink {
                        DiagnosticToolDetailView(tool: tool)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            EngineeringSectionHeader(
                                title: isRU ? tool.titleRU : tool.titleEN,
                                subtitle: "\(tool.estimatorType) • \(tool.standardRef)",
                                systemImage: tool.systemImage,
                                verificationLevel: tool.verificationLevel
                            )

                            Text(isRU ? tool.summaryRU : tool.summaryEN)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .engineeringCard()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(AppTheme.cardPadding)
        }
        .navigationTitle(isRU ? "Диагностика" : "Diagnostics Hub")
    }
}
