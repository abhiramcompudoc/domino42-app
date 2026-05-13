import XCTest
@testable import GameCore

/// Deterministic soak tests that try to break the engine by exploring many legal action sequences.
final class EngineSoakTests: XCTestCase {
    private struct LCRNG {
        var state: UInt64
        mutating func next() -> UInt64 {
            // PCG-style LCG constants (deterministic, fast).
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }

        mutating func nextInt(_ upperBound: Int) -> Int {
            precondition(upperBound > 0)
            return Int(next() % UInt64(upperBound))
        }
    }

    func testSoak_RandomLegalActions_DoNotCrashOrDeadlock() throws {
        let engine = GameEngine()
        let rules = Ruleset()

        var rng = LCRNG(state: 0xC0FFEE)
        var state = GameState(rules: rules, seed: 123, dealer: .north)

        // Run multiple hands across many random legal choices.
        let targetHandSummaries = 1500
        var completedHands = 0

        // Hard cap to prevent accidental infinite loops.
        let maxSteps = 1_500_000
        var steps = 0

        try engine.reduce(state: &state, action: .newHand)

        while completedHands < targetHandSummaries {
            steps += 1
            XCTAssertLessThan(steps, maxSteps, "Soak test exceeded maxSteps; likely a stuck phase.")

            switch state.phase {
            case .bidding(let current, _):
                // Randomize the UI's "hide rare bids" setting to exercise both menu paths.
                let hideRareBids = (rng.next() & 1) == 1
                let legal = engine.legalBids(state: state, seat: current, hideRareBids: hideRareBids)
                XCTAssertFalse(legal.isEmpty, "No legal bids for \(current) in bidding phase.")
                let pick = legal[rng.nextInt(legal.count)]
                try engine.reduce(state: &state, action: .bid(seat: current, contract: pick))

            case .selectingMarkBidType(let by, let marks):
                let legal = engine.legalMarkBidTypes(state: state, seat: by, marks: marks)
                XCTAssertFalse(legal.isEmpty, "No legal mark bid types for \(by).")
                let pick = legal[rng.nextInt(legal.count)]
                try engine.reduce(state: &state, action: .selectMarkBidType(seat: by, type: pick))

            case .selectingTrump(let by, _):
                let legal = engine.legalTrumpChoices(state: state, seat: by)
                XCTAssertFalse(legal.isEmpty, "No legal trump choices for \(by).")
                let pick = legal[rng.nextInt(legal.count)]
                try engine.reduce(state: &state, action: .selectTrump(seat: by, trump: pick))

            case .selectingDoubles(let by, _):
                let legal = engine.legalDoublesHandles(state: state, seat: by)
                XCTAssertFalse(legal.isEmpty, "No legal doubles handle choices for \(by).")
                let pick = legal[rng.nextInt(legal.count)]
                try engine.reduce(state: &state, action: .selectDoubles(seat: by, handle: pick))
            case .selectingNelloDoubles(let by):
                try engine.reduce(state: &state, action: .selectNelloDoubles(seat: by, mode: .ownSuitLow))

            case .playing(_, let current, _, _, _):
                let legal = engine.legalPlays(state: state, seat: current)
                XCTAssertFalse(legal.isEmpty, "No legal plays for \(current).")
                let pick = legal[rng.nextInt(legal.count)]
                try engine.reduce(state: &state, action: .play(seat: current, domino: pick))

            case .handSummary:
                completedHands += 1
                try engine.reduce(state: &state, action: .acknowledgeHandSummary)
                try engine.reduce(state: &state, action: .newHand)

            case .gameOver:
                // Restart a new game; soak is about engine safety/invariants, not goal tuning.
                state = GameState(rules: rules, seed: rng.next(), dealer: .north)
                try engine.reduce(state: &state, action: .newHand)
            }
        }
    }

