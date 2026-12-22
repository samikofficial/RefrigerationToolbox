import CoreUnits
import Foundation

// MARK: - Public Typed Rule & Evaluation Models (Zero Bare Double)

public struct BitzerRuleSource: Sendable, Hashable, Codable {
    public let id: String
    public let title: String
    public let version: String
    public let sha256: String
}

public struct BitzerFrequencyInverterRule: Sendable, Hashable, Codable {
    public let seriesOrModels: String
    public let minFrequency: Frequency?
    public let maxFrequency: Frequency?
    public let coreRangeNote: String?
    public let notes: String
    public let sourceId: String
    public let page: Int?
    public let table: String?
}

public struct BitzerCapacityControlRule: Sendable, Hashable, Codable {
    public let seriesOrModels: String
    public let mode: String
    public let rangePercent: String?
    public let stepsPercent: [Int]?
    public let ecoRestriction: String?
    public let notes: String
    public let sourceId: String
    public let page: Int?
    public let table: String?
}

public struct BitzerOilSelectionRule: Sendable, Hashable, Codable {
    public let seriesOrModels: String
    public let standardOil: String?
    public let alternativeOrConditionalOil: String?
    public let withR22: String?
    public let withR290: String?
    public let viscosity40c: KinematicViscosity?
    public let maxOilInjectionTemp: Temperature?
    public let condition: String?
    public let notes: String?
    public let sourceId: String
    public let page: Int?
    public let table: String?
}

public struct BitzerVFDValidationResult: Sendable, Hashable, Codable {
    public let matchedRule: BitzerFrequencyInverterRule
    public let requestedFrequency: Frequency
    public let isPermitted: Bool
    public let hasMechanicalUnloadingConflict: Bool
    public let warnings: [String]
    public let blockers: [String]
    public let sourceSha256: String?
}

public struct BitzerOilRecommendation: Sendable, Hashable, Codable {
    public let seriesOrModels: String
    public let recommendedOil: String
    public let alternativeOil: String?
    public let conditionNote: String?
    public let maxOilInjectionTemp: Temperature?
    public let sourceId: String
    public let sourceSha256: String?
    public let page: Int?
    public let table: String?
}

// MARK: - Private JSON DTOs

private struct BitzerRulesSourceDTO: Codable {
    let id: String
    let title: String
    let version: String
    let sha256: String
}

private struct BitzerFIRuleDTO: Codable {
    let seriesOrModels: String
    let minHz: Double?
    let maxHz: Double?
    let coreRangeHz: String?
    let notes: String
    let sourceId: String
    let page: Int?
    let table: String?

    private enum CodingKeys: String, CodingKey {
        case seriesOrModels = "series_or_models"
        case minHz = "min_hz"
        case maxHz = "max_hz"
        case coreRangeHz = "core_range_hz"
        case notes
        case sourceId = "source_id"
        case page
        case table
    }
}

private struct BitzerCCRuleDTO: Codable {
    let seriesOrModels: String
    let mode: String
    let rangePercent: String?
    let stepsPercent: [Int]?
    let ecoRestriction: String?
    let notes: String
    let sourceId: String
    let page: Int?
    let table: String?

    private enum CodingKeys: String, CodingKey {
        case seriesOrModels = "series_or_models"
        case mode
        case rangePercent = "range_percent"
        case stepsPercent = "steps_percent"
        case ecoRestriction = "eco_restriction"
        case notes
        case sourceId = "source_id"
        case page
        case table
    }
}

private struct BitzerOilRuleDTO: Codable {
    let seriesOrModels: String
    let standardOil: String?
    let alternativeOrConditionalOil: String?
    let withR22: String?
    let withR290: String?
    let viscosity40cCst: Double?
    let maxOilInjectionTempC: Double?
    let condition: String?
    let notes: String?
    let sourceId: String
    let page: Int?
    let table: String?

