import XCTest
@testable import GameCore

final class RulesetIntersectionPresetTests: XCTestCase {
    func testTexas42IntersectionDefault_DisablesVariants() {
        let r = Ruleset.texas42IntersectionDefault
        XCTAssertEqual(r.numericBidRange, 30...41)
        XCTAssertEqual(r.goal, .points(target: 250))

        // Variants off by default.
        XCTAssertFalse(r.allowLow)
        XCTAssertFalse(r.allowSevens)
        XCTAssertFalse(r.allowSplash)
        XCTAssertTrue(r.forceLastBidder)
    }
}

