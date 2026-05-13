import XCTest
@testable import GameAI
@testable import GameCore

final class FourthChairPlayTests: XCTestCase {
    /// Defender in fourth chair should bank count on the trick when taking it from the bidder.
    func testChoosePlay_fourthChairDefenderPrefersHigherCountWhenWinningTrick() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 7, dealer: .north)
        state.phase = .playing(
            bidder: .north,
            current: .west,
            contract: .points(30),
            trump: .suit(.six),
            trick: Trick(leader: .north, plays: [
                .init(seat: .north, domino: Domino(6, 0)),
                .init(seat: .east, domino: Domino(6, 1)),
                .init(seat: .south, domino: Domino(6, 2)),
            ])
        )
        state.hands[.west] = [Domino(6, 3), Domino(6, 4)].map(\.normalized)
        let legal = GameEngine().legalPlays(state: state, seat: .west)
        XCTAssertEqual(Set(legal), Set([Domino(6, 3), Domino(6, 4)].map(\.normalized)))

        let pick = ai.choosePlay(state: state, seat: .west, config: .init())
        XCTAssertEqual(pick?.normalized, Domino(4, 6).normalized, "6-4 carries count; should be preferred when winning the trick as defender.")
    }

    func testEndgameLookahead_onlyRunsOnFourthChair() {
        var state = GameState(rules: Ruleset(), seed: 1, dealer: .north)
        state.phase = .playing(
            bidder: .north,
            current: .east,
            contract: .points(30),
            trump: .suit(.six),
            trick: Trick(leader: .north, plays: [.init(seat: .north, domino: Domino(6, 0))])
        )
        state.hands[.east] = [Domino(6, 1), Domino(6, 2)].map(\.normalized)
        let engine = GameEngine()
        XCTAssertNil(
            EndgameLookahead.pickIfEndgame(state: state, seat: .east, config: .init(), engine: engine),
            "Partial-trick lookahead is misleading; defer to choosePlay until fourth chair."
        )
    }
}
