import CoreUnits
import Foundation

// MARK: - Multi-Room Central-Plant Cooling Load Diversity Estimator (Zero Bare Double)

public struct RoomCoolingLoadEntry: Sendable, Hashable, Codable {
    public let roomId: String
    public let roomName: String
    public let peakLoad: ThermalPower

    public init(roomId: String, roomName: String, peakLoad: ThermalPower) {
        self.roomId = roomId
        self.roomName = roomName
        self.peakLoad = peakLoad
    }
}

public struct CoolingLoadDiversityInput: Sendable, Hashable, Codable {
    public let mode: CalculationMode
    public let rooms: [RoomCoolingLoadEntry]
    /// Explicit simultaneity / diversity factor in `(0, 1]` (zero hidden defaults).
    public let diversityFactor: DimensionlessRatio

    public init(
        mode: CalculationMode = .detailed,
        rooms: [RoomCoolingLoadEntry],
        diversityFactor: DimensionlessRatio
    ) {
        self.mode = mode
        self.rooms = rooms
        self.diversityFactor = diversityFactor
    }
}

public struct RoomCoolingLoadBreakdown: Sendable, Hashable, Codable {
    public let roomId: String
    public let roomName: String
    public let peakLoad: ThermalPower
    public let shareOfSum: Percentage
}

public struct CoolingLoadDiversityOutput: Sendable, Hashable, Codable {
    public let sumOfPeakLoads: ThermalPower
    public let diversityFactor: DimensionlessRatio
    public let simultaneousDesignLoad: ThermalPower
    public let peakDiversitySavings: ThermalPower
    public let peakRoom: RoomCoolingLoadEntry
    public let roomBreakdowns: [RoomCoolingLoadBreakdown]
}

// MARK: - Estimator

/// Deterministic central-plant multi-room simultaneous load estimator:
/// - `Q_sum = sum(Q_room_i)`
/// - `Q_design = Q_sum * diversityFactor`
/// - `Q_savings = Q_sum - Q_design`
/// Requires explicit `diversityFactor` in `(0, 1]` (zero hidden defaults).
public struct CoolingLoadDiversityEstimator: Sendable {

    public static let sourceCitation = SourceCitation(
        sourceId: "ashrae-diversity-simultaneous-load",
        documentCode: "ASHRAE Handbook — Refrigeration, Ch. 16 / SP 60.13330",
        version: "Simultaneity factor",
        sectionOrPage: "Central-plant block load aggregation with explicit diversity factor"
    )

    public init() {}

    public func estimate(input: CoolingLoadDiversityInput) -> CalculationResult<CoolingLoadDiversityOutput> {
        var trace = TraceBuilder(moduleId: .m02, mode: input.mode)
        trace.addInput("roomCount", label: "Room Count", value: "\(input.rooms.count)")
        trace.addInput("diversityFactor", label: "Diversity Factor", value: String(format: "%.3f", input.diversityFactor.rawRatio))
        trace.addSource(Self.sourceCitation)

        guard !input.rooms.isEmpty else {
            trace.addBlocker(code: "DIV_EMPTY_ROOMS", message: "At least one room entry is required.")
            return trace.build(output: nil)
        }

        let df = input.diversityFactor.rawRatio
        guard df.isFinite, df > 0.0, df <= 1.0 else {
            trace.addBlocker(
                code: "DIV_INVALID_FACTOR",
                message: String(format: "diversityFactor %.4f must be in (0, 1].", df)
            )
            return trace.build(output: nil)
        }

        var sumKW = 0.0
        var peakRoom = input.rooms[0]
        var peakKW = peakRoom.peakLoad.value(in: .kilowatt)

        for room in input.rooms {
            let kw = room.peakLoad.value(in: .kilowatt)
            guard kw.isFinite, kw > 0.0 else {
                trace.addBlocker(
                    code: "DIV_NON_POSITIVE_ROOM_LOAD",
                    message: "Room '\(room.roomName)' (\(room.roomId)) peakLoad must be finite and > 0 kW."
                )
                return trace.build(output: nil)
            }
            sumKW += kw
            if kw > peakKW {
                peakKW = kw
                peakRoom = room
            }
        }

        let designKW = sumKW * df
        let savingsKW = sumKW - designKW

        do {
            let breakdowns = try input.rooms.map { room in
                let share = (room.peakLoad.value(in: .kilowatt) / sumKW) * 100.0
                return RoomCoolingLoadBreakdown(
                    roomId: room.roomId,
                    roomName: room.roomName,
                    peakLoad: room.peakLoad,
                    shareOfSum: try Percentage(percent: share)
                )
            }

            let output = CoolingLoadDiversityOutput(
                sumOfPeakLoads: try ThermalPower.kW(sumKW),
                diversityFactor: input.diversityFactor,
                simultaneousDesignLoad: try ThermalPower.kW(designKW),
                peakDiversitySavings: try ThermalPower.kW(savingsKW),
                peakRoom: peakRoom,
                roomBreakdowns: breakdowns
            )

            trace.addStep(
                id: "diversity-load-sum",
                description: "Aggregate multi-room peak loads with explicit simultaneity/diversity factor",
                equation: "Q_design = sum(Q_i) * f_div; Q_savings = Q_sum - Q_design",
                result: String(format: "Q_sum=%.2f kW, Q_design=%.2f kW, peakRoom=%@", sumKW, designKW, peakRoom.roomId),
                sourceRef: Self.sourceCitation.sourceId
            )

            return trace.build(output: output)
        } catch {
            trace.addBlocker(code: "DIV_UNIT_ERROR", message: error.localizedDescription)
            return trace.build(output: nil)
        }
    }
}
