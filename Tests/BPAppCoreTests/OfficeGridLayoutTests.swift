import XCTest
@testable import BPAppCore

final class OfficeGridLayoutTests: XCTestCase {

    func testGridDimensions() {
        XCTAssertEqual(OfficeGridLayout.rows(for: 0), 2)
        XCTAssertEqual(OfficeGridLayout.rows(for: 1), 1)
        XCTAssertEqual(OfficeGridLayout.rows(for: 3), 1)
        XCTAssertEqual(OfficeGridLayout.rows(for: 4), 2)
        XCTAssertEqual(OfficeGridLayout.rows(for: 9), 3)
    }

    func testTotalSlots() {
        XCTAssertEqual(OfficeGridLayout.totalSlots(for: 0), 6)
        XCTAssertEqual(OfficeGridLayout.totalSlots(for: 1), 1)
        XCTAssertEqual(OfficeGridLayout.totalSlots(for: 2), 3)
        XCTAssertEqual(OfficeGridLayout.totalSlots(for: 4), 6)
        XCTAssertEqual(OfficeGridLayout.totalSlots(for: 7), 9)
    }
}
