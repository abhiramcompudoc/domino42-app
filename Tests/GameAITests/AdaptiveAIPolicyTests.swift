import XCTest
@testable import GameAI
@testable import GameCore

final class AdaptiveAIPolicyTests: XCTestCase {
    func testPolicyIsConfidenceGated() {
        var stats = AdaptiveAIStats()
        stats.handsPlayed = 0
        stats.contractsMadeRateLong.update(sample: 1.0)

        let base = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .normal)
        let policy = AdaptiveAIPolicy.from(stats: stats)
        let adjusted = policy.apply(to: base)

        XCTAssertEqual(adjusted.aggression, .normal, "Policy should not ramp with low confidence.")
    }

    func testPolicyRampsAggressionForHighSkillAndConfidence() {
        var stats = AdaptiveAIStats()
        stats.handsPlayed = 60
        stats.contractsMadeRateLong.update(sample: 0.9)
        stats.openRateLong.update(sample: 0.8)
        stats.abandonMidHandRateLong.update(sample: 0.0)

        let base = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .normal)
        let policy = AdaptiveAIPolicy.from(stats: stats)
        let adjusted = policy.apply(to: base)

        XCTAssertNotEqual(adjusted.aggression, .normal)
        XCTAssertTrue(adjusted.useTipsHeuristics)
    }

    func testPolicyMapsCounterVariantToDefensePlayBonus() {
        let base = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .normal)
        let voidPolicy = AdaptiveAIPolicy(
            skillEstimate: 0.5,
            riskTolerance: 0.5,
            engagement: 0.9,
            confidence: 0.5,
            counterVariant: .voidProbingDefense
        )
        XCTAssertEqual(voidPolicy.apply(to: base).adaptiveDefensePlayBonus, 6)

        let holdPolicy = AdaptiveAIPolicy(
            skillEstimate: 0.5,
            riskTolerance: 0.5,
            engagement: 0.9,
            confidence: 0.5,
            counterVariant: .trumpHoldDefense
        )
        XCTAssertEqual(holdPolicy.apply(to: base).adaptiveDefensePlayBonus, 8)

        let conservative = AdaptiveAIPolicy(
            skillEstimate: 0.5,
            riskTolerance: 0.5,
            engagement: 0.9,
            confidence: 0.5,
            counterVariant: .conservativeDefense
        )
        XCTAssertEqual(conservative.apply(to: base).adaptiveDefensePlayBonus, -5)
    }
}

