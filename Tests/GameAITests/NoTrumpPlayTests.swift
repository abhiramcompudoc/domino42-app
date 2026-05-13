import XCTest
@testable import GameAI
@testable import GameCore

final class NoTrumpPlayTests: XCTestCase {
    func testChoosePlay_NoTrumpFollowsLowInSuitWhenTipsOff() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 1, dealer: .north)
        // East follows north’s 5-5 lead; must play a five; prefer low tile heuristic.
        state.phase = .playing(
            bidder: .north,
            current: .east,
            contract: .points(31),
            trump: .none,
            trick: Trick(leader: .north, plays: [.init(seat: .north, domino: Domino(5, 5))])
        )
        state.hands[.east] = [Domino(2, 5), Domino(4, 5)].map(\.normalized)
        var cfg = AIConfig(difficulty: .normal, aggression: .normal)
        cfg.useTipsHeuristics = false
        let pick = ai.choosePlay(state: state, seat: .east, config: cfg)
        XCTAssertEqual(pick, Domino(2, 5))
    }
}
