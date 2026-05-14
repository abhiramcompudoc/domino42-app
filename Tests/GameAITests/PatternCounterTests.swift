import XCTest
@testable import GameAI
@testable import GameCore

final class PatternCounterTests: XCTestCase {
    func testChooseVariant_IsGatedByConfidenceAndEngagement() {
        let stats = AdaptiveAIStats()
        let v = PatternCounter.chooseVariant(stats: stats, confidence: 0.1, engagement: 1.0)
        XCTAssertEqual(v, .baseline)
    }

    func testJumpHeavyAuctionStyle_SelectsAggressiveTrumpPull() {
        var stats = AdaptiveAIStats()
        stats.handsPlayed = 40
        stats.contractsMadeRateLong.update(sample: 0.62)
        stats.openRateLong.update(sample: 0.62)
        stats.jumpBidRateLong.update(sample: 0.58)
        stats.abandonMidHandRateLong.update(sample: 0.0)
        stats.illegalAttemptRateLong.update(sample: 0.0)
        let v = PatternCounter.chooseVariant(stats: stats, confidence: 0.5, engagement: 0.9)
        XCTAssertEqual(v, .aggressiveTrumpPull)
    }
}

