import CoreUnits
import Foundation

// MARK: - Result & Citation Types

public enum BitzerGridInterpolationKind: String, Sendable, Hashable, Codable {
    case exactPoint = "exact_point"
    case linearOnEvapEdge = "linear_on_evap_edge"
    case linearOnCondEdge = "linear_on_cond_edge"
    case bilinear
}

public struct BitzerGridCornerCitation: Sendable, Hashable, Codable {
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let page: Int?
    public let table: String?

    public init(
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        page: Int?,
        table: String?
    ) {
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.page = page
        self.table = table
    }
}

public struct BitzerRatingGridEvaluationResult: Sendable, Hashable, Codable {
    public let model: String
    public let refrigerant: CatalogRefrigerant
    public let frequency: Frequency
    public let evaporatingTemp: Temperature
    public let condensingTemp: Temperature
    public let suctionGasTemp: Temperature
    public let subcooling: TemperatureDelta
    public let coolingCapacity: ThermalPower
    public let powerInput: ElectricalPower
    public let cop: COP
    public let interpolationKind: BitzerGridInterpolationKind
    public let sourceId: String
    public let sourceSha256: String
    public let cornerCitations: [BitzerGridCornerCitation]

    public init(
        model: String,
        refrigerant: CatalogRefrigerant,
        frequency: Frequency,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature,
        suctionGasTemp: Temperature,
        subcooling: TemperatureDelta,
        coolingCapacity: ThermalPower,
        powerInput: ElectricalPower,
        cop: COP,
        interpolationKind: BitzerGridInterpolationKind,
        sourceId: String,
        sourceSha256: String,
        cornerCitations: [BitzerGridCornerCitation]
    ) {
        self.model = model
        self.refrigerant = refrigerant
        self.frequency = frequency
        self.evaporatingTemp = evaporatingTemp
        self.condensingTemp = condensingTemp
        self.suctionGasTemp = suctionGasTemp
        self.subcooling = subcooling
        self.coolingCapacity = coolingCapacity
        self.powerInput = powerInput
        self.cop = cop
        self.interpolationKind = interpolationKind
        self.sourceId = sourceId
        self.sourceSha256 = sourceSha256
        self.cornerCitations = cornerCitations
    }
}

// MARK: - Evaluator

/// Strictly typed bilinear evaluator for verified BITZER `KP-101-2-RUS` `R410A` `(To, Tc)` rating grids.
/// Zero extrapolation: throws if `(To, Tc)` is outside the printed grid or any corner of its enclosing cell is missing.
public struct BitzerRatingGridEvaluator: Sendable {
    public let availableModels: [String]
    private let pointsByModel: [String: [VerifiedRatingGridPoint]]

    private static let tempMatchToleranceK: Double = 1e-6

    public init(points: [VerifiedRatingGridPoint]) throws {
        guard !points.isEmpty else {
            throw EquipmentDatabaseError.invalidRecord("BitzerRatingGridEvaluator requires at least one verified grid point.")
        }
        var grouped: [String: [VerifiedRatingGridPoint]] = [:]
        for pt in points {
            grouped[pt.model, default: []].append(pt)
        }
        self.pointsByModel = grouped
        self.availableModels = grouped.keys.sorted()
    }

