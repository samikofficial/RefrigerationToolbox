import CoreUnits
import Foundation

public enum EnvelopeEvaluationStatus: String, Sendable, Hashable, Codable {
    case withinEnvelope = "within_envelope"
    case withinEnvelopeWithRequirements = "within_envelope_with_requirements"
    case blockedByRequirements = "blocked_by_requirements"
    case outOfEnvelope = "out_of_envelope"
}

public struct EnvelopeEvaluationInput: Sendable, Hashable {
    public let tEvap: Temperature
    public let tCond: Temperature
    public let pEvap: AbsolutePressure?
    public let pCond: AbsolutePressure?
    public let suctionSuperheat: TemperatureDelta
    public let suctionGasTemp: Temperature?
    public let dischargeTemp: Temperature?
    public let frequency: Frequency?
    public let isVfdOperation: Bool
    public let providedCoolingMethods: Set<String>
    public let atmosphericReference: AtmosphericReference

    public init(
        tEvap: Temperature,
        tCond: Temperature,
        pEvap: AbsolutePressure? = nil,
        pCond: AbsolutePressure? = nil,
        suctionSuperheat: TemperatureDelta,
        suctionGasTemp: Temperature? = nil,
        dischargeTemp: Temperature? = nil,
        frequency: Frequency? = nil,
        isVfdOperation: Bool = false,
        providedCoolingMethods: Set<String> = [],
        atmosphericReference: AtmosphericReference = .standardSeaLevel
    ) {
        self.tEvap = tEvap
        self.tCond = tCond
        self.pEvap = pEvap
        self.pCond = pCond
        self.suctionSuperheat = suctionSuperheat
        self.suctionGasTemp = suctionGasTemp
        self.dischargeTemp = dischargeTemp
        self.frequency = frequency
        self.isVfdOperation = isVfdOperation
        self.providedCoolingMethods = providedCoolingMethods
        self.atmosphericReference = atmosphericReference
    }
}

public struct EnvelopeEvaluationResult: Sendable, Hashable, Codable {
    public let status: EnvelopeEvaluationStatus
    public let matchedZoneIds: [String]
    public let requiredCoolingMethods: [String]
    public let effectiveMinSuperheat: TemperatureDelta
    public let effectiveMinSuperheatStrictGt: Bool
    public let violations: [String]
    public let warnings: [String]

    public var isAllowed: Bool {
        status == .withinEnvelope || status == .withinEnvelopeWithRequirements
    }
}

/// Evaluates compressor operating envelope membership and restriction zones without extrapolation.
/// Follows `architecture/00-system-architecture.md` §5.3 and `AGENTS.md` §2.5.
public enum OperatingEnvelopeEvaluator {
    /// Boundary tolerance per architecture §5.3 (1e-4 ΔK).
    public static let boundaryTolerance: TemperatureDelta = {
        do {
            return try TemperatureDelta.kelvinDelta(1e-4)
        } catch {
            preconditionFailure("Constant 1e-4 ΔK cannot fail: \(error)")
        }
    }()

