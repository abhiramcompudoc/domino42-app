import XCTest
@testable import GameCore

final class NelloContractTests: XCTestCase {
    func testNello_MadeWhenBidderWinsZeroTricks() throws {
        var rules = Ruleset(goal: .marks(target: 7))
        rules.allowNello = true
        let engine = GameEngine()
        var state = GameState(rules: rules, seed: 1, dealer: .north)
        try engine.reduce(state: &state, action: .newHand)

        // Drive bidding quickly: East bids Nel-O (1 mark). Dealer is north so first is east.
        try engine.reduce(state: &state, action: .bid(seat: .east, contract: .marks(1, .nello)))
        try engine.reduce(state: &state, action: .bid(seat: .south, contract: .pass))
        try engine.reduce(state: &state, action: .bid(seat: .west, contract: .pass))
        try engine.reduce(state: &state, action: .bid(seat: .north, contract: .pass))

        // Choose Nel-O doubles mode.
        try engine.reduce(state: &state, action: .selectNelloDoubles(seat: .east, mode: .ownSuitLow))

        // Simulate end-of-hand outcome: bidder won zero tricks.
        // We directly stamp winners to avoid full-play complexity; scoring uses these winners.
        state.trickWinners = Array(repeating: .south, count: 7)
        // Also stamp tricksWon so point totals remain consistent (they're shown in summary).
        // Points don't affect Nel-O marks scoring; we just want a valid end-of-hand call.
        state.tricksWon[.us] = Array(repeating: [], count: 4)
        state.tricksWon[.them] = Array(repeating: [], count: 3)

        // Force scoring resolution.
        engine.finishHandForTest(state: &state)

        XCTAssertEqual(state.lastHand?.contract, .marks(1, .nello))
        XCTAssertEqual(state.lastHand?.made, true)
        XCTAssertEqual(state.scoreboard.marksThem, 1, "East is Them team; made Nel-O awards Them +1 mark.")
    }

    func testNello_SetWhenBidderWinsAnyTrick() throws {
        var rules = Ruleset(goal: .marks(target: 7))
        rules.allowNello = true
        let engine = GameEngine()
        var state = GameState(rules: rules, seed: 2, dealer: .north)
        try engine.reduce(state: &state, action: .newHand)

        try engine.reduce(state: &state, action: .bid(seat: .east, contract: .marks(1, .nello)))
        try engine.reduce(state: &state, action: .bid(seat: .south, contract: .pass))
        try engine.reduce(state: &state, action: .bid(seat: .west, contract: .pass))
        try engine.reduce(state: &state, action: .bid(seat: .north, contract: .pass))

        try engine.reduce(state: &state, action: .selectNelloDoubles(seat: .east, mode: .ownSuitLow))

        // Bidder (east) wins at least one trick -> set.
        state.trickWinners = [.east] + Array(repeating: .south, count: 6)
        state.tricksWon[.us] = Array(repeating: [], count: 4)
        state.tricksWon[.them] = Array(repeating: [], count: 3)

        engine.finishHandForTest(state: &state)

        XCTAssertEqual(state.lastHand?.made, false)
        XCTAssertEqual(state.scoreboard.marksUs, 1, "Defenders (Us) get +1 mark when Nel-O bidder is set.")
    }
}

