import Foundation
import GameCore

/// Lightweight, deterministic hand evaluator for bidding.
/// Goal: produce conservative caps and monotonic make-probability estimates (not perfect play search).
public struct BidEvaluator: Sendable {
    public struct SuitEval: Sendable, Equatable {
        public let suit: Suit
        public let trumpLength: Int
        public let trumpCountPoints: Int
        public let hasDouble: Bool
        public let hasNextHigh: Bool
        public let doublesCount: Int
        public let totalCountPoints: Int
        public let score: Int
    }

    public let hand: [Domino]
    public let perSuit: [Suit: SuitEval]
    public let bestSuit: Suit

    public init(hand: [Domino]) {
        self.hand = hand
        let totalCount = hand.reduce(0) { $0 + $1.countPoints }
        let doublesCount = hand.filter(\.isDouble).count

        var evals: [Suit: SuitEval] = [:]
        for suit in Suit.allCases where suit != .double {
            let trumpPip = suit.pip
            let trumpTiles = hand.filter { $0.a == trumpPip || $0.b == trumpPip }
            let trumpLen = trumpTiles.count
            let trumpCount = trumpTiles.reduce(0) { $0 + $1.countPoints }
            let hasDouble = hand.contains(Domino(trumpPip, trumpPip))
            // Very rough “next-high” proxy: owning a high pip pairing with trump (e.g., 6-trump or 5-trump).
            let hasNextHigh = trumpTiles.contains { max($0.a, $0.b) >= 6 && min($0.a, $0.b) == trumpPip } ||
                trumpTiles.contains { max($0.a, $0.b) >= 5 && min($0.a, $0.b) == trumpPip }

            // Score is length-first with small control/count bonuses.
            var score = trumpLen * 20
            if hasDouble { score += 18 }
            if hasNextHigh { score += 8 }
            score += trumpCount * 2
            // Doubles in general add some control for bidding confidence.
            score += min(10, doublesCount * 3)
            // But do not let raw count dominate trump choice.
            score += min(8, totalCount / 3)

            evals[suit] = SuitEval(
                suit: suit,
                trumpLength: trumpLen,
                trumpCountPoints: trumpCount,
                hasDouble: hasDouble,
                hasNextHigh: hasNextHigh,
                doublesCount: doublesCount,
                totalCountPoints: totalCount,
                score: score
            )
        }

        self.perSuit = evals
        self.bestSuit = evals.values.max(by: { $0.score < $1.score })?.suit ?? .six
    }

    public func likelyTrumpSuit() -> SuitEval {
        perSuit[bestSuit]!
    }

    /// Conservative max numeric bid based on likely trump length/control and available count.
    /// This is intentionally “stingy” to avoid absurd overbids.
    public func estimateMaxReasonablePointsBid() -> Int {
        let e = likelyTrumpSuit()
        var cap = 30

        // Length is the biggest driver.
        if e.trumpLength >= 3 { cap = 31 }
        if e.trumpLength >= 4 { cap = 33 }
        if e.trumpLength >= 5 { cap = 35 }
        if e.trumpLength >= 6 { cap = 37 }

        // Control adds confidence.
        if e.hasDouble { cap += 1 }
        if e.hasNextHigh { cap += 1 }

        // Count helps, but should not overwhelm.
        cap += min(4, e.totalCountPoints / 10) // 0..3-4

        // Without 3+ trump, don’t go above 31.
        if e.trumpLength < 3 { cap = min(cap, 31) }
        // Without the double, don’t go above 32.
        if !e.hasDouble { cap = min(cap, 32) }

        // One tile in the “best” trump suit is not a real fit: the double is control, not length.
        // Cap numeric ambition at 30 (no 31 on air).
        if e.trumpLength <= 1 {
            cap = min(cap, 30)
        }

        return min(41, max(30, cap))
    }

    /// Monotonic estimate: higher bids reduce probability.
    /// Interpreted as “chance we can make >= bidValue points with best-suit trump”.
    public func estimateMakeProbability(bidValue: Int) -> Double {
        let e = likelyTrumpSuit()

        // Expected points proxy: start near mid-hand and add for length/control/count.
        var expected = 28.0
        expected += Double(min(10, e.totalCountPoints)) * 0.35
        expected += Double(e.trumpLength) * 1.3
        expected += e.hasDouble ? 1.6 : 0.0
        expected += e.hasNextHigh ? 0.9 : 0.0
        expected += Double(min(3, e.doublesCount)) * 0.4

        // Thin trump: expected drops sharply so EV does not favor small raises.
        if e.trumpLength <= 1 {
            expected -= 6.0
            if e.hasDouble { expected -= 4.0 }
        } else if e.trumpLength == 2 {
            expected -= 2.0
        }

        let v = Double(bidValue)
        // Logistic-ish curve around expected.
        let scale = 2.8
        let x = (expected - v) / scale
        let p = 1.0 / (1.0 + exp(-x))
        // Clamp to avoid absolute certainty.
        return min(0.95, max(0.05, p))
    }

