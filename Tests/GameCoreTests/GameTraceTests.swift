import XCTest
@testable import GameCore

final class GameTraceTests: XCTestCase {
    func testTraceRoundTrip_ReplayMatchesFinalState() throws {
        let engine = GameEngine()
        var state = GameState(rules: Ruleset(), seed: 12345, dealer: .north)
        let initial = GameSnapshot(state: state)
        var actions: [GameAction] = []

        func step(_ a: GameAction) throws {
            try engine.reduce(state: &state, action: a)
            actions.append(a)
        }

        try step(.newHand)

        // Drive the game forward with deterministic legal choices.
        var safety = 0
        while safety < 4000 {
            safety += 1
            switch state.phase {
            case .bidding(let current, _):
                let legal = engine.legalBids(state: state, seat: current, hideRareBids: false)
                XCTAssertFalse(legal.isEmpty)
                try step(.bid(seat: current, contract: legal[0]))
            case .selectingMarkBidType(let by, let marks):
                let legal = engine.legalMarkBidTypes(state: state, seat: by, marks: marks)
                XCTAssertFalse(legal.isEmpty)
                try step(.selectMarkBidType(seat: by, type: legal[0]))
            case .selectingTrump(let by, _):
                let legal = engine.legalTrumpChoices(state: state, seat: by)
                XCTAssertFalse(legal.isEmpty)
                try step(.selectTrump(seat: by, trump: legal[0]))
            case .selectingDoubles(let by, _):
                let legal = engine.legalDoublesHandles(state: state, seat: by)
                XCTAssertFalse(legal.isEmpty)
                try step(.selectDoubles(seat: by, handle: legal[0]))
            case .selectingNelloDoubles(let by):
                try step(.selectNelloDoubles(seat: by, mode: .ownSuitLow))
            case .playing(_, let current, _, _, _):
                let legal = engine.legalPlays(state: state, seat: current)
                XCTAssertFalse(legal.isEmpty)
                try step(.play(seat: current, domino: legal[0]))
            case .handSummary:
                try step(.acknowledgeHandSummary)
                break
            case .gameOver:
                break
            }

            if case .handSummary = state.phase { break }
        }

        XCTAssertTrue(actions.contains(.newHand), "Sanity: should have progressed beyond start.")

        let trace = GameTrace(initial: initial, actions: actions)
        let data = try JSONEncoder().encode(trace)
        let decoded = try JSONDecoder().decode(GameTrace.self, from: data)

        let replayed = try decoded.replay(using: engine)
        XCTAssertEqual(replayed, state)
    }
}