    func testSoak_ManyGames_ReproducibleOnFailure() throws {
        let engine = GameEngine()
        var rng = LCRNG(state: 0xD00D_F00D)

        func runOneGame(seed: UInt64, goal: Ruleset.GameGoal) throws {
            var state = GameState(rules: Ruleset(goal: goal), seed: seed, dealer: .north)
            var log: [String] = []
            let gamesStart = (state.scoreboard.gamesUs, state.scoreboard.gamesThem)
            
            func tail() -> String {
                log.suffix(30).joined(separator: " | ")
            }

            func record(_ action: GameAction) {
                // Keep it human-readable in failures.
                switch action {
                case .newHand: log.append("newHand")
                case .bid(let seat, let c): log.append("bid \(seat) \(c.displayName)")
                case .selectMarkBidType(let seat, let t): log.append("markType \(seat) \(t.displayName)")
                case .selectTrump(let seat, let t): log.append("trump \(seat) \(t.displayName)")
                case .selectDoubles(let seat, let h): log.append("doubles \(seat) \(h.displayName)")
                case .selectNelloDoubles(let seat, let mode): log.append("nelloDoubles \(seat) \(mode.displayName)")
                case .play(let seat, let d): log.append("play \(seat) \(d.a)-\(d.b)")
                case .acknowledgeHandSummary: log.append("ackSummary")
                }
                if log.count > 3000 { log.removeFirst(log.count - 3000) }
            }

            // Hard caps: if we hit these, we’re stuck.
            let maxSteps = 250_000
            var steps = 0

            func step(_ action: GameAction) throws {
                record(action)
                try engine.reduce(state: &state, action: action)
            }

            try step(.newHand)

            while true {
                steps += 1
                if steps > maxSteps {
                    throw NSError(
                        domain: "EngineSoakTests",
                        code: 1,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "Stuck game. seed=\(seed) goal=\(goal) lastActions=\(tail())",
                        ]
                    )
                }

                switch state.phase {
                case .bidding(let current, _):
                    let hideRare = (rng.next() & 1) == 1
                    let legal = engine.legalBids(state: state, seat: current, hideRareBids: hideRare)
                    if legal.isEmpty {
                        throw NSError(
                            domain: "EngineSoakTests",
                            code: 2,
                            userInfo: [
                                NSLocalizedDescriptionKey:
                                    "No legal bids. seed=\(seed) goal=\(goal) current=\(current) lastActions=\(tail())",
                            ]
                        )
                    }
                    let pick = legal[rng.nextInt(legal.count)]
                    try step(.bid(seat: current, contract: pick))

                case .selectingMarkBidType(let by, let marks):
                    let legal = engine.legalMarkBidTypes(state: state, seat: by, marks: marks)
                    if legal.isEmpty {
                        throw NSError(
                            domain: "EngineSoakTests",
                            code: 3,
                            userInfo: [
                                NSLocalizedDescriptionKey:
                                    "No legal mark types. seed=\(seed) goal=\(goal) by=\(by) marks=\(marks) lastActions=\(tail())",
                            ]
                        )
                    }
                    let pick = legal[rng.nextInt(legal.count)]
                    try step(.selectMarkBidType(seat: by, type: pick))

                case .selectingTrump(let by, _):
                    let legal = engine.legalTrumpChoices(state: state, seat: by)
                    if legal.isEmpty {
                        throw NSError(
                            domain: "EngineSoakTests",
                            code: 4,
                            userInfo: [
                                NSLocalizedDescriptionKey:
                                    "No legal trump choices. seed=\(seed) goal=\(goal) by=\(by) lastActions=\(tail())",
                            ]
                        )
                    }
                    let pick = legal[rng.nextInt(legal.count)]
                    try step(.selectTrump(seat: by, trump: pick))

                case .selectingDoubles(let by, _):
                    let legal = engine.legalDoublesHandles(state: state, seat: by)
                    if legal.isEmpty {
                        throw NSError(
                            domain: "EngineSoakTests",
                            code: 5,
                            userInfo: [
                                NSLocalizedDescriptionKey:
                                    "No legal doubles handles. seed=\(seed) goal=\(goal) by=\(by) lastActions=\(tail())",
                            ]
                        )
                    }
                    let pick = legal[rng.nextInt(legal.count)]
                    try step(.selectDoubles(seat: by, handle: pick))

                case .selectingNelloDoubles(let by):
                    try step(.selectNelloDoubles(seat: by, mode: .ownSuitLow))

                case .playing(_, let current, _, _, _):
                    let legal = engine.legalPlays(state: state, seat: current)
                    if legal.isEmpty {
                        throw NSError(
                            domain: "EngineSoakTests",
                            code: 6,
                            userInfo: [
                                NSLocalizedDescriptionKey:
                                    "No legal plays. seed=\(seed) goal=\(goal) current=\(current) lastActions=\(tail())",
                            ]
                        )
                    }
                    let pick = legal[rng.nextInt(legal.count)]
                    try step(.play(seat: current, domino: pick))

                case .handSummary:
                    try step(.acknowledgeHandSummary)
                    try step(.newHand)

                case .gameOver:
                    return
                }

                // Our engine currently treats "game" as a scoreboard games increment; it does not
                // always transition to `.gameOver`. Use the same boundary here to avoid false “stuck” failures.
                let gamesNow = (state.scoreboard.gamesUs, state.scoreboard.gamesThem)
                if gamesNow != gamesStart {
                    return
                }
            }
        }

