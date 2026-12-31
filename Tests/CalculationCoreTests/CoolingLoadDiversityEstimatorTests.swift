import CalculationCore
import CoreUnits
import XCTest

final class CoolingLoadDiversityEstimatorTests: XCTestCase {

    func testMultiRoomDiversityAndPeakRoomSelection() throws {
        let rooms: [RoomCoolingLoadEntry] = [
            RoomCoolingLoadEntry(roomId: "r1", roomName: "Chiller Room", peakLoad: try ThermalPower.kW(12.0)),
            RoomCoolingLoadEntry(roomId: "r2", roomName: "Freezer Room", peakLoad: try ThermalPower.kW(20.0)),
            RoomCoolingLoadEntry(roomId: "r3", roomName: "Prep Area", peakLoad: try ThermalPower.kW(8.0))
        ]

        let res = CoolingLoadDiversityEstimator().estimate(
            input: CoolingLoadDiversityInput(
                mode: .detailed,
                rooms: rooms,
                diversityFactor: try DimensionlessRatio(rawRatio: 0.85)
            )
        )
        XCTAssertTrue(res.isValid)
        let out = try XCTUnwrap(res.output)
        XCTAssertEqual(out.sumOfPeakLoads.value(in: .kilowatt), 40.0, accuracy: 1e-9)
        XCTAssertEqual(out.simultaneousDesignLoad.value(in: .kilowatt), 34.0, accuracy: 1e-9)
        XCTAssertEqual(out.peakDiversitySavings.value(in: .kilowatt), 6.0, accuracy: 1e-9)
        XCTAssertEqual(out.peakRoom.roomId, "r2")
        let shareSum = out.roomBreakdowns.reduce(0.0) { $0 + $1.shareOfSum.percent }
        XCTAssertEqual(shareSum, 100.0, accuracy: 1e-9)
        XCTAssertTrue(res.trace.sources.contains { $0.sourceId == "ashrae-diversity-simultaneous-load" })
    }

    func testBlocksEmptyRoomsInvalidDiversityAndNonPositiveLoad() throws {
        let estimator = CoolingLoadDiversityEstimator()

        let empty = estimator.estimate(
            input: CoolingLoadDiversityInput(
                rooms: [],
                diversityFactor: try DimensionlessRatio(rawRatio: 0.85)
            )
        )
        XCTAssertEqual(empty.status, .blocked)
        XCTAssertNil(empty.output)
        XCTAssertTrue(empty.blockers.contains { $0.code == "DIV_EMPTY_ROOMS" })

        let badDiv = estimator.estimate(
            input: CoolingLoadDiversityInput(
                rooms: [RoomCoolingLoadEntry(roomId: "r1", roomName: "Cold", peakLoad: try ThermalPower.kW(10.0))],
                diversityFactor: try DimensionlessRatio(rawRatio: 1.1)
            )
        )
        XCTAssertEqual(badDiv.status, .blocked)
        XCTAssertTrue(badDiv.blockers.contains { $0.code == "DIV_INVALID_FACTOR" })

        let zeroRoom = estimator.estimate(
            input: CoolingLoadDiversityInput(
                rooms: [RoomCoolingLoadEntry(roomId: "r1", roomName: "Cold", peakLoad: try ThermalPower.kW(0.0))],
                diversityFactor: try DimensionlessRatio(rawRatio: 0.85)
            )
        )
        XCTAssertEqual(zeroRoom.status, .blocked)
        XCTAssertTrue(zeroRoom.blockers.contains { $0.code == "DIV_NON_POSITIVE_ROOM_LOAD" })
    }

    func testSingleRoomUnityDiversityAndSixRoomRackBreakdown() throws {
        let estimator = CoolingLoadDiversityEstimator()

        let single = estimator.estimate(
            input: CoolingLoadDiversityInput(
                mode: .detailed,
                rooms: [RoomCoolingLoadEntry(roomId: "r1", roomName: "Dairy", peakLoad: try ThermalPower.kW(15.0))],
                diversityFactor: try DimensionlessRatio(rawRatio: 1.0)
            )
        )
        XCTAssertTrue(single.isValid)
        let singleOut = try XCTUnwrap(single.output)
        XCTAssertEqual(singleOut.simultaneousDesignLoad.value(in: .kilowatt), 15.0, accuracy: 1e-9)
        XCTAssertEqual(singleOut.peakDiversitySavings.value(in: .kilowatt), 0.0, accuracy: 1e-9)
        XCTAssertEqual(singleOut.roomBreakdowns.first?.shareOfSum.percent ?? -1.0, 100.0, accuracy: 1e-9)

        let sixRooms: [RoomCoolingLoadEntry] = [
            RoomCoolingLoadEntry(roomId: "r1", roomName: "Freezer A", peakLoad: try ThermalPower.kW(25.0)),
            RoomCoolingLoadEntry(roomId: "r2", roomName: "Freezer B", peakLoad: try ThermalPower.kW(18.0)),
            RoomCoolingLoadEntry(roomId: "r3", roomName: "Chiller 1", peakLoad: try ThermalPower.kW(12.0)),
            RoomCoolingLoadEntry(roomId: "r4", roomName: "Chiller 2", peakLoad: try ThermalPower.kW(10.0)),
            RoomCoolingLoadEntry(roomId: "r5", roomName: "Produce", peakLoad: try ThermalPower.kW(8.0)),
            RoomCoolingLoadEntry(roomId: "r6", roomName: "Vestibule", peakLoad: try ThermalPower.kW(7.0))
        ]
        let rack = estimator.estimate(
            input: CoolingLoadDiversityInput(
                mode: .detailed,
                rooms: sixRooms,
                diversityFactor: try DimensionlessRatio(rawRatio: 0.80)
            )
        )
        XCTAssertTrue(rack.isValid)
        let rackOut = try XCTUnwrap(rack.output)
        XCTAssertEqual(rackOut.sumOfPeakLoads.value(in: .kilowatt), 80.0, accuracy: 1e-9)
        XCTAssertEqual(rackOut.simultaneousDesignLoad.value(in: .kilowatt), 64.0, accuracy: 1e-9)
        XCTAssertEqual(rackOut.peakDiversitySavings.value(in: .kilowatt), 16.0, accuracy: 1e-9)
        XCTAssertEqual(rackOut.peakRoom.roomId, "r1")
        let totalShare = rackOut.roomBreakdowns.reduce(0.0) { $0 + $1.shareOfSum.percent }
        XCTAssertEqual(totalShare, 100.0, accuracy: 1e-9)
    }
}
