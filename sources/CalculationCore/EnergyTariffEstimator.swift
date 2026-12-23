import CoreUnits
import Foundation

// MARK: - RF Multi-Zone Electricity Tariff Models (Zero Bare Double)

public enum RFTariffZoneKind: String, Sendable, Hashable, Codable {
    case single
    case day
    case night
    case peak
    case halfPeak
}

public enum RFTariffScheme: String, Sendable, Hashable, Codable {
    case singleZone
    case twoZoneDayNight
    case threeZonePeakHalfPeakNight
}

public struct TariffZoneSpec: Sendable, Hashable, Codable {
    public let kind: RFTariffZoneKind
    public let label: String
    public let hoursPerDay: TimeDuration
    public let rate: EnergyCostRate

    public init(
        kind: RFTariffZoneKind,
        label: String,
        hoursPerDay: TimeDuration,
        rate: EnergyCostRate
    ) {
        self.kind = kind
        self.label = label
        self.hoursPerDay = hoursPerDay
        self.rate = rate
    }
}

public struct EnergyTariffInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let scheme: RFTariffScheme
    public let averageElectricalPower: ElectricalPower
    public let dutyCycle: Percentage
    public let zones: [TariffZoneSpec]
    public let daysPerYear: Int

    public init(
        mode: CalculationMode = .detailed,
        scheme: RFTariffScheme,
        averageElectricalPower: ElectricalPower,
        dutyCycle: Percentage = (try? Percentage(percent: 100.0))!,
        zones: [TariffZoneSpec],
        daysPerYear: Int = 365
    ) {
        self.mode = mode
        self.scheme = scheme
        self.averageElectricalPower = averageElectricalPower
        self.dutyCycle = dutyCycle
        self.zones = zones
        self.daysPerYear = daysPerYear
    }
}

public struct TariffZoneBreakdown: Sendable, Hashable, Codable {
    public let kind: RFTariffZoneKind
    public let label: String
    public let hoursPerDay: TimeDuration
    public let dailyEnergy: ElectricalEnergy
    public let annualEnergy: ElectricalEnergy
    public let dailyCost: CurrencyAmount
    public let annualCost: CurrencyAmount
}

public struct EnergyTariffOutput: Sendable, Hashable, Codable {
    public let scheme: RFTariffScheme
    public let currency: CurrencyCode
    public let totalDailyEnergy: ElectricalEnergy
    public let totalAnnualEnergy: ElectricalEnergy
    public let totalDailyCost: CurrencyAmount
    public let totalAnnualCost: CurrencyAmount
    public let effectiveBlendedRate: EnergyCostRate
    public let zoneBreakdowns: [TariffZoneBreakdown]
}

// MARK: - Estimator

