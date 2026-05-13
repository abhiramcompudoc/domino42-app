import XCTest
@testable import GameCore
@testable import GameAI

final class RandomSoak1000HandsTests: XCTestCase {
    private struct LCRNG {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
        mutating func nextInt(_ upperBound: Int) -> Int {
            precondition(upperBound > 0)
            return Int(next() % UInt64(upperBound))
        }
        mutating func nextBool() -> Bool { (next() & 1) == 1 }
    }

    func testRandomSoak_1000Hands_NoCrashes_AllActionsLegal() throws {
        let engine = GameEngine()
        let ai = GameAI()
        var rng = LCRNG(state: 0x42_42_42_A11CE)

        // Run 1000 independent hands with randomized-but-legal actions.
        for handIndex in 0..<1000 {
            var rules = Ruleset(
                goal: rng.nextBool() ? .points(target: 250) : .marks(target: 7),
                forceLastBidder: rng.nextBool()
            )
            // Keep variants constrained for soak stability (intersection-ish).
            rules.allowSplash = true
            rules.allowLow = true
            rules.allowSevens = true

            var state = GameState(
                rules: rules,
                seed: rng.next() & 0xffff_ffff,
                dealer: Seat(rawValue: Int(rng.next() % 4)) ?? .north
            )

            try engine.reduce(state: &state, action: .newHand)

            var steps = 0
            var finishedHand = false
            while steps < 8000 {
                steps += 1
                let cfg = AIConfig(
                    difficulty: rng.nextBool() ? .normal : .easy,
                    hideRareBids: rng.nextBool(),
                    neverBids: false,
                    aggression: rng.nextBool() ? .normal : (rng.nextBool() ? .aggressive : .veryAggressive)
                )

                switch state.phase {
                case .bidding(let current, _):
                    let legal = engine.legalBids(state: state, seat: current, hideRareBids: cfg.hideRareBids)
                    XCTAssertFalse(legal.isEmpty)

                    // Mix AI proposal + random choice to maximize coverage.
                    let proposed = ai.chooseBid(state: state, seat: current, config: cfg)
                    XCTAssertTrue(legal.contains(proposed), "AI proposed illegal bid \(proposed.displayName)")
                    let pick = rng.nextBool() ? proposed : legal[rng.nextInt(legal.count)]
                    try engine.reduce(state: &state, action: .bid(seat: current, contract: pick))

                case .selectingMarkBidType(let by, let marks):
                    let legal = engine.legalMarkBidTypes(state: state, seat: by, marks: marks)
                    XCTAssertFalse(legal.isEmpty)
                    let pick = legal[rng.nextInt(legal.count)]
                    try engine.reduce(state: &state, action: .selectMarkBidType(seat: by, type: pick))

                case .selectingTrump(let by, let contract):
                    let legal = engine.legalTrumpChoices(state: state, seat: by)
                    XCTAssertFalse(legal.isEmpty)
                    let proposed = ai.chooseTrump(state: state, seat: by, contract: contract, config: cfg)
                    XCTAssertTrue(legal.contains(proposed))
                    let pick = rng.nextBool() ? proposed : legal[rng.nextInt(legal.count)]
                    try engine.reduce(state: &state, action: .selectTrump(seat: by, trump: pick))

                case .selectingDoubles(let by, _):
                    let legal = engine.legalDoublesHandles(state: state, seat: by)
                    XCTAssertFalse(legal.isEmpty)
                    let proposed = ai.chooseDoublesHandle(state: state, seat: by, config: cfg)
                    XCTAssertTrue(legal.contains(proposed))
                    let pick = rng.nextBool() ? proposed : legal[rng.nextInt(legal.count)]
                    try engine.reduce(state: &state, action: .selectDoubles(seat: by, handle: pick))

                case .selectingNelloDoubles(let by):
                    let mode = ai.chooseNelloDoublesMode(state: state, seat: by, config: cfg)
                    try engine.reduce(state: &state, action: .selectNelloDoubles(seat: by, mode: mode))

                case .playing(_, let current, _, _, _):
                    let legal = engine.legalPlays(state: state, seat: current)
                    XCTAssertFalse(legal.isEmpty)
                    let proposed = EndgameLookahead.pickIfEndgame(state: state, seat: current, config: cfg, engine: engine)
                        ?? ai.choosePlay(state: state, seat: current, config: cfg)
                    XCTAssertNotNil(proposed)
                    let play = (proposed != nil && legal.contains(proposed!)) ? proposed! : legal[rng.nextInt(legal.count)]
                    XCTAssertTrue(legal.contains(play))
                    try engine.reduce(state: &state, action: .play(seat: current, domino: play))

                case .handSummary:
                    // End of hand reached successfully.
                    finishedHand = true
                    break

                case .gameOver:
                    finishedHand = true
                    break
                }
            }

            XCTAssertTrue(finishedHand, "Hand \(handIndex) did not terminate within step budget.")
        }
    }
}

