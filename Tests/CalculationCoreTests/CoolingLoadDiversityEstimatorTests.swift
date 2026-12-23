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
}
