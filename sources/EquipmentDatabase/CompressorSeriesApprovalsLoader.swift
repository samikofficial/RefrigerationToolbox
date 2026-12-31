import CoreUnits
import Foundation
import ThermoEngine

/// Strictly typed approval check result for `(manufacturer, series, refrigerant, tEvap, tCond)`.
public enum SeriesApprovalCheck: Sendable, Hashable {
    case approvedVerifiedBounds(sourceId: String, page: Int)
    case approvedEnvelopeUnverified(sourceId: String, page: Int)
    case outOfEnvelope(tEvapRange: ClosedRange<Temperature>?, tCondRange: ClosedRange<Temperature>?, sourceId: String)
    case unsupportedRefrigerant
}

public struct SeriesApprovalEntry: Sendable, Hashable {
    public let manufacturer: Manufacturer
    public let series: String
    public let approvedRefrigerants: Set<Refrigerant>
    public let tEvapRange: ClosedRange<Temperature>?
    public let tCondRange: ClosedRange<Temperature>?
    public let sourceId: String
    public let page: Int
    public let envelopeBasis: String
    public let note: String?
}

/// Loads `data/verified/compressor_series_approvals_v1.json` — single source of truth
/// for which compressor series are approved for which refrigerants and verified operating bounds.
public struct CompressorSeriesApprovalsLoader: Sendable {
    public let entries: [SeriesApprovalEntry]
    private let byKey: [String: SeriesApprovalEntry]

    private struct FileDTO: Decodable {
        let series_approvals: [EntryDTO]
    }

    private struct EntryDTO: Decodable {
        let manufacturer: String
        let series: String
        let approved_refrigerants: [String]
        let t_evap_min_c: Double?
        let t_evap_max_c: Double?
        let t_cond_min_c: Double?
        let t_cond_max_c: Double?
        let source_id: String
        let page: Int
        let envelope_basis: String
        let note: String?
    }

    public init(data: Data) throws {
        let dto = try JSONDecoder().decode(FileDTO.self, from: data)
        var parsed: [SeriesApprovalEntry] = []
        var map: [String: SeriesApprovalEntry] = [:]

        for item in dto.series_approvals {
            guard let mfr = Manufacturer(rawValue: item.manufacturer) else {
                throw EquipmentDatabaseError.invalidRecord("Unknown manufacturer '\(item.manufacturer)' in compressor_series_approvals_v1.json")
            }
            var refs: Set<Refrigerant> = []
            for code in item.approved_refrigerants {
                if let r = Refrigerant(rawValue: code) {
                    refs.insert(r)
                }
            }
            let evapRange: ClosedRange<Temperature>?
            if let lo = item.t_evap_min_c, let hi = item.t_evap_max_c, lo < hi {
                evapRange = try Temperature.celsius(lo)...Temperature.celsius(hi)
            } else {
                evapRange = nil
            }
            let condRange: ClosedRange<Temperature>?
            if let lo = item.t_cond_min_c, let hi = item.t_cond_max_c, lo < hi {
                condRange = try Temperature.celsius(lo)...Temperature.celsius(hi)
            } else {
                condRange = nil
            }

            let entry = SeriesApprovalEntry(
                manufacturer: mfr,
                series: item.series,
                approvedRefrigerants: refs,
                tEvapRange: evapRange,
                tCondRange: condRange,
                sourceId: item.source_id,
                page: item.page,
                envelopeBasis: item.envelope_basis,
                note: item.note
            )
            parsed.append(entry)
            map[Self.key(mfr, item.series)] = entry
        }
        self.entries = parsed
        self.byKey = map
    }

    public init(fileURL: URL) throws {
        try self.init(data: Data(contentsOf: fileURL))
    }

    public func check(
        manufacturer: Manufacturer,
        series: String,
        refrigerant: Refrigerant,
        tEvap: Temperature,
        tCond: Temperature
    ) -> SeriesApprovalCheck {
        guard let entry = byKey[Self.key(manufacturer, series)],
              entry.approvedRefrigerants.contains(refrigerant) else {
            return .unsupportedRefrigerant
        }

        if let eRange = entry.tEvapRange, let cRange = entry.tCondRange {
            if eRange.contains(tEvap) && cRange.contains(tCond) {
                return .approvedVerifiedBounds(sourceId: entry.sourceId, page: entry.page)
            }
            return .outOfEnvelope(tEvapRange: eRange, tCondRange: cRange, sourceId: entry.sourceId)
        }
        return .approvedEnvelopeUnverified(sourceId: entry.sourceId, page: entry.page)
    }

    public func hasAnyApprovedSeries(for refrigerant: Refrigerant) -> Bool {
        entries.contains { $0.approvedRefrigerants.contains(refrigerant) }
    }

    private static func key(_ mfr: Manufacturer, _ series: String) -> String {
        "\(mfr.rawValue)::\(series)"
    }
}
