import CalculationCore
import CoreUnits
import EquipmentDatabase
import ReportEngine
import SwiftUI
import ThermoEngine

/// Typed input form router for all 15 engineering modules (`04-ios-appui-architecture.md` §3.2).
public struct ModuleInputViews: View {
    @Bindable public var vm: ModuleWorkspaceViewModel
    @Environment(AppEnvironment.self) private var env

    public init(vm: ModuleWorkspaceViewModel) {
        self.vm = vm
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let isDetailed = vm.mode == .detailed

        switch vm.activeModule {
        case .m01:
            m01Inputs(isRU: isRU, isDetailed: isDetailed)
        case .m02:
            m02Inputs(isRU: isRU, isDetailed: isDetailed)
        case .m03:
            m03Inputs(isRU: isRU, isDetailed: isDetailed)
        case .m11:
            m11Inputs(isRU: isRU)
        case .m12:
            m12Inputs(isRU: isRU)
        case .m13:
            m13Inputs(isRU: isRU)
        case .m14:
            m14Inputs(isRU: isRU)
        case .m15:
            m15Inputs(isRU: isRU)
        case .m04:
            m04Inputs(isRU: isRU)
        case .m05:
            m05Inputs(isRU: isRU)
        case .m06:
            m06Inputs(isRU: isRU)
        case .m07:
            m07Inputs(isRU: isRU)
        case .m08:
            m08Inputs(isRU: isRU)
        case .m09:
            m09Inputs(isRU: isRU)
        case .m10:
            linkedModuleCard(module: vm.activeModule, isRU: isRU)
        }
    }

