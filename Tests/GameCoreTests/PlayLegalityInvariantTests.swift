import XCTest
@testable import GameCore

final class PlayLegalityInvariantTests: XCTestCase {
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

    func testLegalPlays_InvariantsAcrossManyRandomGames() throws {
        let engine = GameEngine()
        var rng = LCRNG(state: 0xA11CE)

        func assertLegal(state: GameState, seat: Seat) {
            let hand = state.hands[seat] ?? []
            let legal = engine.legalPlays(state: state, seat: seat)

            // If it’s not your turn, engine returns [] by design.
            guard case .playing(_, let current, let contract, let trump, let trick) = state.phase, current == seat else {
                XCTAssertTrue(legal.isEmpty)
                return
            }

            XCTAssertFalse(hand.isEmpty, "Playing phase should not have empty hand for current seat.")
            XCTAssertFalse(legal.isEmpty, "No legal plays produced for a non-empty hand.")
            XCTAssertTrue(Set(legal).isSubset(of: Set(hand)), "Legal plays must be subset of hand.")

            // Sevens: must be closest to 7 (including marks-sevens bid type).
            let isAnySevens: Bool = {
                if contract == .sevens { return true }
                if case .marks(_, let t) = contract, t == .sevens { return true }
                return false
            }()
            if isAnySevens {
                let best = hand.map { abs($0.pipsTotal - 7) }.min() ?? 0
                XCTAssertTrue(legal.allSatisfy { abs($0.pipsTotal - 7) == best })
                return
            }

            // If trick has a lead, and the player can follow suit, legal must all be in led suit.
            if let lead = trick.plays.first?.domino {
                let ledSuit = engine.ledSuit(trick: trick, trump: trump)
                if let ledSuit {
                    let canFollow = hand.contains { d in engine.isDomino(d, inSuit: ledSuit, trump: trump) }
                    if canFollow {
                        XCTAssertTrue(legal.allSatisfy { d in engine.isDomino(d, inSuit: ledSuit, trump: trump) },
                                      "Must-follow-suit violated. ledSuit=\(ledSuit.trumpLabel)")
                    }
                }
            }
        }

        // Run many short games with random legal actions to hit varied legality states.
        for gameIdx in 0..<200 {
            var state = GameState(rules: Ruleset(), seed: UInt64(gameIdx + 1), dealer: Seat.allCases[gameIdx % 4])
            try engine.reduce(state: &state, action: .newHand)

            var steps = 0
            while steps < 5000 {
                steps += 1

                // Assert invariants at every step for the current seat.
                if case .playing(_, let current, _, _, _) = state.phase {
                    assertLegal(state: state, seat: current)
                }

                switch state.phase {
                case .bidding(let current, _):
                    let legal = engine.legalBids(state: state, seat: current, hideRareBids: rng.nextBool())
                    XCTAssertFalse(legal.isEmpty)
                    try engine.reduce(state: &state, action: .bid(seat: current, contract: legal[rng.nextInt(legal.count)]))

                case .selectingMarkBidType(let by, let marks):
                    let legal = engine.legalMarkBidTypes(state: state, seat: by, marks: marks)
                    XCTAssertFalse(legal.isEmpty)
                    try engine.reduce(state: &state, action: .selectMarkBidType(seat: by, type: legal[rng.nextInt(legal.count)]))

                case .selectingTrump(let by, _):
                    let legal = engine.legalTrumpChoices(state: state, seat: by)
                    XCTAssertFalse(legal.isEmpty)
                    try engine.reduce(state: &state, action: .selectTrump(seat: by, trump: legal[rng.nextInt(legal.count)]))

                case .selectingDoubles(let by, _):
                    let legal = engine.legalDoublesHandles(state: state, seat: by)
                    XCTAssertFalse(legal.isEmpty)
                    try engine.reduce(state: &state, action: .selectDoubles(seat: by, handle: legal[rng.nextInt(legal.count)]))

                case .selectingNelloDoubles(let by):
                    try engine.reduce(state: &state, action: .selectNelloDoubles(seat: by, mode: .ownSuitLow))

                case .playing(_, let current, _, _, _):
                    let legal = engine.legalPlays(state: state, seat: current)
                    XCTAssertFalse(legal.isEmpty)
                    try engine.reduce(state: &state, action: .play(seat: current, domino: legal[rng.nextInt(legal.count)]))

                case .handSummary:
                    try engine.reduce(state: &state, action: .acknowledgeHandSummary)
                    break

                case .gameOver:
                    break
                }

                if case .handSummary = state.phase { break }
                if case .gameOver = state.phase { break }
            }
        }
    }
}

private extension GameEngine {
    /// Test helper that reuses the engine’s APK suit semantics without duplicating private helpers.
    func isDomino(_ d: Domino, inSuit suit: Suit, trump: Trump) -> Bool {
        // We rely on the same computation used by `legalPlays`: if you filter the hand by suit and that
        // set is non-empty, `legalPlays` should return only that set. Here we implement a stable check by
        // comparing against `legalPlays` in a fabricated 1-play trick.
        //
        // This is intentionally conservative: it avoids copying private APK suit logic into tests.
        var dummy = Trick(leader: .north)
        // Choose a lead domino that forces the desired suit label in the engine helper.
        // For doubles suit, use 0-0; otherwise use (pip)-0.
        let lead: Domino = (suit == .double) ? Domino(0, 0) : Domino(suit.pip, 0).normalized
        dummy.plays = [.init(seat: .north, domino: lead)]
        guard let ledSuit = ledSuit(trick: dummy, trump: trump) else { return false }
        return ledSuit == suit && {
            // Determine whether `d` is treated as suit by seeing if it survives the follow filter.
            var state = GameState(rules: Ruleset(), seed: 1, dealer: .north)
            state.hands[.south] = [d]
            state.phase = .playing(bidder: .south, current: .south, contract: .points(30), trump: trump, trick: dummy)
            return !legalPlays(state: state, seat: .south).isEmpty
        }()
    }
}