        // Run a bunch of full games under both goals.
        for i in 0..<250 {
            let seed = rng.next() & 0xffff_ffff
            let goal: Ruleset.GameGoal = (i % 2 == 0) ? .points(target: 250) : .marks(target: 7)
            try runOneGame(seed: seed, goal: goal)
        }
    }

    func testQuitEarlySuggestion_IsDeterministicForFixedSeedAndChoices() throws {
        let engine = GameEngine()

        func runTrace(seed: UInt64, rngSeed: UInt64) throws -> [String] {
            var rng = LCRNG(state: rngSeed)
            var state = GameState(rules: Ruleset(goal: .points(target: 250)), seed: seed, dealer: .north)
            var trace: [String] = []

            func recordTrickBoundaryIfNeeded() {
                // `quitEarlySuggestion` is updated after each completed trick (4 plays).
                if state.playHistory.count % 4 == 0, !state.playHistory.isEmpty {
                    let token: String = switch state.quitEarlySuggestion?.winnerFlag {
                    case .some(true): "C"
                    case .some(false): "X"
                    case .none: "N"
                    }
                    trace.append(token)
                }
            }

            try engine.reduce(state: &state, action: .newHand)

            // Take a bounded number of steps; we only care that the emitted sequence matches across runs.
            let maxSteps = 40_000
            var steps = 0

            while trace.count < 120 {
                steps += 1
                XCTAssertLessThan(steps, maxSteps, "Trace exceeded maxSteps; likely stuck.")

                switch state.phase {
                case .bidding(let current, _):
                    let hideRare = (rng.next() & 1) == 1
                    let legal = engine.legalBids(state: state, seat: current, hideRareBids: hideRare)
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
                    recordTrickBoundaryIfNeeded()

                case .handSummary:
                    try engine.reduce(state: &state, action: .acknowledgeHandSummary)
                    try engine.reduce(state: &state, action: .newHand)

                case .gameOver:
                    break
                }
            }

            return trace
        }

        let seed: UInt64 = 0xBADC0FFE
        let rngSeed: UInt64 = 0xFEEDFACE

        let a = try runTrace(seed: seed, rngSeed: rngSeed)
        let b = try runTrace(seed: seed, rngSeed: rngSeed)
        XCTAssertEqual(a, b, "quit-early suggestion sequence must be deterministic for a fixed seed + fixed choices.")
    }
}

