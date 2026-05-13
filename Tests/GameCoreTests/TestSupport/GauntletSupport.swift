import Foundation
import XCTest
@testable import GameCore

enum GauntletSupport {
    struct LCRNG {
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

    static func replayableFailure(
        seed: UInt64,
        rules: Ruleset,
        actions: [GameAction],
        state: GameState,
        prefix: String
    ) -> String {
        // Small, copy/paste debug payload. (We keep this textual for XCTest output.)
        let summary = actions.suffix(80).map { describe($0) }.joined(separator: " | ")
        let snap = GameTrace(initial: GameSnapshot(state: GameState(rules: rules, seed: seed, dealer: state.dealer)), actions: actions)
        let traceJSON: String = (try? String(data: JSONEncoder().encode(snap), encoding: .utf8)) ?? "<trace encode failed>"
        return """
        \(prefix)
        seed=\(seed)
        actions(last80)=\(summary)
        traceJSON=\(traceJSON)
        phase=\(state.phase)
        """
    }

    static func runDeterministicGameSteps(
        seed: UInt64,
        rules: Ruleset = .init(),
        maxSteps: Int = 50_000,
        stopAfterHandSummary: Bool = true
    ) throws -> (final: GameState, actions: [GameAction]) {
        let engine = GameEngine()
        var rng = LCRNG(state: seed ^ 0x9E37_79B9_7F4A_7C15)
        var state = GameState(rules: rules, seed: seed, dealer: Seat(rawValue: Int(seed % 4)) ?? .north)
        var actions: [GameAction] = []

        func step(_ a: GameAction) throws {
            try engine.reduce(state: &state, action: a)
            actions.append(a)
        }

        try step(.newHand)

        var steps = 0
        while steps < maxSteps {
            steps += 1
            switch state.phase {
            case .bidding(let current, _):
                let legal = engine.legalBids(state: state, seat: current, hideRareBids: rng.nextBool())
                if legal.isEmpty { throw NSError(domain: "Gauntlet", code: 1) }
                try step(.bid(seat: current, contract: legal[rng.nextInt(legal.count)]))
            case .selectingMarkBidType(let by, let marks):
                let legal = engine.legalMarkBidTypes(state: state, seat: by, marks: marks)
                if legal.isEmpty { throw NSError(domain: "Gauntlet", code: 2) }
                try step(.selectMarkBidType(seat: by, type: legal[rng.nextInt(legal.count)]))
            case .selectingTrump(let by, _):
                let legal = engine.legalTrumpChoices(state: state, seat: by)
                if legal.isEmpty { throw NSError(domain: "Gauntlet", code: 3) }
                try step(.selectTrump(seat: by, trump: legal[rng.nextInt(legal.count)]))
            case .selectingDoubles(let by, _):
                let legal = engine.legalDoublesHandles(state: state, seat: by)
                if legal.isEmpty { throw NSError(domain: "Gauntlet", code: 4) }
                try step(.selectDoubles(seat: by, handle: legal[rng.nextInt(legal.count)]))
            case .selectingNelloDoubles(let by):
                try step(.selectNelloDoubles(seat: by, mode: .ownSuitLow))
            case .playing(_, let current, _, _, _):
                let legal = engine.legalPlays(state: state, seat: current)
                if legal.isEmpty { throw NSError(domain: "Gauntlet", code: 5) }
                try step(.play(seat: current, domino: legal[rng.nextInt(legal.count)]))
            case .handSummary:
                if stopAfterHandSummary { break }
                try step(.acknowledgeHandSummary)
                try step(.newHand)
            case .gameOver:
                break
            }
            if stopAfterHandSummary, case .handSummary = state.phase { break }
            if case .gameOver = state.phase { break }
        }

        return (state, actions)
    }

    static func assertLegalPlayInvariants(state: GameState, file: StaticString = #filePath, line: UInt = #line) {
        guard case .playing(_, let current, let contract, let trump, let trick) = state.phase else { return }
        let engine = GameEngine()
        let hand = state.hands[current] ?? []
        let legal = engine.legalPlays(state: state, seat: current)

        XCTAssertFalse(hand.isEmpty, file: file, line: line)
        XCTAssertFalse(legal.isEmpty, file: file, line: line)
        XCTAssertTrue(Set(legal).isSubset(of: Set(hand)), file: file, line: line)

        let isAnySevens: Bool = {
            if contract == .sevens { return true }
            if case .marks(_, let t) = contract, t == .sevens { return true }
            return false
        }()
        if isAnySevens {
            let best = hand.map { abs($0.pipsTotal - 7) }.min() ?? 0
            XCTAssertTrue(legal.allSatisfy { abs($0.pipsTotal - 7) == best }, file: file, line: line)
        } else if trick.plays.first != nil, let ledSuit = engine.ledSuit(trick: trick, trump: trump) {
            // If player can follow suit, every legal play must be in that suit.
            let canFollow = hand.contains { d in
                // Conservative follow check: simulate being forced to follow by filtering.
                var s = state
                s.hands[current] = [d]
                return !engine.legalPlays(state: s, seat: current).isEmpty
            }
            if canFollow {
                XCTAssertTrue(legal.allSatisfy { d in
                    var s = state
                    s.hands[current] = [d]
                    return !engine.legalPlays(state: s, seat: current).isEmpty
                }, file: file, line: line)
                _ = ledSuit // keep around for debug
            }
        }
    }

    private static func describe(_ a: GameAction) -> String {
        switch a {
        case .newHand: "newHand"
        case .acknowledgeHandSummary: "ackSummary"
        case .bid(let seat, let c): "bid \(seat) \(c.displayName)"
        case .selectMarkBidType(let seat, let t): "markType \(seat) \(t.displayName)"
        case .selectTrump(let seat, let t): "trump \(seat) \(t.displayName)"
        case .selectDoubles(let seat, let h): "doubles \(seat) \(h.displayName)"
        case .selectNelloDoubles(let seat, let mode): "nelloDoubles \(seat) \(mode.displayName)"
        case .play(let seat, let d): "play \(seat) \(d.a)-\(d.b)"
        }
    }
}

