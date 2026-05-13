import XCTest
@testable import GameAI
import GameCore

/// Regression: play heuristics must agree with `GameEngine` trump classification (Nel-O, doubles trump, suits).
final class AIEngineTrumpClassificationTests: XCTestCase {
    private let engine = GameEngine()

    func testIsDominoTrump_nelloTreatsNoDominoAsTrump() {
        let trump = Trump.nello(.ownSuitHigh)
        XCTAssertFalse(engine.isDominoTrump(Domino(6, 6), trump: trump))
        XCTAssertFalse(engine.isDominoTrump(Domino(3, 6), trump: trump))
    }

    func testIsDominoTrump_suitSixes() {
        let trump = Trump.suit(.six)
        XCTAssertTrue(engine.isDominoTrump(Domino(6, 6), trump: trump))
        XCTAssertTrue(engine.isDominoTrump(Domino(3, 6), trump: trump))
        XCTAssertFalse(engine.isDominoTrump(Domino(3, 2), trump: trump))
    }

    func testIsDominoTrump_doublesTrumpOwnSuit() {
        let trump = Trump.doubles(.ownSuit)
        XCTAssertTrue(engine.isDominoTrump(Domino(4, 4), trump: trump))
        XCTAssertFalse(engine.isDominoTrump(Domino(4, 3), trump: trump))
    }
}
