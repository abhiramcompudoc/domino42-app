import Foundation
import GameCore

public enum CounterStrategyVariant: String, Sendable, Codable, Equatable, CaseIterable {
    case baseline
    case conservativeDefense
    case voidProbingDefense
    case trumpHoldDefense
    case aggressiveTrumpPull
}

/// Confidence-gated, bounded pattern detection producing a small counter-strategy variant.
public enum PatternCounter {
    public static func chooseVariant(stats: AdaptiveAIStats, confidence: Double, engagement: Double) -> CounterStrategyVariant {
        let c = clamp01(confidence)
        let e = clamp01(engagement)
        guard c >= 0.35, e >= 0.35 else { return .baseline }

        let open = stats.openRateLong.isInitialized ? stats.openRateLong.value : 0.5
        let made = stats.contractsMadeRateLong.isInitialized ? stats.contractsMadeRateLong.value : 0.5
        let illegal = stats.illegalAttemptRateLong.isInitialized ? stats.illegalAttemptRateLong.value : 0.0
        let defenderStop = stats.defenderStopRateLong.isInitialized ? stats.defenderStopRateLong.value : 0.5
        let jump = stats.jumpBidRateLong.isInitialized ? stats.jumpBidRateLong.value : 0.35

        // If illegal attempts are high, avoid “punishing” lines; stay conservative.
        if illegal > 0.25 { return .conservativeDefense }

        // Frequent jump-bidding + willingness to open → pull trumps / pressure.
        if jump > 0.52, open > 0.55, made > 0.45 { return .aggressiveTrumpPull }

        // If player is skilled and opens often, push a tougher defense.
        if made > 0.7, open > 0.65 { return .trumpHoldDefense }

        // If player is skilled but rarely opens, probe voids / apply pressure.
        if made > 0.7, open < 0.35 { return .voidProbingDefense }

        // Strong defenders (often set opponents) → lean on trump-hold style.
        if made > 0.55, defenderStop > 0.58 { return .trumpHoldDefense }

        return .baseline
    }

    private static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
}

