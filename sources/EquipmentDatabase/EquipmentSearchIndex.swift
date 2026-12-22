import CoreUnits
import Foundation

// MARK: - Search Types (Zero Bare Double)

public enum EquipmentSearchCategory: String, Sendable, Hashable, Codable, CaseIterable {
    case compressor
    case secondaryFluid = "secondary_fluid"
    case climateStation = "climate_station"
    case foodProduct = "food_product"
    case copperCable = "copper_cable"
}

public struct SearchHit: Sendable, Hashable, Codable {
    public let category: EquipmentSearchCategory
    public let id: String
    public let title: String
    public let subtitle: String
    public let sourceId: String
    public let verificationStatus: String

    public init(
        category: EquipmentSearchCategory,
        id: String,
        title: String,
        subtitle: String,
        sourceId: String,
        verificationStatus: String
    ) {
        self.category = category
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.sourceId = sourceId
        self.verificationStatus = verificationStatus
    }
}

// MARK: - Unified Offline Search Index

/// Fast, deterministic, `Sendable` offline search index across verified local datasets:
/// compressors, CoolProp secondary fluids, RF climate stations, ASHRAE food products, and PUE-7 copper cables.
public struct EquipmentSearchIndex: Sendable {
    private struct IndexedEntry: Sendable {
        let hit: SearchHit
        let normalizedHaystack: String
    }

    private let entries: [IndexedEntry]

    public var totalCount: Int { entries.count }

    public func count(in category: EquipmentSearchCategory) -> Int {
        entries.reduce(0) { $0 + ($1.hit.category == category ? 1 : 0) }
    }

    public init(
        compressors: [CompressorRecord] = [],
        secondaryFluids: [SecondaryFluidTable] = [],
        secondaryFluidSourceId: String = "coolprop-8.1.0-incomp",
        climateStations: RFClimateStationsDataset? = nil,
        foodProducts: FoodThermalPropertiesDataset? = nil,
        pue7Cables: PUE7CopperCableDataset? = nil
    ) {
        var built: [IndexedEntry] = []

        for c in compressors {
            let dispText = c.displacement50Hz.map { String(format: "%.2f m³/h", $0.value(in: .cubicMetersPerHour)) } ?? "—"
            let mraText = c.maxOperatingCurrent.map { String(format: "%.1f A", $0.value(in: .ampere)) } ?? "—"
            let hit = SearchHit(
                category: .compressor,
                id: c.compressorId,
                title: "\(c.manufacturer.rawValue) \(c.model)",
                subtitle: "\(c.series) • V=\(dispText) • MRA=\(mraText)",
                sourceId: c.sourceId,
                verificationStatus: "verified"
            )
            let haystack = "\(c.manufacturer.rawValue) \(c.model) \(c.series) \(c.compressorId) \(c.motorVersion.rawValue)".lowercased()
            built.append(IndexedEntry(hit: hit, normalizedHaystack: haystack))
        }

        for f in secondaryFluids {
            let concText = String(format: "%.0f%%", f.concentration.percent)
            let freezeText = String(format: "%.2f °C", f.freezeTemp.value(in: .celsius))
            let hit = SearchHit(
                category: .secondaryFluid,
                id: f.coolpropFluidString,
                title: "\(f.fluidKind.rawValue.uppercased()) \(concText)",
                subtitle: "\(f.coolpropFluidString) • T_freeze=\(freezeText)",
                sourceId: secondaryFluidSourceId,
                verificationStatus: "verified"
            )
            let haystack = "\(f.fluidKind.rawValue) \(concText) \(f.coolpropFluidString)".lowercased()
            built.append(IndexedEntry(hit: hit, normalizedHaystack: haystack))
        }

        if let climate = climateStations {
            for s in climate.stations {
                let tExt = String(format: "%.1f °C", s.tExt098.value(in: .celsius))
                let hit = SearchHit(
                    category: .climateStation,
                    id: s.cityEN.lowercased().replacingOccurrences(of: " ", with: "_"),
                    title: "\(s.cityRU) / \(s.cityEN)",
                    subtitle: "t_ext(0.98)=\(tExt) • \(s.sourceCitation)",
                    sourceId: climate.header.sourceId,
                    verificationStatus: climate.header.verificationStatus
                )
                let haystack = "\(s.cityRU) \(s.cityEN) \(s.sourceCitation)".lowercased()
                built.append(IndexedEntry(hit: hit, normalizedHaystack: haystack))
            }
        }

        if let foods = foodProducts {
            for p in foods.products {
                let tCr = String(format: "%.1f °C", p.cryoscopicTemp.value(in: .celsius))
                let hit = SearchHit(
                    category: .foodProduct,
                    id: p.productId,
                    title: "\(p.nameRU) / \(p.nameEN)",
                    subtitle: "T_cr=\(tCr) • \(p.sourceCitation)",
                    sourceId: foods.header.sourceId,
                    verificationStatus: foods.header.verificationStatus
                )
                let haystack = "\(p.productId) \(p.nameRU) \(p.nameEN) \(p.sourceCitation)".lowercased()
                built.append(IndexedEntry(hit: hit, normalizedHaystack: haystack))
            }
        }

        if let cables = pue7Cables {
            for row in cables.cables {
                let areaText = String(format: "%g mm²", row.crossSection.value(in: .squareMillimeter))
                let iText = String(format: "%.0f A", row.maxContinuousCurrent.value(in: .ampere))
                let hit = SearchHit(
                    category: .copperCable,
                    id: "pue7_cu_\(row.cores)x\(areaText)",
                    title: "Cu \(row.cores)×\(areaText) (\(row.insulation))",
                    subtitle: "I_доп=\(iText) • \(row.installation)",
                    sourceId: cables.header.sourceId,
                    verificationStatus: cables.header.verificationStatus
                )
                let haystack = "cu copper медь \(row.cores)x\(areaText) \(areaText) \(row.insulation) \(row.installation) \(row.sourceCitation)".lowercased()
                built.append(IndexedEntry(hit: hit, normalizedHaystack: haystack))
            }
        }

        // Deterministic sort by (category, title, id)
        self.entries = built.sorted { lhs, rhs in
            if lhs.hit.category.rawValue != rhs.hit.category.rawValue {
                return lhs.hit.category.rawValue < rhs.hit.category.rawValue
            }
            if lhs.hit.title != rhs.hit.title {
                return lhs.hit.title < rhs.hit.title
            }
            return lhs.hit.id < rhs.hit.id
        }
    }

    public func search(
        query: String,
        categories: Set<EquipmentSearchCategory>? = nil,
        limit: Int? = nil
    ) -> [SearchHit] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var results: [SearchHit] = []
        results.reserveCapacity(min(entries.count, limit ?? entries.count))

        for entry in entries {
            if let cats = categories, !cats.contains(entry.hit.category) {
                continue
            }
            if !q.isEmpty && !entry.normalizedHaystack.contains(q) {
                continue
            }
            results.append(entry.hit)
            if let lim = limit, results.count >= lim {
                break
            }
        }
        return results
    }
}
