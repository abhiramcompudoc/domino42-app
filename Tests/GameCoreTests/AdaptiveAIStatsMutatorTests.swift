import XCTest
@testable import GameCore

final class AdaptiveAIStatsMutatorTests: XCTestCase {
    func testApply_BidAndIllegalAndSession_AffectsAggregatesDeterministically() {
        var stats = AdaptiveAIStats()

        AdaptiveAIStatsMutator.apply(.humanBid(opened: true, bidValue: 33), to: &stats)
        AdaptiveAIStatsMutator.apply(.humanIllegalAttempt, to: &stats)
        AdaptiveAIStatsMutator.apply(.sessionEnded(seconds: 12, abandonedMidHand: true), to: &stats)

        // Sanity: EMAs should be initialized and within expected bounds.
        XCTAssertTrue(stats.openRateShort.isInitialized)
        XCTAssertTrue(stats.avgOpenBidShort.isInitialized)
        XCTAssertTrue(stats.illegalAttemptRateShort.isInitialized)
        XCTAssertTrue(stats.abandonMidHandRateShort.isInitialized)
        XCTAssertTrue(stats.avgSessionSecondsShort.isInitialized)

        XCTAssertEqual(stats.avgOpenBidShort.value, 33, accuracy: 0.0001)
        XCTAssertEqual(stats.avgSessionSecondsShort.value, 12, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(stats.openRateShort.value, 0)
        XCTAssertLessThanOrEqual(stats.openRateShort.value, 1)
    }

    func testJumpAuctionSignals_UpdateJumpEMA() {
        var stats = AdaptiveAIStats()
        AdaptiveAIStatsMutator.apply(.humanAggressiveAuctionSignal, to: &stats)
        XCTAssertTrue(stats.jumpBidRateShort.isInitialized)
        XCTAssertGreaterThan(stats.jumpBidRateShort.value, 0.9)

        AdaptiveAIStatsMutator.apply(.humanMildPointsAuction, to: &stats)
        XCTAssertLessThan(stats.jumpBidRateShort.value, 0.9)
    }
}