    private enum CodingKeys: String, CodingKey {
        case seriesOrModels = "series_or_models"
        case standardOil = "standard_oil"
        case alternativeOrConditionalOil = "alternative_or_conditional_oil"
        case withR22 = "with_r22"
        case withR290 = "with_r290"
        case viscosity40cCst = "viscosity_40c_cst"
        case maxOilInjectionTempC = "max_oil_injection_temp_c"
        case condition
        case notes
        case sourceId = "source_id"
        case page
        case table
    }
}

private struct BitzerOperatingRulesBundleDTO: Codable {
    let schemaVersion: String
    let status: String
    let sources: [BitzerRulesSourceDTO]
    let frequencyInverterRules: [BitzerFIRuleDTO]
    let capacityControlRules: [BitzerCCRuleDTO]
    let oilSelectionRules: [BitzerOilRuleDTO]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case status
        case sources
        case frequencyInverterRules = "frequency_inverter_rules"
        case capacityControlRules = "capacity_control_rules"
        case oilSelectionRules = "oil_selection_rules"
    }
}

// MARK: - Loader & Evaluator (Zero Invented Rules)

/// Strictly typed loader & evaluator over `data/verified/bitzer_operating_rules.json`.
/// Never fabricates missing `min_hz`/`max_hz` or unverified oil rules.
public final class BitzerOperatingRulesLoader: Sendable {
    public let schemaVersion: String
    public let status: String
    public let sourcesByID: [String: BitzerRuleSource]
    public let frequencyInverterRules: [BitzerFrequencyInverterRule]
    public let capacityControlRules: [BitzerCapacityControlRule]
    public let oilSelectionRules: [BitzerOilSelectionRule]

    public init(jsonData: Data) throws {
        let dto: BitzerOperatingRulesBundleDTO
        do {
            dto = try JSONDecoder().decode(BitzerOperatingRulesBundleDTO.self, from: jsonData)
        } catch {
            throw EquipmentDatabaseError.invalidRecord("Failed to decode bitzer_operating_rules.json: \(error.localizedDescription)")
        }

        var srcs: [String: BitzerRuleSource] = [:]
        for s in dto.sources {
            srcs[s.id] = BitzerRuleSource(id: s.id, title: s.title, version: s.version, sha256: s.sha256)
        }

        self.schemaVersion = dto.schemaVersion
        self.status = dto.status
        self.sourcesByID = srcs
        self.frequencyInverterRules = try dto.frequencyInverterRules.map { r in
            BitzerFrequencyInverterRule(
                seriesOrModels: r.seriesOrModels,
                minFrequency: try r.minHz.map { try Frequency.hz($0) },
                maxFrequency: try r.maxHz.map { try Frequency.hz($0) },
                coreRangeNote: r.coreRangeHz,
                notes: r.notes,
                sourceId: r.sourceId,
                page: r.page,
                table: r.table
            )
        }
        self.capacityControlRules = dto.capacityControlRules.map { r in
            BitzerCapacityControlRule(
                seriesOrModels: r.seriesOrModels,
                mode: r.mode,
                rangePercent: r.rangePercent,
                stepsPercent: r.stepsPercent,
                ecoRestriction: r.ecoRestriction,
                notes: r.notes,
                sourceId: r.sourceId,
                page: r.page,
                table: r.table
            )
        }
        self.oilSelectionRules = try dto.oilSelectionRules.map { r in
            BitzerOilSelectionRule(
                seriesOrModels: r.seriesOrModels,
                standardOil: r.standardOil,
                alternativeOrConditionalOil: r.alternativeOrConditionalOil,
                withR22: r.withR22,
                withR290: r.withR290,
                viscosity40c: try r.viscosity40cCst.map { try KinematicViscosity.cSt($0) },
                maxOilInjectionTemp: try r.maxOilInjectionTempC.map { try Temperature.celsius($0) },
                condition: r.condition,
                notes: r.notes,
                sourceId: r.sourceId,
                page: r.page,
                table: r.table
            )
        }
    }

    public convenience init(fileURL: URL) throws {
        let data = try Data(contentsOf: fileURL)
        try self.init(jsonData: data)
    }

