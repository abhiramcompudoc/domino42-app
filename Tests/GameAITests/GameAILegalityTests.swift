import XCTest
@testable import GameAI
@testable import GameCore

final class GameAILegalityTests: XCTestCase {
    private struct LCRNG {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
    }

    func testNeverBidsHonorsForcedLastBidderLegality() {
        var rules = Ruleset()
        rules.forceLastBidder = true
        var state = GameState(rules: rules, seed: 1, dealer: .north)
        state.phase = .bidding(
            current: .north,
            highest: BidState(bidder: nil, contract: nil, passedOut: [.east, .south, .west])
        )
        let ai = GameAI()
        let config = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: true)

        let legal = GameEngine().legalBids(state: state, seat: .north, hideRareBids: false)
        XCTAssertFalse(legal.contains(.pass), "Forced bidder turn must not allow pass.")

        let bid = ai.chooseBid(state: state, seat: .north, config: config)
        XCTAssertFalse(bid == .pass, "AI must not return an illegal forced pass.")
        XCTAssertTrue(legal.contains(bid), "AI bid must come from engine legal bids.")
    }

    func testAIActionsAlwaysStayLegalAcrossManyGames() throws {
        let engine = GameEngine()
        let ai = GameAI()
        var rng = LCRNG(state: 0xA11CE_4242)

        for game in 0..<120 {
            var state = GameState(
                rules: Ruleset(goal: (game % 2 == 0) ? .points(target: 250) : .marks(target: 7)),
                seed: rng.next() & 0xffff_ffff,
                dealer: .north
            )
            try engine.reduce(state: &state, action: .newHand)

            var steps = 0
            while steps < 35_000 {
                steps += 1
                let hideRare = (rng.next() & 1) == 1
                let config = AIConfig(
                    difficulty: (rng.next() & 1) == 1 ? .normal : .easy,
                    hideRareBids: hideRare,
                    neverBids: false
                )

                switch state.phase {
                case .bidding(let current, _):
                    let legal = engine.legalBids(state: state, seat: current, hideRareBids: config.hideRareBids)
                    XCTAssertFalse(legal.isEmpty)
                    let bid = ai.chooseBid(state: state, seat: current, config: config)
                    XCTAssertTrue(legal.contains(bid), "Illegal AI bid: \(bid.displayName)")
                    try engine.reduce(state: &state, action: .bid(seat: current, contract: bid))

                case .selectingMarkBidType(let by, let marks):
                    let legal = engine.legalMarkBidTypes(state: state, seat: by, marks: marks)
                    XCTAssertFalse(legal.isEmpty)
                    let proposed = ai.chooseMarkBidType(state: state, seat: by, marks: marks, config: config)
                    let chosen = legal.contains(proposed) ? proposed : (legal.contains(.high) ? .high : legal[0])
                    try engine.reduce(state: &state, action: .selectMarkBidType(seat: by, type: chosen))

                case .selectingTrump(let by, let contract):
                    let legal = engine.legalTrumpChoices(state: state, seat: by)
                    XCTAssertFalse(legal.isEmpty)
                    let trump = ai.chooseTrump(state: state, seat: by, contract: contract, config: config)
                    XCTAssertTrue(legal.contains(trump), "Illegal AI trump: \(trump.displayName)")
                    try engine.reduce(state: &state, action: .selectTrump(seat: by, trump: trump))

                case .selectingDoubles(let by, _):
                    let legal = engine.legalDoublesHandles(state: state, seat: by)
                    XCTAssertFalse(legal.isEmpty)
                    let handle = ai.chooseDoublesHandle(state: state, seat: by, config: config)
                    XCTAssertTrue(legal.contains(handle), "Illegal AI doubles handle: \(handle.displayName)")
                    try engine.reduce(state: &state, action: .selectDoubles(seat: by, handle: handle))

                case .selectingNelloDoubles(let by):
                    let mode = ai.chooseNelloDoublesMode(state: state, seat: by, config: config)
                    try engine.reduce(state: &state, action: .selectNelloDoubles(seat: by, mode: mode))

                case .playing(_, let current, _, _, _):
                    let legal = engine.legalPlays(state: state, seat: current)
                    XCTAssertFalse(legal.isEmpty)
                    let play = ai.choosePlay(state: state, seat: current, config: config)
                    XCTAssertNotNil(play, "AI play should not be nil when legal plays exist.")
                    guard let play else { continue }
                    XCTAssertTrue(legal.contains(play), "Illegal AI play: \(play)")
                    try engine.reduce(state: &state, action: .play(seat: current, domino: play))

                case .handSummary:
                    try engine.reduce(state: &state, action: .acknowledgeHandSummary)
                    try engine.reduce(state: &state, action: .newHand)

                case .gameOver:
                    steps = 35_000
                }
            }
        }
    }
}
