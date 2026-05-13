import XCTest
@testable import GameAI
@testable import GameCore

final class PatternCounterTests: XCTestCase {
    func testChooseVariant_IsGatedByConfidenceAndEngagement() {
        let stats = AdaptiveAIStats()
        let v = PatternCounter.chooseVariant(stats: stats, confidence: 0.1, engagement: 1.0)
        XCTAssertEqual(v, .baseline)
    }
}

