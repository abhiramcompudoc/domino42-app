import Foundation
import GameCore

/// Converts long-memory player stats into bounded AI configuration adjustments.
/// This is intentionally lightweight (offline), deterministic, and confidence-gated.
public struct AdaptiveAIPolicy: Sendable, Codable, Equatable {
    public var skillEstimate: Double       // 0..1
    public var riskTolerance: Double       // 0..1
    public var engagement: Double          // 0..1
    public var confidence: Double          // 0..1
    public var counterVariant: CounterStrategyVariant

    public init(
        skillEstimate: Double,
        riskTolerance: Double,
        engagement: Double,
        confidence: Double,
        counterVariant: CounterStrategyVariant
    ) {
        self.skillEstimate = Self.clamp01(skillEstimate)
        self.riskTolerance = Self.clamp01(riskTolerance)
        self.engagement = Self.clamp01(engagement)
        self.confidence = Self.clamp01(confidence)
        self.counterVariant = counterVariant
    }

    public static func from(stats: AdaptiveAIStats) -> AdaptiveAIPolicy {
        // Skill proxy: how often the human makes their own contracts (long-term).
        let made = stats.contractsMadeRateLong.isInitialized ? stats.contractsMadeRateLong.value : 0.5

        // Risk proxy: how often they open (long-term).
        let open = stats.openRateLong.isInitialized ? stats.openRateLong.value : 0.5

        // Engagement proxy: inverse of abandon-mid-hand (long-term).
        let abandon = stats.abandonMidHandRateLong.isInitialized ? stats.abandonMidHandRateLong.value : 0.0
        let engage = 1.0 - abandon

        // Confidence: increase slowly with sample size.
        let c = min(1.0, Double(stats.handsPlayed) / 30.0)

        let variant = PatternCounter.chooseVariant(stats: stats, confidence: c, engagement: engage)
        return AdaptiveAIPolicy(skillEstimate: made, riskTolerance: open, engagement: engage, confidence: c, counterVariant: variant)
    }

    public func apply(to base: AIConfig) -> AIConfig {
        var cfg = base

        // Confidence-gated: avoid changing behavior too early.
        guard confidence >= 0.25 else { return cfg }

        // Only ramp when engagement is reasonable (avoid “punishing” casual users).
        let ramp = clamp01(0.65 * confidence + 0.35 * engagement)

        // Skill-driven aggression: stronger players get tougher opponents (ramp uses confidence + engagement).
        let effectiveSkill = clamp01(skillEstimate * ramp * 0.92)
        if effectiveSkill >= 0.82, confidence >= 0.42 {
            cfg.aggression = .veryAggressive
        } else if effectiveSkill >= 0.66, confidence >= 0.32 {
            cfg.aggression = .aggressive
        } else {
            cfg.aggression = base.aggression
        }

        // Pattern→counter strategy variant selection (bounded; used as a secondary influence).
        switch counterVariant {
        case .baseline:
            cfg.adaptiveDefensePlayBonus = 0
        case .conservativeDefense:
            cfg.aggression = .normal
            cfg.adaptiveDefensePlayBonus = -5
        case .voidProbingDefense:
            if cfg.aggression == .normal { cfg.aggression = .aggressive }
            cfg.adaptiveDefensePlayBonus = 6
        case .trumpHoldDefense:
            if cfg.aggression == .normal { cfg.aggression = .aggressive }
            cfg.adaptiveDefensePlayBonus = 8
        case .aggressiveTrumpPull:
            if cfg.aggression == .normal { cfg.aggression = .aggressive }
            cfg.adaptiveDefensePlayBonus = 5
        }

        // Ensure heuristic strategy stays enabled (this is our “smart play” layer).
        cfg.useTipsHeuristics = true
        cfg.playAggression = AIConfig.defaultPlayAggression(forBidAggression: cfg.aggression)

        return cfg
    }

    private static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
    private func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
}

