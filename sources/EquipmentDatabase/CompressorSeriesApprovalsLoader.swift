import CoreUnits
import Foundation

/// Strictly typed approval check result for `(manufacturer, series, refrigerantCode, tEvap, tCond)`.
public enum SeriesApprovalCheck: Sendable, Hashable {
    case approvedVerifiedBounds(sourceId: String, page: Int)
    case approvedEnvelopeUnverified(sourceId: String, page: Int)
    case outOfEnvelope(tEvapRange: ClosedRange<Temperature>?, tCondRange: ClosedRange<Temperature>?, sourceId: String)
    case unsupportedRefrigerant
}

public struct EvaporatingCondensingBand: Sendable, Hashable {
    public let tEvap: Temperature
    public let tCondMin: Temperature
    public let tCondMax: Temperature
}

public struct SeriesApprovalEntry: Sendable, Hashable {
    public let manufacturer: Manufacturer
    public let series: String
    public let approvedRefrigerantCodes: Set<String>
    public let tCondBands: [EvaporatingCondensingBand]
    public let sourceId: String
    public let page: Int
    public let envelopeBasis: String
    public let note: String?
}

/// Loads `data/verified/compressor_series_approvals_v1.json` — single source of truth
/// for which compressor series are approved for which refrigerants and exact per-`t_evap` operating bands.
/// Intentionally depends ONLY on `CoreUnits` (keeps `EquipmentDatabase` independent of `ThermoEngine`).
public struct CompressorSeriesApprovalsLoader: Sendable {
    public static let v1RefrigerantCodes: Set<String> = [
        "R404A", "R134a", "R507", "R448A", "R449A", "R32", "R410A", "R290", "R717"
    ]

    public let entries: [SeriesApprovalEntry]
    private let byKey: [String: SeriesApprovalEntry]

    private struct FileDTO: Decodable {
        let series_approvals: [EntryDTO]
    }

    private struct BandDTO: Decodable {
        let t_evap_c: Double
        let t_cond_min_c: Double
        let t_cond_max_c: Double
    }

    private struct EntryDTO: Decodable {
        let manufacturer: String
        let series: String
        let approved_refrigerants: [String]
        let t_cond_bands: [BandDTO]?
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
            var refs: Set<String> = []
            for code in item.approved_refrigerants {
                guard Self.v1RefrigerantCodes.contains(code) else {
                    throw EquipmentDatabaseError.invalidRecord("Unknown refrigerant code '\(code)' in compressor_series_approvals_v1.json")
                }
                refs.insert(code)
            }
            var bands: [EvaporatingCondensingBand] = []
            if let rawBands = item.t_cond_bands {
                for b in rawBands {
                    guard b.t_cond_min_c <= b.t_cond_max_c else {
                        throw EquipmentDatabaseError.invalidRecord("Invalid t_cond band for \(item.series) at t_evap=\(b.t_evap_c)")
                    }
                    bands.append(
                        EvaporatingCondensingBand(
                            tEvap: try Temperature.celsius(b.t_evap_c),
                            tCondMin: try Temperature.celsius(b.t_cond_min_c),
                            tCondMax: try Temperature.celsius(b.t_cond_max_c)
                        )
                    )
                }
                bands.sort { $0.tEvap < $1.tEvap }
            }

            let entry = SeriesApprovalEntry(
                manufacturer: mfr,
                series: item.series,
                approvedRefrigerantCodes: refs,
                tCondBands: bands,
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

    /// Piecewise-linear band check against per-`t_evap` `(t_cond_min, t_cond_max)` bands
    /// so non-rectangular corners like `(-20, 80)` or `(-30, 50)` are strictly rejected.
    public func check(
        manufacturer: Manufacturer,
        series: String,
        refrigerantCode: String,
        tEvap: Temperature,
        tCond: Temperature
    ) -> SeriesApprovalCheck {
        guard let entry = byKey[Self.key(manufacturer, series)],
              entry.approvedRefrigerantCodes.contains(refrigerantCode) else {
            return .unsupportedRefrigerant
        }

        guard let first = entry.tCondBands.first, let last = entry.tCondBands.last else {
            return .approvedEnvelopeUnverified(sourceId: entry.sourceId, page: entry.page)
        }

        let evapC = tEvap.value(in: .celsius)
        let condC = tCond.value(in: .celsius)
        let evapMinC = first.tEvap.value(in: .celsius)
        let evapMaxC = last.tEvap.value(in: .celsius)
        let evapRange = first.tEvap...last.tEvap

        guard evapC >= evapMinC && evapC <= evapMaxC else {
            return .outOfEnvelope(tEvapRange: evapRange, tCondRange: nil, sourceId: entry.sourceId)
        }

        // Find bracketing bands for piecewise-linear interpolation
        var lower = first
        var upper = last
        for idx in 0..<(entry.tCondBands.count - 1) {
            let a = entry.tCondBands[idx]
            let b = entry.tCondBands[idx + 1]
            let aC = a.tEvap.value(in: .celsius)
            let bC = b.tEvap.value(in: .celsius)
            if evapC >= aC && evapC <= bC {
                lower = a
                upper = b
                break
            }
        }
        let span = upper.tEvap.value(in: .celsius) - lower.tEvap.value(in: .celsius)
        let frac = span > 0 ? (evapC - lower.tEvap.value(in: .celsius)) / span : 0.0
        let allowedMinC = lower.tCondMin.value(in: .celsius) + frac * (upper.tCondMin.value(in: .celsius) - lower.tCondMin.value(in: .celsius))
        let allowedMaxC = lower.tCondMax.value(in: .celsius) + frac * (upper.tCondMax.value(in: .celsius) - lower.tCondMax.value(in: .celsius))

        if condC >= allowedMinC && condC <= allowedMaxC {
            return .approvedVerifiedBounds(sourceId: entry.sourceId, page: entry.page)
        }
        let cRange = try? Temperature.celsius(allowedMinC)...Temperature.celsius(allowedMaxC)
        return .outOfEnvelope(tEvapRange: evapRange, tCondRange: cRange, sourceId: entry.sourceId)
    }

    public func hasAnyApprovedSeries(for refrigerantCode: String) -> Bool {
        entries.contains { $0.approvedRefrigerantCodes.contains(refrigerantCode) }
    }

    private static func key(_ mfr: Manufacturer, _ series: String) -> String {
        "\(mfr.rawValue)::\(series)"
    }
}