    public static func evaluate(
        envelope: OperatingEnvelopeRecord,
        compressor: CompressorRecord? = nil,
        input: EnvelopeEvaluationInput
    ) throws -> EnvelopeEvaluationResult {
        if let comp = compressor, comp.compressorId != envelope.compressorId {
            throw EquipmentDatabaseError.envelopeMismatch(
                "Compressor '\(comp.compressorId)' does not match envelope compressorId '\(envelope.compressorId)'."
            )
        }

        var violations: [String] = []
        var warnings: [String] = []

        // 1. Frequency / VFD check
        if let freq = input.frequency {
            if input.isVfdOperation {
                if let cap = compressor?.capacityControl,
                   let fMin = cap.fiMinFrequency,
                   let fMax = cap.fiMaxFrequency {
                    if freq < fMin || freq > fMax {
                        violations.append(
                            "VFD frequency \(freq.value(in: .hertz)) Hz is outside permitted range [\(fMin.value(in: .hertz))..\(fMax.value(in: .hertz))] Hz."
                        )
                    }
                } else if freq != envelope.nominalFrequency {
                    violations.append(
                        "VFD frequency \(freq.value(in: .hertz)) Hz has no verified FI range on compressor and does not match envelope nominal \(envelope.nominalFrequency.value(in: .hertz)) Hz."
                    )
                }
            } else if freq != envelope.nominalFrequency {
                violations.append(
                    "Operating frequency \(freq.value(in: .hertz)) Hz does not match envelope nominal frequency \(envelope.nominalFrequency.value(in: .hertz)) Hz."
                )
            }
        }

        // 2. Geometric point-in-polygon check across envelope zones
        let toC = input.tEvap.value(in: .celsius)
        let tcC = input.tCond.value(in: .celsius)
        let matchedZones = envelope.zones.filter { zone in
            isPointInPolygon(tEvap: input.tEvap, tCond: input.tCond, vertices: zone.vertices, tolerance: boundaryTolerance)
        }

        if matchedZones.isEmpty {
            violations.append(
                "Operating point (To=\(toC) °C, Tc=\(tcC) °C) is outside all operating envelope polygons."
            )
        }

        // 3. Pressure differential, pressure ratio, and gauge pressure limits
        if let pEvap = input.pEvap, let pCond = input.pCond {
            if pCond < pEvap {
                violations.append("Condensing pressure is lower than evaporating pressure.")
            } else {
                let dp = pCond - pEvap
                if let dpMin = envelope.minPressureDiff, dp < dpMin {
                    violations.append(
                        "Pressure differential \(dp.value(in: .bar)) bar is below minimum \(dpMin.value(in: .bar)) bar."
                    )
                }
                if let dpMax = envelope.maxPressureDiff, dp > dpMax {
                    violations.append(
                        "Pressure differential \(dp.value(in: .bar)) bar exceeds maximum \(dpMax.value(in: .bar)) bar."
                    )
                }
                let ratioVal = pCond.value(in: .pascal) / pEvap.value(in: .pascal)
                if let prMin = envelope.minPressureRatio, ratioVal < prMin.rawRatio {
                    violations.append(
                        "Pressure ratio \(ratioVal) is below minimum \(prMin.rawRatio)."
                    )
                }
                if let prMax = envelope.maxPressureRatio, ratioVal > prMax.rawRatio {
                    violations.append(
                        "Pressure ratio \(ratioVal) exceeds maximum \(prMax.rawRatio)."
                    )
                }
            }
        }

        if let maxLP = compressor?.maxLP, let pEvap = input.pEvap {
            let lpGauge = pEvap.gauge(relativeTo: input.atmosphericReference)
            if lpGauge.value(in: .bar) > maxLP.value(in: .bar) {
                violations.append(
                    "Evaporating pressure \(lpGauge.value(in: .bar)) bar(g) exceeds max_lp \(maxLP.value(in: .bar)) bar(g)."
                )
            }
        }
        if let maxHP = compressor?.maxHP, let pCond = input.pCond {
            let hpGauge = pCond.gauge(relativeTo: input.atmosphericReference)
            if hpGauge.value(in: .bar) > maxHP.value(in: .bar) {
                violations.append(
                    "Condensing pressure \(hpGauge.value(in: .bar)) bar(g) exceeds max_hp \(maxHP.value(in: .bar)) bar(g)."
                )
            }
        }

        // 4. Suction gas and discharge gas temperature caps
        if let maxSGT = envelope.maxSuctionGasTemp, let sgt = input.suctionGasTemp, sgt > maxSGT {
            violations.append(
                "Suction gas temperature \(sgt.value(in: .celsius)) °C exceeds limit \(maxSGT.value(in: .celsius)) °C."
            )
        }
        if let maxDT = envelope.maxDischargeTemp, let dt = input.dischargeTemp, dt > maxDT {
            violations.append(
                "Discharge temperature \(dt.value(in: .celsius)) °C exceeds limit \(maxDT.value(in: .celsius)) °C."
            )
        }

        // 5. Superheat and additional cooling requirements across matched zones
        var effectiveMinSH = envelope.minSuctionSuperheat
        var strictGt = false
        var requiredCooling: [String] = []

        for zone in matchedZones {
            if let zoneMinSH = zone.minRequiredSuperheat {
                if zoneMinSH > effectiveMinSH {
                    effectiveMinSH = zoneMinSH
                    strictGt = zone.minSuperheatStrictGt
                } else if zoneMinSH == effectiveMinSH && zone.minSuperheatStrictGt {
                    strictGt = true
                }
            }
            if let cooling = zone.requiredCoolingMethod, !cooling.isEmpty {
                if !requiredCooling.contains(cooling) {
                    requiredCooling.append(cooling)
                }
            }
            if zone.zoneKind == .dischargeTempProtection {
                warnings.append("Zone '\(zone.zoneId)' requires discharge temperature protection.")
            }
            if zone.zoneKind == .limitedCapacityControl {
                warnings.append("Zone '\(zone.zoneId)' has limited capacity control (\(zone.note ?? "see catalog")).")
            }
        }

        var requirementBlockers: [String] = []
        let superheatOk = strictGt
            ? (input.suctionSuperheat > effectiveMinSH)
            : (input.suctionSuperheat >= effectiveMinSH)
        if !superheatOk {
            let op = strictGt ? ">" : ">="
            requirementBlockers.append(
                "Suction superheat \(input.suctionSuperheat.value(in: .kelvinDelta)) K does not satisfy \(op) \(effectiveMinSH.value(in: .kelvinDelta)) K."
            )
        }

        for method in requiredCooling where !input.providedCoolingMethods.contains(method) {
            requirementBlockers.append("Required additional cooling method '\(method)' is not provided.")
        }

        if !requiredCooling.isEmpty && requirementBlockers.isEmpty {
            warnings.append("Additional cooling active: \(requiredCooling.joined(separator: ", ")).")
        }

        // Determine final status
        let status: EnvelopeEvaluationStatus
        if !violations.isEmpty {
            status = .outOfEnvelope
            violations.append(contentsOf: requirementBlockers)
        } else if !requirementBlockers.isEmpty {
            status = .blockedByRequirements
            violations.append(contentsOf: requirementBlockers)
        } else if !warnings.isEmpty || !requiredCooling.isEmpty {
            status = .withinEnvelopeWithRequirements
        } else {
            status = .withinEnvelope
        }

        return EnvelopeEvaluationResult(
            status: status,
            matchedZoneIds: matchedZones.map(\.zoneId),
            requiredCoolingMethods: requiredCooling,
            effectiveMinSuperheat: effectiveMinSH,
            effectiveMinSuperheatStrictGt: strictGt,
            violations: violations,
            warnings: warnings
        )
    }

