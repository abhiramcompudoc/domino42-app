import XCTest
@testable import GameCore
@testable import GameAI

final class AIIndicatorsWalkerTests: XCTestCase {
    func testChooseBid_HelpingHandOpensThirtyWhenNoThreeSuitAndHasCount() throws {
        let ai = GameAI()
        let engine = GameEngine()
        var state = GameState(rules: Ruleset(), seed: 123, dealer: .north)
        try engine.reduce(state: &state, action: .newHand)

        // Force it to be East's turn (dealer north => east starts already).
        // Give East a “helping hand”: count + a double, but no 3+ suit.
        state.hands[.east] = [
            Domino(5, 5), // 10
            Domino(6, 4), // 10
            Domino(3, 3), // double
            Domino(0, 1),
            Domino(0, 2),
            Domino(1, 2),
            Domino(2, 4),
        ]

        let bid = ai.chooseBid(state: state, seat: .east, config: AIConfig(difficulty: .normal))
        XCTAssertEqual(bid, .points(30))
    }
}

