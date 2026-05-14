import Foundation
import GameCore

/// Hook for future CoreML / tabular models. Heuristic AI stays canonical; overlays add small bounded scores.
public protocol GameplayPolicyScoring: Sendable {
    /// Tiny additive bonus for ranking candidate plays (already scored by heuristics).
    func playTieBreakBonus(state: GameState, seat: Seat, domino: Domino) -> Double
}

/// Default: no ML influence.
public struct NullGameplayPolicy: GameplayPolicyScoring {
    public init() {}
    public func playTieBreakBonus(state: GameState, seat: Seat, domino: Domino) -> Double { 0 }
}

/// Deterministic stub for plumbing tests (not trained).
public struct StubLearnedGameplayPolicy: GameplayPolicyScoring {
    public var seed: UInt64
    public init(seed: UInt64 = 0xC0FFEE) { self.seed = seed }

    public func playTieBreakBonus(state: GameState, seat: Seat, domino: Domino) -> Double {
        let d = domino.normalized
        let h = UInt64(d.a &* 31 &+ d.b &* 17 &+ seat.rawValue &* 13) ^ seed ^ state.seed
        return Double(Int(h % 17)) * 0.01 - 0.08
    }
}