    /// Validates requested external FI frequency and mechanical unloading combination strictly against `frequency_inverter_rules`.
    public func validateVFDAndCapacityControl(
        series: String,
        frequency: Frequency,
        hasMechanicalUnloading: Bool = false
    ) throws -> BitzerVFDValidationResult {
        let needle = series.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let rule = matchFIRule(needle: needle) else {
            throw EquipmentDatabaseError.envelopeMismatch(
                "No verified BITZER frequency-inverter rule found for series '\(series)' in bitzer_operating_rules.json."
            )
        }

        let hz = frequency.value(in: .hertz)
        var warnings: [String] = []
        var blockers: [String] = []

        if let minF = rule.minFrequency {
            let minHz = minF.value(in: .hertz)
            if hz < minHz - 1e-6 {
                blockers.append(
                    String(format: "Requested %.1f Hz is below verified minimum %.1f Hz for %@ (%@ p.%@).",
                           hz, minHz, rule.seriesOrModels, rule.sourceId, rule.page.map(String.init) ?? "?")
                )
            }
        } else {
            warnings.append("Minimum FI frequency is not printed in \(rule.sourceId) for \(rule.seriesOrModels); verify in BITZER SOFTWARE.")
        }

        if let maxF = rule.maxFrequency {
            let maxHz = maxF.value(in: .hertz)
            if hz > maxHz + 1e-6 {
                blockers.append(
                    String(format: "Requested %.1f Hz exceeds verified maximum %.1f Hz for %@ (%@ p.%@).",
                           hz, maxHz, rule.seriesOrModels, rule.sourceId, rule.page.map(String.init) ?? "?")
                )
            }
        } else {
            warnings.append("Maximum FI frequency is not printed in \(rule.sourceId) for \(rule.seriesOrModels); verify in BITZER SOFTWARE.")
        }

        let hasConflict: Bool
        if hasMechanicalUnloading {
            hasConflict = true
            blockers.append(
                "Simultaneous external FI + mechanical CR / CM-SW-01 unloading is blocked without explicit BITZER factory coordination (\(rule.sourceId))."
            )
        } else {
            hasConflict = false
        }

        return BitzerVFDValidationResult(
            matchedRule: rule,
            requestedFrequency: frequency,
            isPermitted: blockers.isEmpty,
            hasMechanicalUnloadingConflict: hasConflict,
            warnings: warnings,
            blockers: blockers,
            sourceSha256: sourcesByID[rule.sourceId]?.sha256
        )
    }

    /// Returns verified BITZER oil recommendation strictly from `oil_selection_rules`, or throws if uncovered.
    public func recommendOil(
        series: String,
        refrigerant: CatalogRefrigerant,
        evaporatingTemp: Temperature? = nil,
        condensingTemp: Temperature? = nil
    ) throws -> BitzerOilRecommendation {
        let needle = series.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // R717 (ammonia) is never permitted in BITZER semi-hermetic compressors (copper windings / POE oils).
        if refrigerant == .r717 {
            throw EquipmentDatabaseError.envelopeMismatch(
                "Refrigerant R717 (ammonia) is not permitted in BITZER semi-hermetic series '\(series)' (bitzer_operating_rules.json covers HFC/HFO/HC semi-hermetic oils only)."
            )
        }

        guard let rule = matchOilRule(needle: needle, refrigerant: refrigerant) else {
            throw EquipmentDatabaseError.envelopeMismatch(
                "No verified BITZER oil-selection rule covers series '\(series)' with refrigerant '\(refrigerant.rawValue)' in bitzer_operating_rules.json."
            )
        }

        let selectedOil: String?
        if refrigerant == .r290 {
            if let r290Oil = rule.withR290 {
                selectedOil = r290Oil
            } else if rule.seriesOrModels.lowercased().contains("r290") {
                selectedOil = rule.standardOil
            } else {
                throw EquipmentDatabaseError.envelopeMismatch(
                    "Verified BITZER oil rule '\(rule.seriesOrModels)' does not approve R290 (with_r290 is null); POE oil substitution is prohibited."
                )
            }
        } else if needle.contains("ecoline"), refrigerant == .r134a,
                  let tc = condensingTemp, tc.value(in: .celsius) > 70.0,
                  let alt = rule.alternativeOrConditionalOil
        {
            selectedOil = alt
        } else {
            selectedOil = rule.standardOil
        }

        guard let oil = selectedOil, !oil.isEmpty else {
            throw EquipmentDatabaseError.envelopeMismatch(
                "Matched BITZER oil rule '\(rule.seriesOrModels)' does not specify a concrete oil charge."
            )
        }

        return BitzerOilRecommendation(
            seriesOrModels: rule.seriesOrModels,
            recommendedOil: oil,
            alternativeOil: rule.alternativeOrConditionalOil,
            conditionNote: rule.condition ?? rule.notes,
            maxOilInjectionTemp: rule.maxOilInjectionTemp,
            sourceId: rule.sourceId,
            sourceSha256: sourcesByID[rule.sourceId]?.sha256,
            page: rule.page,
            table: rule.table
        )
    }

