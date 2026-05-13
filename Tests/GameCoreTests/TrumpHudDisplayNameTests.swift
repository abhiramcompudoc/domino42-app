import XCTest
@testable import GameCore

final class TrumpHudDisplayNameTests: XCTestCase {
    func testHudDisplayName_doublesIncludesHandle() {
        XCTAssertEqual(Trump.doubles(.high).hudDisplayName, "Doubles (High)")
        XCTAssertEqual(Trump.doubles(.low).hudDisplayName, "Doubles (Low)")
        XCTAssertEqual(Trump.doubles(.ownSuit).hudDisplayName, "Doubles (Own Suit)")
    }

    func testHudDisplayName_suitMatchesDisplayName() {
        XCTAssertEqual(Trump.suit(.six).hudDisplayName, Trump.suit(.six).displayName)
    }
}
