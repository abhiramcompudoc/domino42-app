import XCTest
@testable import GameAI
@testable import GameCore

final class TableInferenceTests: XCTestCase {
    func testVoidMarksFromPriorTricks_detectsOffSuitSluff() {
        var state = GameState(rules: Ruleset(), seed: 1, dealer: .north)
        state.phase = .playing(
            bidder: .south,
            current: .east,
            contract: .points(30),
            trump: .suit(.six),
            trick: Trick(leader: .east, plays: [])
        )
        // One completed trick: East led 6-0, others follow sixes except West sluffs 2-3.
        state.playHistory = [
            .init(seat: .east, domino: Domino(6, 0)),
            .init(seat: .south, domino: Domino(6, 1)),
            .init(seat: .west, domino: Domino(2, 3)),
            .init(seat: .north, domino: Domino(6, 2)),
        ]
        state.trickWinners = [.east]
        let engine = GameEngine()
        let marks = TableInference.voidMarksFromPriorTricks(state: state, trump: .suit(.six), engine: engine)
        XCTAssertTrue(marks[.west]?.contains(.six) == true, "West played off sixes lead; should mark void suspicion for sixes.")
    }
}
