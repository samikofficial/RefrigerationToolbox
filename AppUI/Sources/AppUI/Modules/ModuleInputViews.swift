import CalculationCore
import CoreUnits
import EquipmentDatabase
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
        case .m04, .m05, .m06, .m07, .m08, .m09, .m10:
            linkedModuleCard(module: vm.activeModule, isRU: isRU)
        }
    }

    // MARK: - M01 Cycle
    @ViewBuilder
    private func m01Inputs(isRU: Bool, isDetailed: Bool) -> some View {
        Section(isRU ? "Хладагент и насыщение (M01)" : "Refrigerant & Saturation (M01)") {
            refrigerantPicker(isRU: isRU)
            TemperatureReferencePicker(reference: $vm.tempReference, refrigerant: vm.refrigerant, isRU: isRU)

            Toggle(isRU ? "Задать кипение давлением" : "Specify Evap by Pressure", isOn: $vm.evapInputByPressure)
            if vm.evapInputByPressure {
                PressureInputField(
                    title: isRU ? "Давление кипения P₀" : "Evaporating Pressure P₀",
                    valueText: $vm.evapPressureText,
                    scale: Bindable(env).unitPreferences.pressureScale,
                    atmosphericReference: env.unitPreferences.atmosphericReference
                )
            } else {
                NumericQuantityField(
                    label: isRU ? "Темп. кипения T₀" : "Evaporating Temp T₀",
                    unit: "°C",
                    text: $vm.evapTempText
                )
            }

            Toggle(isRU ? "Задать конденсацию давлением" : "Specify Cond by Pressure", isOn: $vm.condInputByPressure)
            if vm.condInputByPressure {
                PressureInputField(
                    title: isRU ? "Давление конденсации Pc" : "Condensing Pressure Pc",
                    valueText: $vm.condPressureText,
                    scale: Bindable(env).unitPreferences.pressureScale,
                    atmosphericReference: env.unitPreferences.atmosphericReference
                )
            } else {
                NumericQuantityField(
                    label: isRU ? "Темп. конденсации Tc" : "Condensing Temp Tc",
                    unit: "°C",
                    text: $vm.condTempText
                )
            }

            NumericQuantityField(
                label: isRU ? "Перегрев SH (от dew)" : "Superheat SH (from dew)",
                unit: "ΔK",
                text: $vm.superheatText
            )
            NumericQuantityField(
                label: isRU ? "Переохлаждение SC (от bubble)" : "Subcooling SC (from bubble)",
                unit: "ΔK",
                text: $vm.subcoolingText
            )
            NumericQuantityField(
                label: isRU ? "Холодопроизводительность Q₀" : "Cooling Capacity Q₀",
                unit: "kW",
                text: $vm.coolingCapacityText
            )

            if isDetailed {
                NumericQuantityField(
                    label: isRU ? "Вредный перегрев линии" : "Suction Line Superheat",
                    unit: "ΔK",
                    text: $vm.suctionLineSuperheatText,
                    isHighlightedError: vm.suctionLineSuperheatText.isEmpty
                )
                NumericQuantityField(
                    label: isRU ? "Изоэнтропный КПД ηᵢ" : "Isentropic Efficiency ηᵢ",
                    unit: "%",
                    text: $vm.isentropicEffText,
                    isHighlightedError: vm.isentropicEffText.isEmpty
                )
                NumericQuantityField(
                    label: isRU ? "Электромеханич. КПД ηₑₘ" : "Electromechanical Eff. ηₑₘ",
                    unit: "%",
                    text: $vm.electromechanicalEffText,
                    isHighlightedError: vm.electromechanicalEffText.isEmpty
                )
            }
        }
    }

    // MARK: - M02 Cold Room
    @ViewBuilder
    private func m02Inputs(isRU: Bool, isDetailed: Bool) -> some View {
        Section(isRU ? "Геометрия и климат камеры (M02)" : "Chamber Geometry & Climate (M02)") {
            if let climate = env.rfClimateDataset {
                Picker(isRU ? "Город РФ (СП 131.13330.2020)" : "RF Station (SP 131.13330.2020)", selection: Binding(
                    get: { vm.selectedRFCityRU },
                    set: { city in
                        vm.selectedRFCityRU = city
                        if let st = climate.stations.first(where: { $0.cityRU == city }) {
                            vm.ambientTempText = String(format: "%.1f", st.tExt098.value(in: .celsius))
                        }
                    }
                )) {
                    ForEach(climate.stations, id: \.cityRU) { st in
                        Text("\(isRU ? st.cityRU : st.cityEN) (\(String(format: "%.1f", st.tExt098.value(in: .celsius))) °C)").tag(st.cityRU)
                    }
                }
                if let activeStation = climate.stations.first(where: { $0.cityRU == vm.selectedRFCityRU }) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(activeStation.sourceCitation)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Label(climate.header.verificationStatus, systemImage: "doc.badge.clock")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.orange)
                    }
                }
            }
            NumericQuantityField(label: isRU ? "Длина L" : "Length L", unit: "m", text: $vm.roomLengthText)
            NumericQuantityField(label: isRU ? "Ширина W" : "Width W", unit: "m", text: $vm.roomWidthText)
            NumericQuantityField(label: isRU ? "Высота H" : "Height H", unit: "m", text: $vm.roomHeightText)
            NumericQuantityField(label: isRU ? "Т в камере" : "Chamber Air T", unit: "°C", text: $vm.chamberAirTempText)
            NumericQuantityField(label: isRU ? "Влажность в камере" : "Chamber RH", unit: "%", text: $vm.chamberRHText)
            NumericQuantityField(label: isRU ? "Т наружная" : "Ambient Temp", unit: "°C", text: $vm.ambientTempText)
            NumericQuantityField(label: isRU ? "Толщина изоляции" : "Insulation Thickness", unit: "mm", text: $vm.insulationThicknessMMText)
            if isDetailed {
                NumericQuantityField(
                    label: isRU ? "Теплопроводность λ" : "Conductivity λ",
                    unit: "W/m·K",
                    text: $vm.insulationConductivityText,
                    isHighlightedError: vm.insulationConductivityText.isEmpty
                )
            }
        }
        Section(isRU ? "Продукт и эксплуатация" : "Product & Operations") {
            NumericQuantityField(label: isRU ? "Суточный оборот" : "Daily Turnover", unit: "kg", text: $vm.dailyTurnoverText)
            NumericQuantityField(label: isRU ? "Загрузка камеры" : "Stored Mass", unit: "kg", text: $vm.storedMassText)
            NumericQuantityField(label: isRU ? "Т поступления" : "Incoming T", unit: "°C", text: $vm.incomingTempText)
            NumericQuantityField(label: isRU ? "Т конечная" : "Target T", unit: "°C", text: $vm.targetTempText)
            NumericQuantityField(label: isRU ? "Освещение" : "Lighting Power", unit: "kW", text: $vm.lightingPowerText)
            NumericQuantityField(label: isRU ? "Вентиляторы ВО" : "Evap Fans Power", unit: "kW", text: $vm.fanPowerText)
        }
    }

    // MARK: - M03 Compressor
    @ViewBuilder
    private func m03Inputs(isRU: Bool, isDetailed: Bool) -> some View {
        Section(isRU ? "Рабочая точка и привод (M03)" : "Operating Point & Drive (M03)") {
            refrigerantPicker(isRU: isRU)
            TemperatureReferencePicker(reference: $vm.tempReference, refrigerant: vm.refrigerant, isRU: isRU)
            NumericQuantityField(label: isRU ? "Темп. кипения T₀" : "Evaporating Temp T₀", unit: "°C", text: $vm.evapTempText)
            NumericQuantityField(label: isRU ? "Темп. конденсации Tc" : "Condensing Temp Tc", unit: "°C", text: $vm.condTempText)
            NumericQuantityField(label: isRU ? "Перегрев SH (от dew)" : "Superheat SH (dew)", unit: "ΔK", text: $vm.superheatText)
            NumericQuantityField(label: isRU ? "Переохлаждение SC (от bubble)" : "Subcooling SC (bubble)", unit: "ΔK", text: $vm.subcoolingText)
            NumericQuantityField(label: isRU ? "Требуемая Q₀" : "Required Q₀", unit: "kW", text: $vm.coolingCapacityText)
            NumericQuantityField(label: isRU ? "Частота питания" : "Supply Frequency", unit: "Hz", text: $vm.frequencyHzText)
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
        Section(isRU ? "Режим диагностики (M11)" : "Diagnostic Mode (M11)") {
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
        Section(isRU ? "Охлаждение и заморозка (M12)" : "Product Cooling & Freezing (M12)") {
            if let foods = env.foodPropertiesDataset {
                Picker(isRU ? "Продукт (ASHRAE Табл. 3)" : "Product (ASHRAE Table 3)", selection: $vm.selectedFoodProductId) {
                    ForEach(foods.products, id: \.productId) { item in
                        Text(isRU ? item.nameRU : item.nameEN).tag(item.productId)
                    }
                }
                if let selected = foods.products.first(where: { $0.productId == vm.selectedFoodProductId }) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            String(
                                format: "T_cr=%.1f °C | Cp+=%.2f | Cp-=%.2f kJ/kg·K | L=%.1f kJ/kg",
                                selected.cryoscopicTemp.value(in: .celsius),
                                selected.cpAboveFreezing.value(in: .kilojoulePerKgK),
                                selected.cpBelowFreezing.value(in: .kilojoulePerKgK),
                                selected.latentHeat.value(in: .kilojoulePerKg)
                            )
                        )
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.teal)
                        Label(foods.header.verificationStatus, systemImage: "doc.badge.clock")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.orange)
                    }
                }
            }
            NumericQuantityField(label: isRU ? "Масса партии" : "Batch Mass", unit: "kg", text: $vm.m12BatchMassText)
            NumericQuantityField(label: isRU ? "Начальная Т" : "Initial Temp", unit: "°C", text: $vm.m12InitialTempText)
            NumericQuantityField(label: isRU ? "Конечная Т" : "Target Temp", unit: "°C", text: $vm.m12TargetTempText)
            NumericQuantityField(label: isRU ? "Длительность цикла" : "Process Duration", unit: "h", text: $vm.m12DurationHoursText)
            NumericQuantityField(label: isRU ? "Т воздуха в камере" : "Chamber Air T", unit: "°C", text: $vm.m12ChamberAirTempText)
        }
    }

    // MARK: - M13 Electrical
    @ViewBuilder
    private func m13Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Сеть, двигатель и кабель ПУЭ-7 (M13)" : "Grid, Motor & PUE-7 Cable (M13)") {
            if let pue7 = env.pue7CablesDataset {
                Text(
                    isRU
                        ? "Загружено \(pue7.cables.count) сечений ПУЭ-7 Табл. 1.3.6 (ρ=\(String(format: "%.6f", pue7.copperResistivity20C.value(in: .ohmSquareMillimeterPerMeter))) Ом·мм²/м)"
                        : "Loaded \(pue7.cables.count) PUE-7 Table 1.3.6 sections (ρ=\(String(format: "%.6f", pue7.copperResistivity20C.value(in: .ohmSquareMillimeterPerMeter))) Ω·mm²/m)"
                )
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.teal)
            }
            NumericQuantityField(label: isRU ? "Напряжение сети" : "Grid Voltage", unit: "V", text: $vm.m13GridVoltageText)
            NumericQuantityField(label: isRU ? "Номинал двигателя" : "Motor Voltage", unit: "V", text: $vm.m13MotorNominalVoltageText)
            NumericQuantityField(label: "FLA", unit: "A", text: $vm.m13MotorFLAText)
            NumericQuantityField(label: "MRA", unit: "A", text: $vm.m13MotorMRAText)
            NumericQuantityField(label: "LRA", unit: "A", text: $vm.m13MotorLRAText)
            NumericQuantityField(label: isRU ? "Длина кабеля" : "Cable Length", unit: "m", text: $vm.m13CableLengthText)
        }
    }

    // MARK: - M14 Marine
    @ViewBuilder
    private func m14Inputs(isRU: Bool) -> some View {
        Section(isRU ? "Судовые условия РМРС (M14)" : "Marine Conditions RMRS (M14)") {
            if let rmrs = env.rmrsMarineLimitsDataset {
                Text(
                    String(
                        format: "RMRS: roll %.1f°/%.1f° | trim %.1f°/%.1f° | SW %.0f/%.0f °C",
                        rmrs.rollStatic.value(in: .degree),
                        rmrs.rollDynamic.value(in: .degree),
                        rmrs.trimStatic.value(in: .degree),
                        rmrs.trimDynamic.value(in: .degree),
                        rmrs.seawaterStandardTemp.value(in: .celsius),
                        rmrs.seawaterTropicalTemp.value(in: .celsius)
                    )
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
        Section(isRU ? "Чиллер и хладоноситель (M15)" : "Chiller & Secondary Fluid (M15)") {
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
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        String(
                            format: isRU
                                ? "T замерз. = %.2f °C | диапазон [%.1f..%.1f] °C"
                                : "T freeze = %.2f °C | range [%.1f..%.1f] °C",
                            table.freezeTemp.value(in: .celsius),
                            table.minValidTemp.value(in: .celsius),
                            table.maxValidTemp.value(in: .celsius)
                        )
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
                .foregroundStyle(.red)
            }

            NumericQuantityField(label: isRU ? "Темп. кипения T₀" : "Evaporating Temp T₀", unit: "°C", text: $vm.evapTempText)
            NumericQuantityField(label: isRU ? "Темп. конденсации Tc" : "Condensing Temp Tc", unit: "°C", text: $vm.condTempText)
            NumericQuantityField(label: isRU ? "Холодопроизводительность" : "Cooling Duty", unit: "kW", text: $vm.m15CoolingDutyText)
            NumericQuantityField(label: isRU ? "Т входа носителя" : "Fluid Inlet T", unit: "°C", text: $vm.m15FluidInletTempText)
            NumericQuantityField(label: isRU ? "Т выхода носителя" : "Fluid Outlet T", unit: "°C", text: $vm.m15FluidOutletTempText)
            NumericQuantityField(label: isRU ? "Потери напора контура" : "Loop ΔP", unit: "Δbar", text: $vm.m15LoopPressureDropBarText)
        }
    }

    // MARK: - M04..M09 Project-Linked Modules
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