    private func matchFIRule(needle: String) -> BitzerFrequencyInverterRule? {
        if let exact = frequencyInverterRules.first(where: { $0.seriesOrModels.lowercased() == needle }) {
            return exact
        }
        if needle.contains("csvh") || needle.contains("csvw") {
            return frequencyInverterRules.first { $0.seriesOrModels.lowercased().contains("csvh") }
        }
        if needle.contains("hsnp") {
            return frequencyInverterRules.first { $0.seriesOrModels.lowercased().contains("hsnp") }
        }
        if needle.contains("hs.95") || needle.contains("hs95") {
            return frequencyInverterRules.first { $0.seriesOrModels.lowercased().contains("hs.95") }
        }
        if needle.hasPrefix("hs") || needle.contains("hsk") {
            return frequencyInverterRules.first { $0.seriesOrModels.lowercased().contains("hs.53") }
        }
        if needle.contains("csh") || needle.contains("csw") || needle.contains("cs.") {
            return frequencyInverterRules.first { $0.seriesOrModels.lowercased().contains("cs. series") }
        }
        if needle.contains("ecoline") || needle.contains("kes") || needle.contains("fes") {
            return frequencyInverterRules.first { $0.seriesOrModels.lowercased().contains("ecoline") }
        }
        return nil
    }

    private func matchOilRule(needle: String, refrigerant: CatalogRefrigerant) -> BitzerOilSelectionRule? {
        if needle.contains("csvh") {
            return oilSelectionRules.first { $0.seriesOrModels.lowercased() == "csvh" }
        }
        if needle.contains("csvw") {
            return oilSelectionRules.first { $0.seriesOrModels.lowercased() == "csvw" }
        }
        if needle.contains("csh.6") || needle.contains("csh6") {
            return oilSelectionRules.first { $0.seriesOrModels.lowercased() == "csh.6" }
        }
        if needle.contains("csh.5") || needle.contains("csh5") {
            return oilSelectionRules.first { $0.seriesOrModels.lowercased().contains("csh.5 motor 1") }
        }
        if needle.contains("csw") {
            return oilSelectionRules.first { $0.seriesOrModels.lowercased().contains("csw motor 2") }
        }
        if needle.hasPrefix("hs") || needle.contains("hsk") {
            if refrigerant == .r290 {
                return oilSelectionRules.first { $0.seriesOrModels.lowercased().contains("hs.53") && $0.seriesOrModels.lowercased().contains("r290") }
            }
            return oilSelectionRules.first { $0.seriesOrModels.lowercased().contains("hs.53") && $0.seriesOrModels.lowercased().contains("except r22") }
        }
        if needle.contains("ecoline pro") || (needle.contains("ecoline") && refrigerant == .r290) {
            return oilSelectionRules.first { $0.seriesOrModels.lowercased().contains("ecoline pro") }
        }
        if needle.contains("ecoline") && refrigerant == .r134a {
            return oilSelectionRules.first { $0.seriesOrModels.lowercased().contains("ecoline single phase") }
        }
        if needle.contains("ecoline") {
            return oilSelectionRules.first { $0.seriesOrModels.lowercased().contains("kp-101-2-rus") }
        }
        return nil
    }
}