    /// Ray-casting point-in-polygon with explicit typed boundary-segment distance tolerance.
    public static func isPointInPolygon(
        tEvap: Temperature,
        tCond: Temperature,
        vertices: [EnvelopeVertex],
        tolerance: TemperatureDelta = boundaryTolerance
    ) -> Bool {
        isPointInPolygonRaw(
            x: tEvap.value(in: .celsius),
            y: tCond.value(in: .celsius),
            vertices: vertices,
            toleranceK: Swift.abs(tolerance.value(in: .kelvinDelta))
        )
    }

    private static func isPointInPolygonRaw(
        x: Double,
        y: Double,
        vertices: [EnvelopeVertex],
        toleranceK: Double
    ) -> Bool {
        guard vertices.count >= 3 else { return false }
        let pts = vertices.map { ($0.tEvap.value(in: .celsius), $0.tCond.value(in: .celsius)) }

        for i in 0..<pts.count {
            let j = (i + 1) % pts.count
            if distancePointToSegment(px: x, py: y, ax: pts[i].0, ay: pts[i].1, bx: pts[j].0, by: pts[j].1) <= toleranceK {
                return true
            }
        }

        var inside = false
        var j = pts.count - 1
        for i in 0..<pts.count {
            let xi = pts[i].0, yi = pts[i].1
            let xj = pts[j].0, yj = pts[j].1
            let intersects = ((yi > y) != (yj > y)) &&
                (x < (xj - xi) * (y - yi) / (yj - yi) + xi)
            if intersects {
                inside.toggle()
            }
            j = i
        }
        return inside
    }

    private static func distancePointToSegment(
        px: Double, py: Double,
        ax: Double, ay: Double,
        bx: Double, by: Double
    ) -> Double {
        let dx = bx - ax
        let dy = by - ay
        let lenSq = dx * dx + dy * dy
        if lenSq == 0.0 {
            return hypot(px - ax, py - ay)
        }
        let t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / lenSq))
        return hypot(px - (ax + t * dx), py - (ay + t * dy))
    }
}