public struct EnergyTariffEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "rf-multi-zone-tariff-method",
        documentCode: "RF Retail Electricity Market Rules (PP RF No. 442)",
        version: "Multi-zone (1/2/3)",
        sectionOrPage: "Single, day-night, and peak/half-peak/night tariff zones"
    )

    public init() {}

    public func estimate(input: EnergyTariffInput) -> CalculationResult<EnergyTariffOutput> {
        var trace = TraceBuilder(moduleId: .m09, mode: input.mode)
        trace.addInput("scheme", label: "Tariff Scheme", value: input.scheme.rawValue)
        trace.addInput("avgPower", label: "Average Electrical Power", value: String(format: "%.3f kW", input.averageElectricalPower.value(in: .kilowatt)))
        trace.addInput("dutyCycle", label: "Duty Cycle", value: String(format: "%.1f %%", input.dutyCycle.percent))
        trace.addInput("daysPerYear", label: "Days Per Year", value: "\(input.daysPerYear)")
        trace.addSource(Self.sourceCitation)

        if input.mode == .fast {
            trace.addAssumption(
                parameter: "daysPerYear",
                value: "\(input.daysPerYear)",
                justification: "Standard annual operating calendar.",
                normativeBasis: Self.sourceCitation.documentCode
            )
        }

        let powerKW = input.averageElectricalPower.value(in: .kilowatt)
        guard powerKW.isFinite, powerKW >= 0.0 else {
            trace.addBlocker(code: "TARIFF_NEGATIVE_POWER", message: "Average electrical power must be finite and non-negative.")
            return trace.build(output: nil)
        }

        guard input.daysPerYear > 0, input.daysPerYear <= 366 else {
            trace.addBlocker(code: "TARIFF_INVALID_DAYS", message: "daysPerYear must be in 1...366.")
            return trace.build(output: nil)
        }

        let dutyRatio = input.dutyCycle.percent / 100.0
        guard dutyRatio.isFinite, dutyRatio >= 0.0, dutyRatio <= 1.0 else {
            trace.addBlocker(code: "TARIFF_INVALID_DUTY", message: "Duty cycle must be in 0...100%.")
            return trace.build(output: nil)
        }

        guard !input.zones.isEmpty else {
            trace.addBlocker(code: "TARIFF_EMPTY_ZONES", message: "At least one tariff zone is required.")
            return trace.build(output: nil)
        }

        let currency = input.zones[0].rate.currency
        var totalHours = 0.0

        for zone in input.zones {
            let h = zone.hoursPerDay.value(in: .hour)
            if !h.isFinite || h < 0.0 {
                trace.addBlocker(code: "TARIFF_INVALID_ZONE_HOURS", message: "Zone '\(zone.label)' hours must be finite and non-negative.")
                return trace.build(output: nil)
            }
            if zone.rate.currency != currency {
                trace.addBlocker(
                    code: "TARIFF_CURRENCY_MISMATCH",
                    message: "Currency mismatch: zone '\(zone.label)' uses \(zone.rate.currency.rawValue), expected \(currency.rawValue)."
                )
                return trace.build(output: nil)
            }
            if !zone.rate.perKWh.isFinite || zone.rate.perKWh < 0.0 {
                trace.addBlocker(code: "TARIFF_NEGATIVE_RATE", message: "Zone '\(zone.label)' rate must be finite and non-negative.")
                return trace.build(output: nil)
            }
            totalHours += h
        }

        guard abs(totalHours - 24.0) <= 1e-6 else {
            trace.addBlocker(
                code: "TARIFF_HOURS_SUM_NOT_24",
                message: String(format: "Tariff zone hours sum to %.4f h; must equal 24.0 h.", totalHours)
            )
            return trace.build(output: nil)
        }

        let days = Double(input.daysPerYear)
        var breakdowns: [TariffZoneBreakdown] = []
        var totalDailyKWh = 0.0
        var totalDailyCost = 0.0

        do {
            for zone in input.zones {
                let h = zone.hoursPerDay.value(in: .hour)
                let dailyKWh = powerKW * dutyRatio * h
                let annualKWh = dailyKWh * days
                let dailyCostVal = dailyKWh * zone.rate.perKWh
                let annualCostVal = dailyCostVal * days

                totalDailyKWh += dailyKWh
                totalDailyCost += dailyCostVal

                breakdowns.append(
                    TariffZoneBreakdown(
                        kind: zone.kind,
                        label: zone.label,
                        hoursPerDay: zone.hoursPerDay,
                        dailyEnergy: try ElectricalEnergy(value: dailyKWh, unit: .kilowattHour),
                        annualEnergy: try ElectricalEnergy(value: annualKWh, unit: .kilowattHour),
                        dailyCost: try CurrencyAmount(amount: dailyCostVal, currency: currency),
                        annualCost: try CurrencyAmount(amount: annualCostVal, currency: currency)
                    )
                )
            }

            let totalAnnualKWh = totalDailyKWh * days
            let totalAnnualCost = totalDailyCost * days
            let blendedRateVal = totalDailyKWh > 0.0 ? (totalDailyCost / totalDailyKWh) : input.zones[0].rate.perKWh

            let output = EnergyTariffOutput(
                scheme: input.scheme,
                currency: currency,
                totalDailyEnergy: try ElectricalEnergy(value: totalDailyKWh, unit: .kilowattHour),
                totalAnnualEnergy: try ElectricalEnergy(value: totalAnnualKWh, unit: .kilowattHour),
                totalDailyCost: try CurrencyAmount(amount: totalDailyCost, currency: currency),
                totalAnnualCost: try CurrencyAmount(amount: totalAnnualCost, currency: currency),
                effectiveBlendedRate: try EnergyCostRate(perKWh: blendedRateVal, currency: currency),
                zoneBreakdowns: breakdowns
            )

            trace.addStep(
                id: "tariff-sum",
                description: "Sum multi-zone daily and annual electricity energy & cost",
                equation: "E_zone = P_el * d * h_zone; Cost_zone = E_zone * rate_zone",
                result: String(format: "E_annual=%.1f kWh, Cost_annual=%.2f %@", totalAnnualKWh, totalAnnualCost, currency.rawValue),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "TARIFF_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
