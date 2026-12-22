import XCTest
@testable import QuokaCore

final class VersionTests: XCTestCase {
    func testVersionIsSemantic() {
        XCTAssertEqual(QuokaVersion.current.split(separator: ".").count, 3)
    }
}