    // MARK: - M01 Cycle
    @ViewBuilder
    private func m01Inputs(isRU: Bool, isDetailed: Bool) -> some View {
        Section(isRU ? "Быстрые режимы" : "Quick Presets") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    cyclePresetChip(title: isRU ? "Охлаждение −10/+40°" : "MT −10/+40°", t0: "-10.0", tc: "40.0", sh: "7.0", sc: "3.0")
                    cyclePresetChip(title: isRU ? "Морозилка −28/+40°" : "LT −28/+40°", t0: "-28.0", tc: "40.0", sh: "7.0", sc: "3.0")
                    cyclePresetChip(title: isRU ? "Кондиц. +5/+45°" : "AC +5/+45°", t0: "5.0", tc: "45.0", sh: "5.0", sc: "3.0")
                }
                .padding(.vertical, 2)
            }
        }

        Section(isRU ? "Хладагент и насыщение" : "Refrigerant & Saturation") {
            refrigerantPicker(isRU: isRU)
            TemperatureReferencePicker(reference: $vm.tempReference, refrigerant: vm.refrigerant, isRU: isRU)

            Toggle(isRU ? "Задать кипение давлением" : "Specify Evap by Pressure", isOn: $vm.evapInputByPressure)
            if vm.evapInputByPressure {
                PressureInputField(
                    title: isRU ? "Давление кипения (P₀)" : "Evaporating Pressure (P₀)",
                    valueText: $vm.evapPressureText,
                    scale: Bindable(env).unitPreferences.pressureScale,
                    atmosphericReference: env.unitPreferences.atmosphericReference,
                    isRU: isRU
                )
            } else {
                NumericQuantityField(
                    label: isRU ? "Темп. кипения (t₀)" : "Evaporating Temp (t₀)",
                    unit: "°C",
                    text: $vm.evapTempText,
                    subtitle: isRU ? "Обычно на 6–10 °C ниже воздуха в камере" : "Typically 6–10 K below room air",
                    help: EngineeringHelpCatalog.evaporatingTemp,
                    isRU: isRU
                )
            }

            Toggle(isRU ? "Задать конденсацию давлением" : "Specify Cond by Pressure", isOn: $vm.condInputByPressure)
            if vm.condInputByPressure {
                PressureInputField(
                    title: isRU ? "Давление конденсации (Pc)" : "Condensing Pressure (Pc)",
                    valueText: $vm.condPressureText,
                    scale: Bindable(env).unitPreferences.pressureScale,
                    atmosphericReference: env.unitPreferences.atmosphericReference,
                    isRU: isRU
                )
            } else {
                NumericQuantityField(
                    label: isRU ? "Темп. конденсации (tc)" : "Condensing Temp (tc)",
                    unit: "°C",
                    text: $vm.condTempText,
                    subtitle: isRU ? "Обычно на 10–15 °C выше улицы" : "Typically 10–15 K above ambient",
                    help: EngineeringHelpCatalog.condensingTemp,
                    isRU: isRU
                )
            }

            NumericQuantityField(
                label: isRU ? "Перегрев (SH)" : "Superheat (SH)",
                unit: isRU ? "К" : "ΔK",
                text: $vm.superheatText,
                subtitle: isRU ? "От насыщенного пара (dew) • норма 5–8 К" : "From dew point • typical 5–8 K",
                help: EngineeringHelpCatalog.superheat,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Переохлаждение (SC)" : "Subcooling (SC)",
                unit: isRU ? "К" : "ΔK",
                text: $vm.subcoolingText,
                subtitle: isRU ? "От насыщенной жидкости (bubble) • норма 2–5 К" : "From bubble point • typical 2–5 K",
                help: EngineeringHelpCatalog.subcooling,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Холодопроизводительность (Q₀)" : "Cooling Capacity (Q₀)",
                unit: isRU ? "кВт" : "kW",
                text: $vm.coolingCapacityText,
                subtitle: isRU ? "Сколько тепла нужно отводить из объекта" : "Heat removal rate at evaporator",
                help: EngineeringHelpCatalog.coolingCapacity,
                isRU: isRU
            )

            if isDetailed {
                NumericQuantityField(
                    label: isRU ? "Вредный перегрев линии" : "Suction Line Superheat",
                    unit: isRU ? "К" : "ΔK",
                    text: $vm.suctionLineSuperheatText,
                    isHighlightedError: vm.suctionLineSuperheatText.isEmpty,
                    subtitle: isRU ? "Нагрев трубы всасывания вне камеры" : "Non-useful suction pipe heat gain",
                    help: EngineeringHelpCatalog.suctionLineSuperheat,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Изоэнтропный КПД (ηᵢ)" : "Isentropic Efficiency (ηᵢ)",
                    unit: "%",
                    text: $vm.isentropicEffText,
                    isHighlightedError: vm.isentropicEffText.isEmpty,
                    subtitle: isRU ? "Качество сжатия газа (обычно 65–78 %)" : "Gas compression quality (65–78%)",
                    help: EngineeringHelpCatalog.isentropicEfficiency,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Электромех. КПД (ηₑₘ)" : "Electromechanical Eff. (ηₑₘ)",
                    unit: "%",
                    text: $vm.electromechanicalEffText,
                    isHighlightedError: vm.electromechanicalEffText.isEmpty,
                    subtitle: isRU ? "Потери мотора и механики (85–93 %)" : "Motor & bearing losses (85–93%)",
                    help: EngineeringHelpCatalog.electromechanicalEfficiency,
                    isRU: isRU
                )
            }
        }
    }

    private func cyclePresetChip(title: String, t0: String, tc: String, sh: String, sc: String) -> some View {
        Button {
            vm.evapInputByPressure = false
            vm.condInputByPressure = false
            vm.evapTempText = t0
            vm.condTempText = tc
            vm.superheatText = sh
            vm.subcoolingText = sc
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(AppTheme.accent.opacity(0.10))
                .foregroundStyle(AppTheme.accent)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - M02 Cold Room
    @ViewBuilder
    private func m02Inputs(isRU: Bool, isDetailed: Bool) -> some View {
        Section(isRU ? "Геометрия и климат камеры" : "Chamber Geometry & Climate") {
            if let climate = env.rfClimateDataset {
                Picker(isRU ? "Город" : "City", selection: Binding(
                    get: { vm.selectedRFCityRU },
                    set: { city in
                        vm.selectedRFCityRU = city
                        if let st = climate.stations.first(where: { $0.cityRU == city }) {
                            vm.ambientTempText = EngineeringFormatting.formatNumber(st.tExt098.value(in: .celsius), decimals: 1, language: .en)
                        }
                    }
                )) {
                    ForEach(climate.stations, id: \.cityRU) { st in
                        Text(isRU ? st.cityRU : st.cityEN).tag(st.cityRU)
                    }
                }
                if let activeStation = climate.stations.first(where: { $0.cityRU == vm.selectedRFCityRU }) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(activeStation.sourceCitation)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Label(
                            climate.header.verificationStatus == "pending_pdf_verification"
                                ? (isRU ? "Ожидает сверки с PDF" : "Pending PDF check")
                                : climate.header.verificationStatus,
                            systemImage: "doc.badge.clock"
                        )
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            NumericQuantityField(label: isRU ? "Длина L" : "Length L", unit: isRU ? "м" : "m", text: $vm.roomLengthText)
            NumericQuantityField(label: isRU ? "Ширина W" : "Width W", unit: isRU ? "м" : "m", text: $vm.roomWidthText)
            NumericQuantityField(label: isRU ? "Высота H" : "Height H", unit: isRU ? "м" : "m", text: $vm.roomHeightText)
            NumericQuantityField(label: isRU ? "Т в камере" : "Chamber Air T", unit: "°C", text: $vm.chamberAirTempText)
            NumericQuantityField(label: isRU ? "Влажность в камере" : "Chamber RH", unit: "%", text: $vm.chamberRHText)
            NumericQuantityField(label: isRU ? "Т наружная" : "Ambient Temp", unit: "°C", text: $vm.ambientTempText)
            NumericQuantityField(
                label: isRU ? "Толщина изоляции" : "Insulation Thickness",
                unit: isRU ? "мм" : "mm",
                text: $vm.insulationThicknessMMText,
                subtitle: isRU ? "Сэндвич-панели ППУ: обычно 60–150 мм" : "PIR/PUR sandwich panels: typically 60–150 mm",
                help: EngineeringHelpCatalog.coldRoomHeatLoad,
                isRU: isRU
            )
            if isDetailed {
                NumericQuantityField(
                    label: isRU ? "Теплопроводность λ" : "Conductivity λ",
                    unit: isRU ? "Вт/(м·К)" : "W/m·K",
                    text: $vm.insulationConductivityText,
                    isHighlightedError: vm.insulationConductivityText.isEmpty,
                    subtitle: isRU ? "ППУ: ~0,022–0,028 Вт/(м·К)" : "PUR foam: ~0.022–0.028 W/m·K",
                    help: EngineeringHelpCatalog.coldRoomHeatLoad,
                    isRU: isRU
                )
                NumericQuantityField(
                    label: isRU ? "Т под полом (грунт)" : "Sub-floor Temp",
                    unit: "°C",
                    text: $vm.m02FloorAmbientTempCText
                )
                NumericQuantityField(
                    label: isRU ? "Теплоотдача пов. α" : "Surface Film α",
                    unit: "Вт/(м²·К)",
                    text: $vm.m02SurfaceFilmCoeffText
                )
                HStack {
                    NumericQuantityField(
                        label: isRU ? "Коэфф. солнца ξ" : "Solar Factor ξ",
                        unit: "",
                        text: $vm.m02SolarFactorText
                    )
                    HelpInfoButton(
                        title: isRU ? "Коэффициент солнечной радиации ξ" : "Solar Radiation Factor ξ",
                        summary: isRU
                            ? "Учитывает нагрев кровли и солнечных стен (СП 109.13330 / Курылев). 1,0 — в тени; 1,1–1,2 — солнечная сторона или тёмная крыша."
                            : "Accounts for solar heating of roof and sun-facing walls (SP 109.13330 / Kurylev). 1.0 = shaded; 1.1–1.2 = sun-exposed.",
                        typicalRange: "1.0 – 1.2 (макс. 1.5)"
                    )
                }
                Toggle(isRU ? "Поэлементный расчёт ограждений (стены / кровля / пол)" : "Per-surface envelope (walls / roof / floor)", isOn: $vm.m02UseCustomSurfaces)
                if vm.m02UseCustomSurfaces {
                    NumericQuantityField(label: isRU ? "Т кровли (наружн.)" : "Roof Outside T", unit: "°C", text: $vm.m02RoofAmbientTempCText)
                    NumericQuantityField(label: isRU ? "U кровли" : "Roof U-Value", unit: "Вт/(м²·К)", text: $vm.m02RoofUValueText)
                    NumericQuantityField(label: isRU ? "Коэфф. солнца ξ (кровля)" : "Roof Solar ξ", unit: "", text: $vm.m02RoofSolarXiText)
                    NumericQuantityField(label: isRU ? "Площадь южной стены" : "South Wall Area", unit: "м²", text: $vm.m02SouthWallAreaM2Text)
                    NumericQuantityField(label: isRU ? "Т южной стены" : "South Wall T", unit: "°C", text: $vm.m02SouthWallTempCText)
                    NumericQuantityField(label: isRU ? "Коэфф. солнца ξ (юг)" : "South Wall Solar ξ", unit: "", text: $vm.m02SouthWallSolarXiText)
                    NumericQuantityField(label: isRU ? "U пола" : "Floor U-Value", unit: "Вт/(м²·К)", text: $vm.m02FloorUValueText)
                }
            }
        }
        Section(isRU ? "Продукт и эксплуатация" : "Product & Operations") {
            NumericQuantityField(
                label: isRU ? "Суточный оборот" : "Daily Turnover",
                unit: isRU ? "кг" : "kg",
                text: $vm.dailyTurnoverText,
                subtitle: isRU ? "Масса нового продукта, загружаемого за сутки" : "New product mass entering per day",
                help: EngineeringHelpCatalog.coldRoomHeatLoad,
                isRU: isRU
            )
            NumericQuantityField(label: isRU ? "Загрузка камеры" : "Stored Mass", unit: isRU ? "кг" : "kg", text: $vm.storedMassText)
            NumericQuantityField(label: isRU ? "Т поступления" : "Incoming T", unit: "°C", text: $vm.incomingTempText)
            NumericQuantityField(label: isRU ? "Т конечная" : "Target T", unit: "°C", text: $vm.targetTempText)
            NumericQuantityField(label: isRU ? "Освещение" : "Lighting Power", unit: isRU ? "кВт" : "kW", text: $vm.lightingPowerText)
            NumericQuantityField(label: isRU ? "Вентиляторы ВО" : "Evap Fans Power", unit: isRU ? "кВт" : "kW", text: $vm.fanPowerText)
            if isDetailed {
                NumericQuantityField(label: isRU ? "Время охлаждения продукта" : "Product Cooling Time", unit: isRU ? "ч" : "h", text: $vm.m02ProductCoolingHoursText)
                NumericQuantityField(label: isRU ? "Освещение (часы/сут)" : "Lighting Hours / Day", unit: isRU ? "ч" : "h", text: $vm.m02LightingHoursText)
                NumericQuantityField(label: isRU ? "Работа компрессора" : "Compressor Runtime", unit: isRU ? "ч/сут" : "h/day", text: $vm.m02RuntimeHoursText)
                NumericQuantityField(label: isRU ? "Коэффициент запаса" : "Safety Factor", unit: "%", text: $vm.m02SafetyFactorPctText)
                Toggle(isRU ? "Инфильтрация по двери (Gosney–Olama)" : "Door Infiltration (Gosney–Olama)", isOn: $vm.m02UseDoorInfiltration)
                if vm.m02UseDoorInfiltration {
                    NumericQuantityField(label: isRU ? "Высота проёма" : "Door Height", unit: isRU ? "м" : "m", text: $vm.m02DoorHeightMText)
                    NumericQuantityField(label: isRU ? "Ширина проёма" : "Door Width", unit: isRU ? "м" : "m", text: $vm.m02DoorWidthMText)
                    NumericQuantityField(label: isRU ? "Открыта в сутки" : "Open Time / Day", unit: isRU ? "ч" : "h", text: $vm.m02DoorOpenHoursText)
                    NumericQuantityField(label: isRU ? "КПД завесы (ПВХ/возд.)" : "Curtain Effectiveness", unit: "%", text: $vm.m02DoorCurtainPctText)
                } else {
                    NumericQuantityField(label: isRU ? "Кратность воздухообмена" : "Air Changes / Day", unit: "1/сут", text: $vm.m02AirChangesPerDayText)
                }
            }
            NavigationLink {
                PsychrometricsView()
            } label: {
                Label(
                    isRU ? "Психрометрия / точка росы (ASHRAE)" : "Psychrometrics / Dew Point (ASHRAE)",
                    systemImage: "humidity.fill"
                )
            }
        }
    }

    // MARK: - M03 Compressor
    @ViewBuilder
    private func m03Inputs(isRU: Bool, isDetailed: Bool) -> some View {
        Section(isRU ? "Рабочая точка и привод" : "Operating Point & Drive") {
            refrigerantPicker(isRU: isRU)
            TemperatureReferencePicker(reference: $vm.tempReference, refrigerant: vm.refrigerant, isRU: isRU)
            NumericQuantityField(
                label: isRU ? "Темп. кипения (t₀)" : "Evaporating Temp (t₀)",
                unit: "°C",
                text: $vm.evapTempText,
                subtitle: isRU ? "Обычно на 6–10 °C ниже воздуха в камере" : "Typically 6–10 K below room air",
                help: EngineeringHelpCatalog.evaporatingTemp,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Темп. конденсации (tc)" : "Condensing Temp (tc)",
                unit: "°C",
                text: $vm.condTempText,
                subtitle: isRU ? "Обычно на 10–15 °C выше улицы" : "Typically 10–15 K above ambient",
                help: EngineeringHelpCatalog.condensingTemp,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Перегрев (SH, от dew)" : "Superheat SH (dew)",
                unit: isRU ? "К" : "ΔK",
                text: $vm.superheatText,
                help: EngineeringHelpCatalog.superheat,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Переохлаждение (SC, от bubble)" : "Subcooling SC (bubble)",
                unit: isRU ? "К" : "ΔK",
                text: $vm.subcoolingText,
                help: EngineeringHelpCatalog.subcooling,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Требуемая Q₀" : "Required Q₀",
                unit: isRU ? "кВт" : "kW",
                text: $vm.coolingCapacityText,
                subtitle: isRU ? "Целевая холодопроизводительность подбора" : "Target cooling capacity for selection",
                help: EngineeringHelpCatalog.coolingCapacity,
                isRU: isRU
            )
            NumericQuantityField(label: isRU ? "Частота питания" : "Supply Frequency", unit: isRU ? "Гц" : "Hz", text: $vm.frequencyHzText)
            Toggle(isRU ? "Работа с ЧРП (VFD / FI)" : "VFD Operation (FI)", isOn: $vm.isVfdOperation)
            Stepper(
                isRU ? "Компрессоров в параллели: \(vm.parallelCount)" : "Parallel Compressors: \(vm.parallelCount)",
                value: $vm.parallelCount,
                in: 1...8
            )
        }
    }

    // MARK: - M11 P/T & SH/SC
    @ViewBuilder
    private func m11Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Режим диагностики" : "Diagnostic Mode") {
            refrigerantPicker(isRU: isRU)
            Picker(isRU ? "Операция" : "Operation", selection: $vm.m11ModeIndex) {
                Text("P(T)").tag(0)
                Text("T(P)").tag(1)
                Text("SH / SC").tag(2)
            }
            .pickerStyle(.segmented)

            if vm.m11ModeIndex == 0 {
                TemperatureReferencePicker(reference: $vm.tempReference, refrigerant: vm.refrigerant, isRU: isRU)
                NumericQuantityField(label: isRU ? "Температура T" : "Temperature T", unit: "°C", text: $vm.evapTempText)
            } else if vm.m11ModeIndex == 1 {
                PressureInputField(
                    title: isRU ? "Давление насыщения P" : "Saturation Pressure P",
                    valueText: $vm.evapPressureText,
                    scale: Bindable(env).unitPreferences.pressureScale,
                    atmosphericReference: env.unitPreferences.atmosphericReference
                )
            } else {
                PressureInputField(
                    title: isRU ? "Давление всасывания" : "Suction Pressure",
                    valueText: $vm.m11SuctionPressureText,
                    scale: Bindable(env).unitPreferences.pressureScale,
                    atmosphericReference: env.unitPreferences.atmosphericReference
                )
                NumericQuantityField(label: isRU ? "Т газа всасывания" : "Suction Gas T", unit: "°C", text: $vm.m11SuctionGasTempText)
                PressureInputField(
                    title: isRU ? "Давление жидкости" : "Liquid Pressure",
                    valueText: $vm.m11LiquidPressureText,
                    scale: Bindable(env).unitPreferences.pressureScale,
                    atmosphericReference: env.unitPreferences.atmosphericReference
                )
                NumericQuantityField(label: isRU ? "Т жидкости" : "Liquid T", unit: "°C", text: $vm.m11LiquidTempText)
            }
        }
    }

    // MARK: - M12 Product Freezing
    @ViewBuilder
    private func m12Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Охлаждение и заморозка" : "Product Cooling & Freezing") {
            if let foods = env.foodPropertiesDataset {
                Picker(isRU ? "Продукт (ASHRAE Табл. 3)" : "Product (ASHRAE Table 3)", selection: $vm.selectedFoodProductId) {
                    ForEach(foods.products, id: \.productId) { item in
                        Text(isRU ? item.nameRU : item.nameEN).tag(item.productId)
                    }
                }
                if let selected = foods.products.first(where: { $0.productId == vm.selectedFoodProductId }) {
                    let lang: ReportLanguage = isRU ? .ru : .en
                    let tCrStr = EngineeringFormatting.formatNumber(selected.cryoscopicTemp.value(in: .celsius), decimals: 1, language: lang)
                    let cpPlusStr = EngineeringFormatting.formatNumber(selected.cpAboveFreezing.value(in: .kilojoulePerKgK), decimals: 2, language: lang)
                    let cpMinusStr = EngineeringFormatting.formatNumber(selected.cpBelowFreezing.value(in: .kilojoulePerKgK), decimals: 2, language: lang)
                    let lStr = EngineeringFormatting.formatNumber(selected.latentHeat.value(in: .kilojoulePerKg), decimals: 1, language: lang)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            isRU
                                ? "T_кр=\(tCrStr) °C | Cp+=\(cpPlusStr) | Cp-=\(cpMinusStr) кДж/(кг·К) | L=\(lStr) кДж/кг"
                                : "T_cr=\(tCrStr) °C | Cp+=\(cpPlusStr) | Cp-=\(cpMinusStr) kJ/(kg·K) | L=\(lStr) kJ/kg"
                        )
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.teal)
                        Label(foods.header.verificationStatus, systemImage: "doc.badge.clock")
                            .font(.caption2.monospaced())
                            .foregroundStyle(AppTheme.statusWarning)
                    }
                }
            }
            NumericQuantityField(label: isRU ? "Масса партии" : "Batch Mass", unit: isRU ? "кг" : "kg", text: $vm.m12BatchMassText)
            NumericQuantityField(label: isRU ? "Начальная Т" : "Initial Temp", unit: "°C", text: $vm.m12InitialTempText)
            NumericQuantityField(label: isRU ? "Конечная Т" : "Target Temp", unit: "°C", text: $vm.m12TargetTempText)
            NumericQuantityField(label: isRU ? "Длительность цикла" : "Process Duration", unit: isRU ? "ч" : "h", text: $vm.m12DurationHoursText)
            NumericQuantityField(label: isRU ? "Т воздуха в камере" : "Chamber Air T", unit: "°C", text: $vm.m12ChamberAirTempText)
        }
    }

    // MARK: - M13 Electrical
    @ViewBuilder
    private func m13Inputs(isRU: Bool) -> some View {
        let lang: ReportLanguage = isRU ? .ru : .en
        Section {
            if let pue7 = env.pue7CablesDataset {
                let rhoStr = EngineeringFormatting.formatNumber(pue7.copperResistivity20C.value(in: .ohmSquareMillimeterPerMeter), decimals: 6, language: lang)
                Text(
                    isRU
                        ? "Загружено \(pue7.cables.count) сечений ПУЭ-7 Табл. 1.3.6 (ρ=\(rhoStr) Ом·мм²/м)"
                        : "Loaded \(pue7.cables.count) PUE-7 Table 1.3.6 sections (ρ=\(rhoStr) Ω·mm²/m)"
                )
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.teal)
            }
            Picker(isRU ? "Категория нагрузки" : "Load Category", selection: $vm.m13LoadCategory) {
                Text(isRU ? "Компрессор" : "Compressor").tag(M13LoadCategory.compressor)
                Text(isRU ? "ТЭН оттайки" : "Defrost Heater").tag(M13LoadCategory.defrostHeater)
                Text(isRU ? "Вентилятор ВОП" : "Evaporator Fan").tag(M13LoadCategory.evaporatorFan)
                Text(isRU ? "Вентилятор конд." : "Condenser Fan").tag(M13LoadCategory.condenserFan)
                Text(isRU ? "Насос" : "Pump").tag(M13LoadCategory.pump)
            }
            if vm.m13LoadCategory == .compressor, !vm.m13IsSinglePhase, let queryService = env.compressorQueryService {
                Picker(isRU ? "Компрессор BITZER" : "BITZER Compressor", selection: Binding(
                    get: { vm.selectedM13CompressorId },
                    set: { newId in
                        vm.selectedM13CompressorId = newId
                        if let comp = queryService.records.first(where: { $0.compressorId == newId }),
                           let mra = comp.maxOperatingCurrent {
                            vm.m13MotorMRAText = EngineeringFormatting.formatNumber(mra.value(in: .ampere), decimals: 1, language: .en)
                        }
                    }
                )) {
                    Text(isRU ? "Ручной ввод токов" : "Manual current entry").tag("")
                    ForEach(queryService.query(.init(sortBy: .modelAscending)), id: \.compressorId) { comp in
                        let mraTag = comp.maxOperatingCurrent.map {
                            "\(EngineeringFormatting.formatNumber($0.value(in: .ampere), decimals: 1, language: lang)) \(isRU ? "А" : "A")"
                        } ?? (isRU ? "MRA=н/д" : "MRA=n/a")
                        Text("\(comp.model) (\(mraTag))").tag(comp.compressorId)
                    }
                }
            }
            if vm.m13LoadCategory != .defrostHeater {
                Picker(isRU ? "Способ пуска" : "Starting Method", selection: $vm.m13StartingMethodIndex) {
                    Text("DOL").tag(0)
                    Text("PW 50/50").tag(1)
                    Text("Y-Δ").tag(2)
                    Text("VFD").tag(3)
                }
                .pickerStyle(.segmented)
            }
            Picker(isRU ? "Напряжение сети" : "Grid Voltage", selection: Binding(
                get: { vm.m13GridVoltageText },
                set: { newVal in
                    vm.m13GridVoltageText = newVal
                    if newVal == "230.0" {
                        vm.m13IsSinglePhase = true
                        vm.m13MotorNominalVoltageText = "230.0"
                    } else {
                        vm.m13IsSinglePhase = false
                        vm.m13MotorNominalVoltageText = "400.0"
                    }
                }
            )) {
                Text("230 V (1~)").tag("230.0")
                Text("380 V").tag("380.0")
                Text("400 V").tag("400.0")
                Text("420 V").tag("420.0")
            }
            .pickerStyle(.segmented)
            NumericQuantityField(
                label: isRU ? "Номинал двигателя" : "Motor Voltage",
                unit: isRU ? "В" : "V",
                text: $vm.m13MotorNominalVoltageText,
                subtitle: isRU ? "Линейное напряжение паспортной таблички" : "Nameplate line-to-line voltage",
                help: EngineeringHelpCatalog.mraLra,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Номинальный ток FLA" : "FLA",
                unit: isRU ? "А" : "A",
                text: $vm.m13MotorFLAText,
                help: EngineeringHelpCatalog.mraLra,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Макс. рабочий ток MRA" : "MRA",
                unit: isRU ? "А" : "A",
                text: $vm.m13MotorMRAText,
                subtitle: isRU ? "Задаёт сечение кабеля и уставку теплового реле" : "Drives cable sizing & overload setting",
                help: EngineeringHelpCatalog.mraLra,
                isRU: isRU
            )
            if vm.m13LoadCategory != .defrostHeater {
                NumericQuantityField(
                    label: isRU ? "Пусковой ток LRA" : "LRA",
                    unit: isRU ? "А" : "A",
                    text: $vm.m13MotorLRAText,
                    subtitle: isRU ? "Ток заторможенного ротора при пуске" : "Locked rotor current on start",
                    help: EngineeringHelpCatalog.mraLra,
                    isRU: isRU
                )
            }
            NumericQuantityField(label: isRU ? "Длина кабеля" : "Cable Length", unit: isRU ? "м" : "m", text: $vm.m13CableLengthText)
            if vm.mode == .detailed {
                if vm.m13LoadCategory != .defrostHeater {
                    NumericQuantityField(label: "cos φ", unit: "", text: $vm.m13PowerFactorText)
                }
                NumericQuantityField(label: isRU ? "Макс. падение ΔU" : "Max Voltage Drop", unit: "%", text: $vm.m13MaxVoltageDropPctText)
                NumericQuantityField(label: isRU ? "T среды для кабеля" : "Cable Ambient T", unit: "°C", text: $vm.m13CableAmbientTempText)
            }
            DisclosureGroup(
                isRU
                    ? "Фидеры щита (\(vm.m13AuxiliaryFeeders.count))"
                    : "Additional Panel Feeders (\(vm.m13AuxiliaryFeeders.count))"
            ) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button {
                            AppHaptics.selection()
                            vm.addM13AuxiliaryFeeder(category: .condenserFan, isRU: isRU)
                        } label: {
                            Label(isRU ? "Вент. конд." : "Cond Fan", systemImage: "plus.circle")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        Button {
                            AppHaptics.selection()
                            vm.addM13AuxiliaryFeeder(category: .evaporatorFan, isRU: isRU)
                        } label: {
                            Label(isRU ? "Вент. ВОП" : "Evap Fan", systemImage: "plus.circle")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        Button {
                            AppHaptics.selection()
                            vm.addM13AuxiliaryFeeder(category: .defrostHeater, isRU: isRU)
                        } label: {
                            Label(isRU ? "ТЭН оттайки" : "Defrost", systemImage: "plus.circle")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.vertical, 4)
                }
                ForEach($vm.m13AuxiliaryFeeders) { $feeder in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(feeder.label)
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Button(role: .destructive) {
                                vm.removeM13AuxiliaryFeeder(id: feeder.id)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                        }
                        NumericQuantityField(
                            label: "MRA",
                            unit: isRU ? "А" : "A",
                            text: $feeder.mraText
                        )
                        if feeder.category != .defrostHeater {
                            NumericQuantityField(
                                label: "LRA",
                                unit: isRU ? "А" : "A",
                                text: $feeder.lraText
                            )
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            HStack {
                Text(isRU ? "Сеть, двигатель, кабель ПУЭ-7 и Siemens/ABB" : "Grid, Motor, PUE-7 Cable & Siemens/ABB")
                Spacer()
                HelpInfoButton(help: EngineeringHelpCatalog.switchgearSiemensABB, isRU: isRU)
            }
        }
    }

    // MARK: - M14 Marine
    @ViewBuilder
    private func m14Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Судовые условия РМРС" : "Marine Conditions RMRS") {
            if let rmrs = env.rmrsMarineLimitsDataset {
                let lang: ReportLanguage = isRU ? .ru : .en
                let rStat = EngineeringFormatting.formatNumber(rmrs.rollStatic.value(in: .degree), decimals: 1, language: lang)
                let rDyn = EngineeringFormatting.formatNumber(rmrs.rollDynamic.value(in: .degree), decimals: 1, language: lang)
                let tStat = EngineeringFormatting.formatNumber(rmrs.trimStatic.value(in: .degree), decimals: 1, language: lang)
                let tDyn = EngineeringFormatting.formatNumber(rmrs.trimDynamic.value(in: .degree), decimals: 1, language: lang)
                let swStd = EngineeringFormatting.formatNumber(rmrs.seawaterStandardTemp.value(in: .celsius), decimals: 0, language: lang)
                let swTrop = EngineeringFormatting.formatNumber(rmrs.seawaterTropicalTemp.value(in: .celsius), decimals: 0, language: lang)
                Text(
                    isRU
                        ? "РМРС: крен \(rStat)°/\(rDyn)° | дифф. \(tStat)°/\(tDyn)° | вода \(swStd)/\(swTrop) °C"
                        : "RMRS: roll \(rStat)°/\(rDyn)° | trim \(tStat)°/\(tDyn)° | SW \(swStd)/\(swTrop) °C"
                )
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.teal)
            }
            refrigerantPicker(isRU: isRU)
            Picker(isRU ? "Материал трубок конд." : "Condenser Tube Material", selection: $vm.m14TubeMaterial) {
                Text("CuNi 90/10").tag(M14TubeMaterial.cuNi90_10)
                Text("CuNi 70/30").tag(M14TubeMaterial.cuNi70_30)
                Text("Titanium").tag(M14TubeMaterial.titanium)
                Text("Copper (blocked)").tag(M14TubeMaterial.copper)
                Text("Carbon Steel (blocked)").tag(M14TubeMaterial.carbonSteel)
            }
            NumericQuantityField(label: isRU ? "Т забортной воды" : "Seawater Temp", unit: "°C", text: $vm.m14SeawaterTempText)
            NumericQuantityField(label: isRU ? "Крен расчётный" : "Roll Angle", unit: "°", text: $vm.m14RollAngleText)
            NumericQuantityField(label: isRU ? "Дифферент расчётный" : "Pitch Angle", unit: "°", text: $vm.m14PitchAngleText)
            Stepper(
                isRU ? "Резервных компрессоров: \(vm.m14StandbyCompressors)" : "Standby Compressors: \(vm.m14StandbyCompressors)",
                value: $vm.m14StandbyCompressors,
                in: 0...3
            )
        }
    }

    // MARK: - M15 Chiller
    @ViewBuilder
    private func m15Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Чиллер и хладоноситель" : "Chiller & Secondary Fluid") {
            refrigerantPicker(isRU: isRU)
            TemperatureReferencePicker(reference: $vm.tempReference, refrigerant: vm.refrigerant, isRU: isRU)
            Picker(isRU ? "Хладоноситель" : "Secondary Fluid", selection: Binding(
                get: { vm.m15SecondaryFluidKind },
                set: { newKind in
                    vm.m15SecondaryFluidKind = newKind
                    if newKind == .water {
                        vm.m15ConcentrationPercent = 0.0
                    } else if vm.m15ConcentrationPercent < 20.0 {
                        vm.m15ConcentrationPercent = 30.0
                    }
                }
            )) {
                Text("Water (0%)").tag(SecondaryFluidCatalogKind.water)
                Text("MEG (Ethylene Glycol)").tag(SecondaryFluidCatalogKind.meg)
                Text("MPG (Propylene Glycol)").tag(SecondaryFluidCatalogKind.mpg)
            }

            if vm.m15SecondaryFluidKind != .water {
                Picker(isRU ? "Концентрация (масс. %)" : "Concentration (mass %)", selection: $vm.m15ConcentrationPercent) {
                    Text("20%").tag(20.0)
                    Text("30%").tag(30.0)
                    Text("40%").tag(40.0)
                    Text("50%").tag(50.0)
                }
                .pickerStyle(.segmented)
            }

            if let catalog = env.secondaryFluidCatalog,
               let table = catalog.tables.first(where: {
                   $0.fluidKind == vm.m15SecondaryFluidKind &&
                   abs($0.concentration.percent - (vm.m15SecondaryFluidKind == .water ? 0.0 : vm.m15ConcentrationPercent)) <= 1e-4
               }) {
                let lang: ReportLanguage = isRU ? .ru : .en
                let frzStr = EngineeringFormatting.formatNumber(table.freezeTemp.value(in: .celsius), decimals: 2, language: lang)
                let minStr = EngineeringFormatting.formatNumber(table.minValidTemp.value(in: .celsius), decimals: 1, language: lang)
                let maxStr = EngineeringFormatting.formatNumber(table.maxValidTemp.value(in: .celsius), decimals: 1, language: lang)
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        isRU
                            ? "T замерз. = \(frzStr) °C | диапазон [\(minStr)..\(maxStr)] °C"
                            : "T freeze = \(frzStr) °C | range [\(minStr)..\(maxStr)] °C"
                    )
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.teal)
                    Text("Source: coolprop-\(catalog.coolpropVersion)-incomp (\(table.coolpropFluidString))")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(
                    isRU
                        ? "Таблица secondary_fluids_coolprop_v1.json не загружена."
                        : "secondary_fluids_coolprop_v1.json is not loaded."
                )
                .font(.caption2)
                .foregroundStyle(AppTheme.statusBlocked)
            }

            NumericQuantityField(
                label: isRU ? "Темп. кипения (t₀)" : "Evaporating Temp (t₀)",
                unit: "°C",
                text: $vm.evapTempText,
                help: EngineeringHelpCatalog.evaporatingTemp,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Темп. конденсации (tc)" : "Condensing Temp (tc)",
                unit: "°C",
                text: $vm.condTempText,
                help: EngineeringHelpCatalog.condensingTemp,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Холодопроизводительность" : "Cooling Duty",
                unit: isRU ? "кВт" : "kW",
                text: $vm.m15CoolingDutyText,
                help: EngineeringHelpCatalog.coolingCapacity,
                isRU: isRU
            )
            NumericQuantityField(label: isRU ? "Т входа носителя" : "Fluid Inlet T", unit: "°C", text: $vm.m15FluidInletTempText)
            NumericQuantityField(label: isRU ? "Т выхода носителя" : "Fluid Outlet T", unit: "°C", text: $vm.m15FluidOutletTempText)
            NumericQuantityField(label: isRU ? "Потери напора контура" : "Loop ΔP", unit: isRU ? "Δбар" : "Δbar", text: $vm.m15LoopPressureDropBarText)
            if vm.mode == .detailed {
                NumericQuantityField(label: isRU ? "Потери напора испар." : "Evaporator ΔP", unit: isRU ? "Δбар" : "Δbar", text: $vm.m15EvapPressureDropBarText)
            }
        }
    }

    // MARK: - M04..M09 Interactive Inputs
    @ViewBuilder
    private func m04Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Теплообменник" : "Heat Exchanger") {
            refrigerantPicker(isRU: isRU)
            Picker(isRU ? "Назначение" : "Role", selection: $vm.m04Role) {
                Text(isRU ? "Конденсатор" : "Condenser").tag(M04ExchangerRole.condenser)
                Text(isRU ? "Испаритель" : "Evaporator").tag(M04ExchangerRole.evaporator)
            }
            .pickerStyle(.segmented)
            NumericQuantityField(
                label: isRU ? "Тепловая нагрузка Q" : "Heat Duty Q",
                unit: isRU ? "кВт" : "kW",
                text: $vm.m04HeatDutyKWText,
                help: EngineeringHelpCatalog.coolingCapacity,
                isRU: isRU
            )
            NumericQuantityField(label: isRU ? "Т насыщения" : "Saturation Temp", unit: "°C", text: $vm.m04SatTempText)
            NumericQuantityField(label: isRU ? "Т входа среды" : "Secondary Inlet T", unit: "°C", text: $vm.m04FluidInletTempText)
            NumericQuantityField(label: isRU ? "Т выхода среды" : "Secondary Outlet T", unit: "°C", text: $vm.m04FluidOutletTempText)
            NumericQuantityField(label: isRU ? "Чистый U" : "Clean U", unit: isRU ? "Вт/(м²·К)" : "W/m²·K", text: $vm.m04CleanUText)
            NavigationLink {
                PsychrometricsView()
            } label: {
                Label(
                    isRU ? "Психрометрия / иней на ВО (ASHRAE)" : "Psychrometrics / Frost Risk (ASHRAE)",
                    systemImage: "humidity.fill"
                )
            }
        }
    }

    @ViewBuilder
    private func m05Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Трубопроводы и ТРВ" : "Piping & Valve Sizing") {
            HStack {
                Text(isRU ? "Скорость и возврат масла" : "Velocity & Oil Return")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                HelpInfoButton(
                    title: isRU ? "Правила трассировки (ASHRAE / BITZER)" : "Piping Rules (ASHRAE / BITZER)",
                    summary: isRU
                        ? "На вертикальных подъёмах всасывания скорость газа должна быть не ниже 5–7.5 м/с, чтобы масло возвращалось в компрессор. Допустимые потери давления на всасывании — не более 1.0–1.7 K."
                        : "Vertical suction risers need 5–7.5 m/s minimum for oil return. Keep suction pressure drop penalty ≤ 1.0–1.7 K.",
                    typicalRange: isRU ? "Всас.: 2.5–5 м/с (гор.), 5–7.5 м/с (верт.) • Жидк.: 0.5–1.5 м/с" : "Suction: 2.5–5 m/s (horiz), 5–7.5 m/s (riser) • Liquid: 0.5–1.5 m/s"
                )
            }
            refrigerantPicker(isRU: isRU)
            NumericQuantityField(
                label: isRU ? "Массовый расход" : "Mass Flow",
                unit: isRU ? "кг/ч" : "kg/h",
                text: $vm.m05MassFlowKgHText,
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Внутр. диаметр" : "Inner Diameter",
                unit: isRU ? "мм" : "mm",
                text: $vm.m05LineInnerDiaMMText,
                subtitle: isRU ? "Внутренний проход трубы для расчёта скорости" : "Internal bore for velocity & ΔP",
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Длина линии" : "Line Length",
                unit: isRU ? "м" : "m",
                text: $vm.m05LineLengthMText,
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Подъём (стояк)" : "Vertical Lift",
                unit: isRU ? "м" : "m",
                text: $vm.m05VerticalLiftMText,
                subtitle: isRU ? "Контроль скорости возврата масла на подъёме" : "Checks oil-return velocity on riser",
                help: EngineeringHelpCatalog.pipingDeltaP,
                isRU: isRU
            )
            NumericQuantityField(label: isRU ? "Темп. кипения (t₀)" : "Evaporating Temp (t₀)", unit: "°C", text: $vm.evapTempText, help: EngineeringHelpCatalog.evaporatingTemp, isRU: isRU)
            NumericQuantityField(label: isRU ? "Темп. конденсации (tc)" : "Condensing Temp (tc)", unit: "°C", text: $vm.condTempText, help: EngineeringHelpCatalog.condensingTemp, isRU: isRU)
        }

        Section(isRU ? "Автоподбор трубы EN 12735-1" : "EN 12735-1 Copper Pipe Advisor") {
            Picker(isRU ? "Линия" : "Line Role", selection: $vm.m05PipeSizingRole) {
                Text(isRU ? "Всасывание" : "Suction").tag(M05LineRole.suction)
                Text(isRU ? "Нагнетание" : "Discharge").tag(M05LineRole.discharge)
                Text(isRU ? "Жидкостная" : "Liquid").tag(M05LineRole.liquid)
            }
            .pickerStyle(.segmented)

            Button {
                vm.runPipeSizingAdvisor(env: env)
            } label: {
                HStack {
                    if vm.isRunningPipeSizing { ProgressView().padding(.trailing, 6) }
                    Label(
                        isRU ? "Автоподбор трубы EN 12735-1" : "Auto-Size Copper Pipe (EN 12735-1)",
                        systemImage: "wand.and.stars"
                    )
                    .font(.subheadline.weight(.semibold))
                }
            }
            .disabled(vm.isRunningPipeSizing)

            if let err = vm.m05PipeSizingError {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(AppTheme.statusBlocked)
            }

            if let res = vm.m05PipeSizingResult {
                ForEach(res.blockers.indices, id: \.self) { idx in
                    Text("[\(res.blockers[idx].code)] \(res.blockers[idx].message)")
                        .font(.caption)
                        .foregroundStyle(AppTheme.statusBlocked)
                }

                // ZERO-NUMBER GUARD: show size/velocity/ΔP only when not blocked
                if res.status != .blocked, let rec = res.output {
                    let lang: ReportLanguage = isRU ? .ru : .en
                    let odStr = EngineeringFormatting.formatNumber(rec.recommendedSize.outerDiameter.value(in: .millimeter), decimals: 2, language: lang)
                    let wtStr = EngineeringFormatting.formatNumber(rec.recommendedSize.wallThickness.value(in: .millimeter), decimals: 2, language: lang)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(
                            isRU
                                ? "Рекомендуемый размер: \(rec.recommendedSize.nominalInch) (OD \(odStr) × \(wtStr) мм)"
                                : "Recommended Size: \(rec.recommendedSize.nominalInch) (OD \(odStr) × \(wtStr) mm)"
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.statusValid)

                        if let v = rec.recommendedEvaluation.velocityFullLoad {
                            let vStr = EngineeringFormatting.formatNumber(v.value(in: .metersPerSecond), decimals: 2, language: lang)
                            Text(isRU ? "Скорость: \(vStr) м/с" : "Velocity: \(vStr) m/s")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if let dp = rec.recommendedEvaluation.pressureDrop {
                            let dpStr = EngineeringFormatting.formatNumber(dp.value(in: .bar), decimals: 3, language: lang)
                            Text(isRU ? "Перепад давления ΔP: \(dpStr) Δбар" : "Pressure Drop ΔP: \(dpStr) Δbar")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    @ViewBuilder
    private func m06Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Ресивер и сосуды (ТР ТС 032)" : "Receiver & Vessels (TR TS 032)") {
            refrigerantPicker(isRU: isRU)
            NumericQuantityField(
                label: isRU ? "Заправка системы" : "System Charge",
                unit: isRU ? "кг" : "kg",
                text: $vm.m06SystemChargeKgText,
                subtitle: isRU ? "Полная масса хладагента для откачки в ресивер" : "Total charge held during pump-down",
                help: EngineeringHelpCatalog.receiverPSV,
                isRU: isRU
            )
            NumericQuantityField(
                label: isRU ? "Макс. расчётная Т" : "Max Design Temp",
                unit: "°C",
                text: $vm.m06MaxDesignTempText,
                subtitle: isRU ? "Задаёт расчётное давление PS и PS·V" : "Determines design pressure PS and PS·V",
                help: EngineeringHelpCatalog.receiverPSV,
                isRU: isRU
            )
        }
    }

    @ViewBuilder
    private func m07Inputs(isRU: Bool) -> some View {
        Section(isRU ? "2-ступенчатый цикл и ECO" : "Two-Stage & ECO Cycle") {
            refrigerantPicker(isRU: isRU)
            Picker(isRU ? "Топология" : "Topology", selection: $vm.m07Topology) {
                Text("ECO").tag(M07Topology.economizerSubcooler)
                Text("SHK 2-stage").tag(M07Topology.twoStageIntercoolerFull)
            }
            .pickerStyle(.segmented)
            NumericQuantityField(label: isRU ? "Темп. кипения (t₀)" : "Evaporating Temp (t₀)", unit: "°C", text: $vm.m07EvapTempText, help: EngineeringHelpCatalog.evaporatingTemp, isRU: isRU)
            NumericQuantityField(label: isRU ? "Темп. конденсации (tc)" : "Condensing Temp (tc)", unit: "°C", text: $vm.m07CondTempText, help: EngineeringHelpCatalog.condensingTemp, isRU: isRU)
            NumericQuantityField(label: isRU ? "Холодопроизводительность (Q₀)" : "Capacity (Q₀)", unit: isRU ? "кВт" : "kW", text: $vm.m07CoolingCapacityKWText, help: EngineeringHelpCatalog.coolingCapacity, isRU: isRU)
            NumericQuantityField(label: isRU ? "Перегрев (SH)" : "SH (dew)", unit: isRU ? "К" : "ΔK", text: $vm.superheatText, help: EngineeringHelpCatalog.superheat, isRU: isRU)
            NumericQuantityField(label: isRU ? "Переохлаждение (SC)" : "SC (bubble)", unit: isRU ? "К" : "ΔK", text: $vm.subcoolingText, help: EngineeringHelpCatalog.subcooling, isRU: isRU)
        }
    }

    @ViewBuilder
    private func m08Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Объёмы контура и заправка" : "Circuit Volumes & Charge") {
            refrigerantPicker(isRU: isRU)
            NumericQuantityField(label: isRU ? "Темп. кипения (t₀)" : "Evaporating Temp (t₀)", unit: "°C", text: $vm.evapTempText, help: EngineeringHelpCatalog.evaporatingTemp, isRU: isRU)
            NumericQuantityField(label: isRU ? "Темп. конденсации (tc)" : "Condensing Temp (tc)", unit: "°C", text: $vm.condTempText, help: EngineeringHelpCatalog.condensingTemp, isRU: isRU)
            NumericQuantityField(label: isRU ? "Испаритель" : "Evaporator", unit: isRU ? "л" : "L", text: $vm.m08EvapVolumeLText)
            NumericQuantityField(label: isRU ? "Конденсатор" : "Condenser", unit: isRU ? "л" : "L", text: $vm.m08CondVolumeLText)
            NumericQuantityField(label: isRU ? "Ресивер" : "Receiver", unit: isRU ? "л" : "L", text: $vm.m08ReceiverVolumeLText)
            NumericQuantityField(label: isRU ? "Жидкостная линия" : "Liquid Line", unit: isRU ? "л" : "L", text: $vm.m08LiquidLineVolumeLText)
            NumericQuantityField(label: isRU ? "Линия всасывания" : "Suction Line", unit: isRU ? "л" : "L", text: $vm.m08SuctionLineVolumeLText)
        }
    }

    @ViewBuilder
    private func m09Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Годовой COP и тариф" : "Annual COP & Energy Tariff") {
            if let climate = env.rfClimateDataset {
                Picker(isRU ? "Город" : "City", selection: Binding(
                    get: { vm.selectedRFCityRU },
                    set: { city in
                        vm.selectedRFCityRU = city
                        if let st = climate.stations.first(where: { $0.cityRU == city }) {
                            vm.m09SummerTempText = EngineeringFormatting.formatNumber(st.tHottestMonthMeanMax.value(in: .celsius), decimals: 1, language: .en)
                        }
                    }
                )) {
                    ForEach(climate.stations, id: \.cityRU) { st in
                        Text("\(isRU ? st.cityRU : st.cityEN)").tag(st.cityRU)
                    }
                }
            }
            HStack {
                NumericQuantityField(label: isRU ? "Зима (2200 ч)" : "Winter (2200 h)", unit: "°C", text: $vm.m09WinterTempText)
                HelpInfoButton(
                    title: isRU ? "Сезонный расчёт (бины)" : "Seasonal Bin Model",
                    summary: isRU
                        ? "Год делится на 3 температурных режима (8760 ч). При выборе города летняя температура автоматически подставляется из СП 131.13330.2020."
                        : "Splits the 8760 h year into 3 ambient bins. Picking an RF city fills summer ambient from SP 131.13330.2020.",
                    typicalRange: isRU ? "Зимний минимум tc ограничивается контролем давления (≥ 20–25 °C)" : "Head-pressure control keeps tc ≥ 20–25 °C"
                )
            }
            NumericQuantityField(label: isRU ? "Межсезонье (4360 ч)" : "Shoulder (4360 h)", unit: "°C", text: $vm.m09ShoulderTempText)
            NumericQuantityField(label: isRU ? "Лето (2200 ч)" : "Summer (2200 h)", unit: "°C", text: $vm.m09SummerTempText)
            if vm.mode == .detailed {
                NumericQuantityField(label: isRU ? "Часы: зима" : "Winter Hours", unit: isRU ? "ч" : "h", text: $vm.m09WinterHoursText)
                NumericQuantityField(label: isRU ? "Часы: межсезонье" : "Shoulder Hours", unit: isRU ? "ч" : "h", text: $vm.m09ShoulderHoursText)
                NumericQuantityField(label: isRU ? "Часы: лето" : "Summer Hours", unit: isRU ? "ч" : "h", text: $vm.m09SummerHoursText)
            }
            NumericQuantityField(label: isRU ? "Расчётная нагрузка" : "Design Load", unit: isRU ? "кВт" : "kW", text: $vm.m09DesignLoadKWText)
            NumericQuantityField(label: isRU ? "Ном. эл. мощность" : "Rated Comp. Power", unit: isRU ? "кВт (эл.)" : "kW (el)", text: $vm.m09RatedCompPowerKWText)
            NumericQuantityField(label: isRU ? "Тариф" : "Tariff", unit: isRU ? "₽/кВт·ч" : "RUB/kWh", text: $vm.m09TariffRUBPerKWhText)
        }
    }

    // MARK: - M10 Project-Linked Module
    @ViewBuilder
    private func linkedModuleCard(module: ModuleID, isRU: Bool) -> some View {
        Section(isRU ? "Связанный модуль \(module.rawValue)" : "Linked Module \(module.rawValue)") {
            VStack(alignment: .leading, spacing: 8) {
                Text(
                    isRU
                        ? "Модуль \(module.rawValue) использует результаты сопряжённых слотов (например, M01 → M04/M05/M06/M08/M09) и запускается из вкладки «Проекты»."
                        : "Module \(module.rawValue) consumes upstream slot outputs (e.g., M01 → M04/M05/M06/M08/M09) and runs within the Projects workspace."
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private func refrigerantPicker(isRU: Bool) -> some View {
        Picker(isRU ? "Хладагент" : "Refrigerant", selection: $vm.refrigerant) {
            ForEach(Refrigerant.allCases, id: \.self) { ref in
                Text("\(ref.rawValue) (\(ref.ashraeSafetyClass.rawValue))").tag(ref)
            }
        }
    }
}
