import XCTest
@testable import GameAI
import GameCore

final class TrumpBidEvaluatorAlignmentTests: XCTestCase {
    func testChooseTrumpUsesBidEvaluatorBestSuitWhenLegal() {
        let fives: [Domino] = [
            Domino(5, 5), Domino(5, 6), Domino(5, 4), Domino(5, 3), Domino(5, 2), Domino(5, 1), Domino(0, 5),
        ]
        let evaluator = BidEvaluator(hand: fives)
        XCTAssertEqual(evaluator.bestSuit, .five)

        var state = GameState(rules: .texas42IntersectionDefault, seed: 1, dealer: .north)
        state.phase = .selectingTrump(by: .south, contract: .points(30))
        state.hands[.south] = fives

        let trump = GameAI().chooseTrump(state: state, seat: .south, contract: .points(30), config: .init())
        XCTAssertEqual(trump, Trump.suit(.five))
    }
}