    public func evaluate(
        model: String,
        refrigerant: CatalogRefrigerant,
        frequency: Frequency,
        evaporatingTemp: Temperature,
        condensingTemp: Temperature
    ) throws -> BitzerRatingGridEvaluationResult {
        guard let modelPoints = pointsByModel[model], !modelPoints.isEmpty else {
            throw EquipmentDatabaseError.envelopeMismatch("Model '\(model)' is not present in the verified BITZER rating grid.")
        }

        // Strict refrigerant check: never silently substitute another refrigerant.
        let matchingRef = modelPoints.filter { $0.refrigerant == refrigerant }
        guard !matchingRef.isEmpty else {
            let available = Set(modelPoints.map(\.refrigerant.rawValue)).sorted().joined(separator: ", ")
            throw EquipmentDatabaseError.envelopeMismatch(
                "Refrigerant '\(refrigerant.rawValue)' is not available for model '\(model)' (verified grid contains: \(available))."
            )
        }

        // Strict frequency check
        let reqHz = frequency.value(in: .hertz)
        let matchingFreq = matchingRef.filter { abs($0.frequency.value(in: .hertz) - reqHz) < 1e-6 }
        guard !matchingFreq.isEmpty else {
            throw EquipmentDatabaseError.unsupportedFrequency(requested: frequency, nominal: matchingRef[0].frequency)
        }

        let sortedTo = uniqueSorted(matchingFreq.map { $0.evaporatingTemp.value(in: .celsius) })
        let sortedTc = uniqueSorted(matchingFreq.map { $0.condensingTemp.value(in: .celsius) })

        guard let minToC = sortedTo.first, let maxToC = sortedTo.last,
              let minTcC = sortedTc.first, let maxTcC = sortedTc.last else {
            throw EquipmentDatabaseError.invalidRecord("Rating grid for model '\(model)' has empty temperature axes.")
        }

        let toC = evaporatingTemp.value(in: .celsius)
        let tcC = condensingTemp.value(in: .celsius)

        // Overall axis bounds check (zero extrapolation)
        guard toC >= minToC - Self.tempMatchToleranceK,
              toC <= maxToC + Self.tempMatchToleranceK,
              tcC >= minTcC - Self.tempMatchToleranceK,
              tcC <= maxTcC + Self.tempMatchToleranceK else {
            throw EquipmentDatabaseError.outOfPolynomialBounds(
                tEvap: evaporatingTemp,
                tCond: condensingTemp,
                minEvap: try Temperature.celsius(minToC),
                maxEvap: try Temperature.celsius(maxToC),
                minCond: try Temperature.celsius(minTcC),
                maxCond: try Temperature.celsius(maxTcC)
            )
        }

        let (toLow, toHigh) = enclosingBracket(value: toC, sortedAxis: sortedTo)
        let (tcLow, tcHigh) = enclosingBracket(value: tcC, sortedAxis: sortedTc)

        let onToNode = abs(toHigh - toLow) <= Self.tempMatchToleranceK
        let onTcNode = abs(tcHigh - tcLow) <= Self.tempMatchToleranceK

        func findCorner(to: Double, tc: Double) throws -> VerifiedRatingGridPoint {
            guard let found = matchingFreq.first(where: {
                abs($0.evaporatingTemp.value(in: .celsius) - to) <= Self.tempMatchToleranceK
                    && abs($0.condensingTemp.value(in: .celsius) - tc) <= Self.tempMatchToleranceK
            }) else {
                throw EquipmentDatabaseError.envelopeMismatch(
                    "Missing verified corner (To=\(to) °C, Tc=\(tc) °C) in enclosing grid cell for model '\(model)' (\(refrigerant.rawValue)); interpolation into missing envelope notch is prohibited."
                )
            }
            return found
        }

        let qosW: Double
        let peW: Double
        let kind: BitzerGridInterpolationKind
        let corners: [VerifiedRatingGridPoint]

        if onToNode && onTcNode {
            let p = try findCorner(to: toLow, tc: tcLow)
            qosW = p.coolingCapacity.value(in: .watt)
            peW = p.powerInput.value(in: .watt)
            kind = .exactPoint
            corners = [p]
        } else if onToNode {
            let pLow = try findCorner(to: toLow, tc: tcLow)
            let pHigh = try findCorner(to: toLow, tc: tcHigh)
            let v = (tcC - tcLow) / (tcHigh - tcLow)
            qosW = lerp(pLow.coolingCapacity.value(in: .watt), pHigh.coolingCapacity.value(in: .watt), t: v)
            peW = lerp(pLow.powerInput.value(in: .watt), pHigh.powerInput.value(in: .watt), t: v)
            kind = .linearOnCondEdge
            corners = [pLow, pHigh]
        } else if onTcNode {
            let pLow = try findCorner(to: toLow, tc: tcLow)
            let pHigh = try findCorner(to: toHigh, tc: tcLow)
            let u = (toC - toLow) / (toHigh - toLow)
            qosW = lerp(pLow.coolingCapacity.value(in: .watt), pHigh.coolingCapacity.value(in: .watt), t: u)
            peW = lerp(pLow.powerInput.value(in: .watt), pHigh.powerInput.value(in: .watt), t: u)
            kind = .linearOnEvapEdge
            corners = [pLow, pHigh]
        } else {
            let p00 = try findCorner(to: toLow, tc: tcLow)
            let p10 = try findCorner(to: toHigh, tc: tcLow)
            let p01 = try findCorner(to: toLow, tc: tcHigh)
            let p11 = try findCorner(to: toHigh, tc: tcHigh)
            let u = (toC - toLow) / (toHigh - toLow)
            let v = (tcC - tcLow) / (tcHigh - tcLow)
            let qoBottom = lerp(p00.coolingCapacity.value(in: .watt), p10.coolingCapacity.value(in: .watt), t: u)
            let qoTop = lerp(p01.coolingCapacity.value(in: .watt), p11.coolingCapacity.value(in: .watt), t: u)
            qosW = lerp(qoBottom, qoTop, t: v)

            let peBottom = lerp(p00.powerInput.value(in: .watt), p10.powerInput.value(in: .watt), t: u)
            let peTop = lerp(p01.powerInput.value(in: .watt), p11.powerInput.value(in: .watt), t: u)
            peW = lerp(peBottom, peTop, t: v)

            kind = .bilinear
            corners = [p00, p10, p01, p11]
        }

        guard qosW.isFinite, peW.isFinite, qosW > 0.0, peW > 0.0 else {
            throw EquipmentDatabaseError.nonFinitePolynomialResult
        }

        let referencePoint = corners[0]
        let citations = corners.map {
            BitzerGridCornerCitation(
                evaporatingTemp: $0.evaporatingTemp,
                condensingTemp: $0.condensingTemp,
                page: $0.page,
                table: $0.table
            )
        }

        return BitzerRatingGridEvaluationResult(
            model: model,
            refrigerant: refrigerant,
            frequency: referencePoint.frequency,
            evaporatingTemp: evaporatingTemp,
            condensingTemp: condensingTemp,
            suctionGasTemp: referencePoint.suctionGasTemp,
            subcooling: referencePoint.subcooling,
            coolingCapacity: try ThermalPower(value: qosW, unit: .watt),
            powerInput: try ElectricalPower(value: peW, unit: .watt),
            cop: try COP(rawValue: qosW / peW),
            interpolationKind: kind,
            sourceId: referencePoint.sourceId,
            sourceSha256: referencePoint.sourceSha256,
            cornerCitations: citations
        )
    }

    // MARK: - Helpers

    private func uniqueSorted(_ values: [Double]) -> [Double] {
        let sorted = values.sorted()
        var unique: [Double] = []
        for v in sorted {
            if let last = unique.last, abs(v - last) <= Self.tempMatchToleranceK {
                continue
            }
            unique.append(v)
        }
        return unique
    }

    private func enclosingBracket(value: Double, sortedAxis: [Double]) -> (Double, Double) {
        for v in sortedAxis where abs(value - v) <= Self.tempMatchToleranceK {
            return (v, v)
        }
        for i in 0..<(sortedAxis.count - 1) {
            let low = sortedAxis[i]
            let high = sortedAxis[i + 1]
            if value >= low && value <= high {
                return (low, high)
            }
        }
        return (sortedAxis[0], sortedAxis[sortedAxis.count - 1])
    }

    private func lerp(_ a: Double, _ b: Double, t: Double) -> Double {
        a + (b - a) * t
    }
}
