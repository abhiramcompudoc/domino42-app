import XCTest
import GameCore
import GameAI

final class GameAITipsHeuristicsTests: XCTestCase {
    func testChoosePlay_DonatesCountWhenPartnerWinningTrickSoFar() {
        // Partner (south) is currently winning; east (AI) should donate 10-count if it doesn't flip winner.
        let ai = GameAI()
        let rules = Ruleset()
        let engine = GameEngine()
        var state = GameState(rules: rules, seed: 1, dealer: .north)

        // Trump is fives (irrelevant for this trick), bidder is north; east is defender but donation heuristic
        // applies only when NOT defending, so set bidder to east team to make east "making".
        // East/West are THEM; set bidder = east so east is on bidder team.
        state.hands = [
            .north: [],
            .east: [Domino(6, 4), Domino(2, 6)], // 6-4 is 10-count, both follow led suit 6
            .south: [],
            .west: [],
        ]
        state.phase = .playing(
            bidder: .east,
            current: .east,
            contract: .points(30),
            trump: .suit(.five),
            trick: .init(
                leader: .north,
                plays: [
                    .init(seat: .north, domino: Domino(6, 0)), // led suit sixes
                    .init(seat: .south, domino: Domino(6, 6)), // partner of north, but winner so far is south
                ]
            )
        )

        let legal = engine.legalPlays(state: state, seat: .east)
        XCTAssertEqual(Set(legal), Set([Domino(6, 4), Domino(2, 6)]))

        let pick = ai.choosePlay(state: state, seat: .east, config: AIConfig())
        XCTAssertEqual(pick, Domino(6, 4), "Should donate 10-count when it does not change partner-winning state.")
    }

    func testChoosePlay_DoubleTempoPrefersNextHighestOverDoubleWhenFollowingSuit() {
        // Led suit is ones; east holds 1-1 and 6-1; should prefer 6-1 (next-highest) over 1-1.
        let ai = GameAI()
        let rules = Ruleset()
        let engine = GameEngine()
        var state = GameState(rules: rules, seed: 2, dealer: .north)

        state.hands = [
            .north: [],
            .east: [Domino(1, 1), Domino(6, 1)],
            .south: [],
            .west: [],
        ]
        state.phase = .playing(
            bidder: .east,
            current: .east,
            contract: .points(30),
            trump: .suit(.five),
            trick: .init(
                leader: .north,
                plays: [
                    .init(seat: .north, domino: Domino(1, 0)), // led suit ones
                ]
            )
        )

        let legal = engine.legalPlays(state: state, seat: .east)
        XCTAssertEqual(Set(legal), Set([Domino(1, 1), Domino(6, 1)]))

        let pick = ai.choosePlay(state: state, seat: .east, config: AIConfig())
        XCTAssertEqual(pick, Domino(6, 1))
    }
}

