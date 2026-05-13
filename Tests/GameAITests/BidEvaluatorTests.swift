import XCTest
@testable import GameAI
@testable import GameCore

final class BidEvaluatorTests: XCTestCase {
    func testEstimateMaxReasonablePointsBid_CapsAt30WhenLikelyTrumpIsDoubleOnly() {
        // All doubles: each suit length 1; sixes should win `bestSuit` on score but still have trumpLength 1.
        let hand: [Domino] = [
            Domino(6, 6), Domino(5, 5), Domino(4, 4), Domino(3, 3), Domino(2, 2), Domino(1, 1), Domino(0, 0),
        ].map { $0.normalized }

        let e = BidEvaluator(hand: hand)
        XCTAssertEqual(e.likelyTrumpSuit().trumpLength, 1)
        XCTAssertTrue(e.likelyTrumpSuit().hasDouble)
        XCTAssertLessThanOrEqual(e.estimateMaxReasonablePointsBid(), 30)
    }

    func testEstimateMakeProbability_LowerForDoubleOnlyTrumpThanThreePlusTrump() {
        let thin: [Domino] = [
            Domino(6, 6), Domino(5, 5), Domino(4, 4), Domino(3, 3), Domino(2, 2), Domino(1, 1), Domino(0, 0),
        ].map { $0.normalized }
        let strong: [Domino] = [
            Domino(6, 6), Domino(6, 4), Domino(6, 1),
            Domino(5, 5), Domino(0, 5),
            Domino(3, 2), Domino(1, 0),
        ].map { $0.normalized }

        let eThin = BidEvaluator(hand: thin)
        let eStrong = BidEvaluator(hand: strong)
        XCTAssertLessThan(eThin.estimateMakeProbability(bidValue: 31), eStrong.estimateMakeProbability(bidValue: 31))
    }

    func testMakeProbabilityIsMonotonicDecreasingWithHigherBid() {
        let hand: [Domino] = [
            Domino(6, 6), Domino(6, 4), Domino(6, 1),
            Domino(5, 5), Domino(0, 5),
            Domino(3, 2), Domino(1, 0),
        ].map { $0.normalized }

        let e = BidEvaluator(hand: hand)
        let p30 = e.estimateMakeProbability(bidValue: 30)
        let p34 = e.estimateMakeProbability(bidValue: 34)
        let p38 = e.estimateMakeProbability(bidValue: 38)
        XCTAssertGreaterThanOrEqual(p30, p34)
        XCTAssertGreaterThanOrEqual(p34, p38)
    }

    func testEstimateMaxReasonablePointsBid_IsConservativeWhenTrumpLengthIsTwo() {
        let hand: [Domino] = [
            Domino(6, 4), Domino(6, 1), // only two 6-suit
            Domino(5, 5), Domino(0, 5),
            Domino(3, 3), Domino(2, 2), Domino(1, 0),
        ].map { $0.normalized }

        let e = BidEvaluator(hand: hand)
        XCTAssertLessThanOrEqual(e.estimateMaxReasonablePointsBid(), 31)
    }

    func testNoTrumpMetrics_LongSuitAndControlScore() {
        let hand: [Domino] = [
            Domino(4, 2), Domino(4, 3), Domino(4, 5), Domino(4, 6), Domino(4, 4),
            Domino(0, 1), Domino(1, 2),
        ].map { $0.normalized }
        let e = BidEvaluator(hand: hand)
        let m = e.noTrumpMetrics()
        XCTAssertGreaterThanOrEqual(m.longestSuitLen, 5)
        XCTAssertGreaterThanOrEqual(m.controlScore, 80)
        XCTAssertGreaterThanOrEqual(e.estimateMaxReasonablePointsBidNoTrump(), 32)
    }

    func testNoTrumpMakeProbability_DecreasesWithHigherBid() {
        let hand: [Domino] = [
            Domino(5, 0), Domino(5, 1), Domino(5, 2), Domino(5, 3), Domino(5, 4), Domino(5, 5), Domino(0, 1),
        ].map { $0.normalized }
        let e = BidEvaluator(hand: hand)
        let p30 = e.estimateMakeProbabilityNoTrump(bidValue: 30)
        let p36 = e.estimateMakeProbabilityNoTrump(bidValue: 36)
        XCTAssertGreaterThanOrEqual(p30, p36)
    }
}

