import CoreUnits
import Foundation

// MARK: - Filter & Sort Types (Zero Bare Double)

public enum CompressorSortOrder: String, Sendable, Hashable, Codable, CaseIterable {
    case modelAscending = "model_asc"
    case displacementAscending = "displacement_asc"
    case displacementDescending = "displacement_desc"
    case currentAscending = "current_asc"
}

public struct CompressorCatalogFilter: Sendable, Hashable {
    public let series: Set<String>?
    public let compressorTypes: Set<CompressorType>?
    public let manufacturers: Set<Manufacturer>?
    public let searchText: String?
    public let minDisplacement50Hz: VolumeFlow?
    public let maxDisplacement50Hz: VolumeFlow?
    public let maxOperatingCurrent: ElectricCurrent?
    public let requireNonNilCurrent: Bool
    public let sortBy: CompressorSortOrder

    public init(
        series: Set<String>? = nil,
        compressorTypes: Set<CompressorType>? = nil,
        manufacturers: Set<Manufacturer>? = nil,
        searchText: String? = nil,
        minDisplacement50Hz: VolumeFlow? = nil,
        maxDisplacement50Hz: VolumeFlow? = nil,
        maxOperatingCurrent: ElectricCurrent? = nil,
        requireNonNilCurrent: Bool = false,
        sortBy: CompressorSortOrder = .modelAscending
    ) {
        self.series = series
        self.compressorTypes = compressorTypes
        self.manufacturers = manufacturers
        self.searchText = searchText
        self.minDisplacement50Hz = minDisplacement50Hz
        self.maxDisplacement50Hz = maxDisplacement50Hz
        self.maxOperatingCurrent = maxOperatingCurrent
        self.requireNonNilCurrent = requireNonNilCurrent
        self.sortBy = sortBy
    }
}

// MARK: - Query Service

/// Deterministic, strictly typed query/filter service over verified `CompressorRecord` catalogs.
public struct CompressorCatalogQueryService: Sendable {
    public let records: [CompressorRecord]
    public let availableSeries: [String]
    public let excludedOutOfScopeCount: Int

    public init(records: [CompressorRecord], excludedOutOfScopeCount: Int = 0) {
        self.records = records.sorted {
            if $0.manufacturer.rawValue != $1.manufacturer.rawValue {
                return $0.manufacturer.rawValue < $1.manufacturer.rawValue
            }
            if $0.model != $1.model {
                return $0.model < $1.model
            }
            return $0.compressorId < $1.compressorId
        }
        self.availableSeries = Array(Set(records.map(\.series))).sorted()
        self.excludedOutOfScopeCount = excludedOutOfScopeCount
    }

    public init(bundle: VerifiedBitzerCatalogBundle) {
        self.init(
            records: bundle.ecolineV1Compressors + bundle.screwV1Compressors,
            excludedOutOfScopeCount: bundle.ecolineOutOfScopeExcluded + bundle.screwOutOfScopeExcluded
        )
    }

    public func query(_ filter: CompressorCatalogFilter = .init()) -> [CompressorRecord] {
        let trimmedQuery = filter.searchText?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let filtered = records.filter { rec in
            if let series = filter.series, !series.contains(rec.series) {
                return false
            }
            if let types = filter.compressorTypes, !types.contains(rec.compressorType) {
                return false
            }
            if let manufacturers = filter.manufacturers, !manufacturers.contains(rec.manufacturer) {
                return false
            }
            if let q = trimmedQuery, !q.isEmpty {
                let haystack = "\(rec.manufacturer.rawValue) \(rec.series) \(rec.model) \(rec.compressorId)".lowercased()
                if !haystack.contains(q) {
                    return false
                }
            }
            if let minDisp = filter.minDisplacement50Hz {
                guard let disp = rec.displacement50Hz, disp >= minDisp else {
                    return false
                }
            }
            if let maxDisp = filter.maxDisplacement50Hz {
                guard let disp = rec.displacement50Hz, disp <= maxDisp else {
                    return false
                }
            }
            if filter.requireNonNilCurrent && rec.maxOperatingCurrent == nil {
                return false
            }
            if let maxCurrent = filter.maxOperatingCurrent {
                guard let mra = rec.maxOperatingCurrent, mra <= maxCurrent else {
                    return false
                }
            }
            return true
        }

        return filtered.sorted { lhs, rhs in
            switch filter.sortBy {
            case .modelAscending:
                return tieBreak(lhs, rhs)
            case .displacementAscending:
                let l = lhs.displacement50Hz?.value(in: .cubicMetersPerHour) ?? .infinity
                let r = rhs.displacement50Hz?.value(in: .cubicMetersPerHour) ?? .infinity
                return l != r ? l < r : tieBreak(lhs, rhs)
            case .displacementDescending:
                let l = lhs.displacement50Hz?.value(in: .cubicMetersPerHour) ?? -.infinity
                let r = rhs.displacement50Hz?.value(in: .cubicMetersPerHour) ?? -.infinity
                return l != r ? l > r : tieBreak(lhs, rhs)
            case .currentAscending:
                let l = lhs.maxOperatingCurrent?.value(in: .ampere) ?? .infinity
                let r = rhs.maxOperatingCurrent?.value(in: .ampere) ?? .infinity
                return l != r ? l < r : tieBreak(lhs, rhs)
            }
        }
    }

    public func find(model: String, motorVersion: MotorVersion? = nil) -> [CompressorRecord] {
        records.filter { rec in
            rec.model == model && (motorVersion == nil || rec.motorVersion == motorVersion)
        }
    }

    private func tieBreak(_ lhs: CompressorRecord, _ rhs: CompressorRecord) -> Bool {
        if lhs.model != rhs.model { return lhs.model < rhs.model }
        if lhs.series != rhs.series { return lhs.series < rhs.series }
        return lhs.compressorId < rhs.compressorId
    }
}
