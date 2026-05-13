import XCTest
@testable import GameCore

final class AdaptiveAISoakTests: XCTestCase {
    func testAdaptiveStats_NoRunawayGrowth_OverManyEvents() {
        var stats = AdaptiveAIStats()

        for i in 0..<5000 {
            AdaptiveAIStatsMutator.apply(.humanBid(opened: (i % 3) == 0, bidValue: (i % 5) == 0 ? 33 : nil), to: &stats)
            if (i % 17) == 0 { AdaptiveAIStatsMutator.apply(.humanIllegalAttempt, to: &stats) }
            if (i % 23) == 0 { AdaptiveAIStatsMutator.apply(.humanBidderHandResolved(made: (i % 2) == 0), to: &stats) }
            if (i % 29) == 0 { AdaptiveAIStatsMutator.apply(.sessionEnded(seconds: Double(i % 60), abandonedMidHand: (i % 7) == 0), to: &stats) }
        }

        XCTAssertLessThan(stats.handsPlayed, 5000)
        XCTAssertTrue(stats.openRateLong.value >= 0 && stats.openRateLong.value <= 1)
        XCTAssertTrue(stats.illegalAttemptRateLong.value >= 0 && stats.illegalAttemptRateLong.value <= 1)
    }
}