    /// Expected value heuristic for comparing candidate bids.
    public func expectedValue(for bidValue: Int) -> Double {
        let p = estimateMakeProbability(bidValue: bidValue)
        // Reward grows with bid; penalty slightly larger to avoid overbidding.
        let reward = Double(bidValue - 29)
        let penalty = Double(42 - (bidValue - 29)) * 1.15
        return p * reward - (1.0 - p) * penalty
    }

    // MARK: - No-trump (“follow me”) bidding signals

    /// Shape summary when there is **no trump suit** (follow led suit; doubles top in suit).
    public struct NoTrumpMetrics: Sendable, Equatable {
        public let suitLengths: [Suit: Int]
        public let longestSuit: Suit
        public let longestSuitLen: Int
        public let doublesCount: Int
        public let totalCountPoints: Int
        /// Heuristic 0…100+ for “can I run tricks without trump help”.
        public let controlScore: Int
    }

    public func noTrumpMetrics() -> NoTrumpMetrics {
        Self.noTrumpMetrics(hand: hand)
    }

    public static func noTrumpMetrics(hand: [Domino]) -> NoTrumpMetrics {
        var suitLengths: [Suit: Int] = [:]
        for s in Suit.allCases where s != .double {
            suitLengths[s] = 0
        }
        for d in hand {
            if let s = Suit(pip: max(d.a, d.b)) {
                suitLengths[s, default: 0] += 1
            }
            if !d.isDouble {
                let lo = min(d.a, d.b)
                if let s2 = Suit(pip: lo) {
                    suitLengths[s2, default: 0] += 1
                }
            }
        }
        let longest = suitLengths.max(by: { $0.value < $1.value }) ?? (.six, 0)
        let doublesCount = hand.filter(\.isDouble).count
        let totalCount = hand.reduce(0) { $0 + $1.countPoints }
        var control = longest.1 * 14
        control += doublesCount * 9
        control += min(24, totalCount)
        if longest.1 >= 4 { control += 12 }
        if longest.1 >= 5 { control += 14 }
        return NoTrumpMetrics(
            suitLengths: suitLengths,
            longestSuit: longest.0,
            longestSuitLen: longest.1,
            doublesCount: doublesCount,
            totalCountPoints: totalCount,
            controlScore: control
        )
    }

    /// Conservative numeric cap when the hand will be played **without trump** (follow-me).
    public func estimateMaxReasonablePointsBidNoTrump() -> Int {
        let m = noTrumpMetrics()
        var cap = 30
        if m.longestSuitLen >= 4 { cap = 31 }
        if m.longestSuitLen >= 5 { cap = 33 }
        if m.doublesCount >= 3 { cap += 1 }
        if m.totalCountPoints >= 15 { cap += 1 }
        if m.totalCountPoints >= 25 { cap += 1 }
        if m.controlScore >= 85 { cap += 1 }
        if m.longestSuitLen < 4 { cap = min(cap, 31) }
        return min(41, max(30, cap))
    }

    public func estimateMakeProbabilityNoTrump(bidValue: Int) -> Double {
        let m = noTrumpMetrics()
        var expected = 26.0
        expected += Double(min(10, m.totalCountPoints)) * 0.45
        expected += Double(m.longestSuitLen) * 1.5
        expected += Double(min(4, m.doublesCount)) * 1.1
        if m.longestSuitLen <= 3 { expected -= 3.0 }
        let v = Double(bidValue)
        let scale = 3.0
        let x = (expected - v) / scale
        let p = 1.0 / (1.0 + exp(-x))
        return min(0.93, max(0.06, p))
    }

    public func expectedValueNoTrump(for bidValue: Int) -> Double {
        let p = estimateMakeProbabilityNoTrump(bidValue: bidValue)
        let reward = Double(bidValue - 29)
        let penalty = Double(42 - (bidValue - 29)) * 1.2
        return p * reward - (1.0 - p) * penalty
    }
}

