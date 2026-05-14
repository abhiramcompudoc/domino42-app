import Foundation
import GameCore

/// Bounded random rollouts to score alternative **legal** plays at a snapshot (debug / batch tooling).
/// Opponents play uniform random legal tiles; only the first trick after the candidate play is scored.
public enum ShallowRolloutTeacher {
    private struct LCG64 {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
    }

    /// Returns average team trick-win indicator in `[0,1]` for `seat` if they play `domino` first in current trick.
    public static func averageTrickWinScore(
        state: GameState,
        seat: Seat,
        domino: Domino,
        samples: Int,
        engine: GameEngine = GameEngine()
    ) throws -> Double {
        guard samples > 0 else { return 0 }
        var acc = 0.0
        var used = 0
        for i in 0..<samples {
            var rng = LCG64(state: UInt64(i &* 0xA0761D65) ^ state.seed ^ UInt64(domino.a << 8 | domino.b))
            var st = state
            let winsBefore = st.trickWinners.count
            try engine.reduce(state: &st, action: .play(seat: seat, domino: domino))
            try finishCurrentTrickRandomly(&st, engine: engine, rng: &rng)
            guard st.trickWinners.count > winsBefore, let winner = st.trickWinners.last else { continue }
            acc += winner.rulesetTeam == seat.rulesetTeam ? 1.0 : 0.0
            used += 1
        }
        guard used > 0 else { return 0 }
        return acc / Double(used)
    }

    /// Replay `trace`; at each `.play` emit a line comparing trace choice vs best rollout score among legals.
    public static func annotatePlayActions(
        from trace: GameTrace,
        samplesPerDecision: Int,
        engine: GameEngine = GameEngine()
    ) throws -> [String] {
        var st = trace.initial.state
        var lines: [String] = []
        for a in trace.actions {
            if case .play(let seat, let domino) = a {
                if case .playing = st.phase {
                    let legal = engine.legalPlays(state: st, seat: seat)
                    if legal.count >= 2 {
                        var best: Domino?
                        var bestScore = -1.0
                        for d in legal {
                            let sc = try averageTrickWinScore(state: st, seat: seat, domino: d, samples: samplesPerDecision, engine: engine)
                            if sc > bestScore {
                                bestScore = sc
                                best = d
                            }
                        }
                        let tag = (best == domino) ? "match" : "diff"
                        lines.append("\(tag) seat=\(seat.rawValue) picked=\(domino.normalized.a)-\(domino.normalized.b) rollout_best=\(best.map { "\($0.normalized.a)-\($0.normalized.b)" } ?? "?") score=\(String(format: "%.2f", bestScore))")
                    }
                }
            }
            try engine.reduce(state: &st, action: a)
        }
        return lines
    }

    private static func finishCurrentTrickRandomly(
        _ st: inout GameState,
        engine: GameEngine,
        rng: inout LCG64
    ) throws {
        while case .playing(_, let current, _, _, let trick) = st.phase, !trickIsComplete(trick, state: st) {
            let legal = engine.legalPlays(state: st, seat: current)
            guard !legal.isEmpty else { break }
            let idx = Int(rng.next() % UInt64(max(1, legal.count)))
            let pick = legal[min(idx, legal.count - 1)]
            try engine.reduce(state: &st, action: .play(seat: current, domino: pick))
        }
    }

    private static func expectedPlaysPerTrick(state: GameState) -> Int {
        (state.satOutSeat == nil) ? 4 : 3
    }

    private static func trickIsComplete(_ trick: Trick, state: GameState) -> Bool {
        trick.plays.count >= expectedPlaysPerTrick(state: state)
    }
}
