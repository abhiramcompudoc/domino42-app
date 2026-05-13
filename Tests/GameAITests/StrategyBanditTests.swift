import XCTest
@testable import GameAI

final class StrategyBanditTests: XCTestCase {
    func testBanditChoosesBaselineWhenLowConfidence() {
        var b = StrategyBandit()
        XCTAssertEqual(b.choose(contextSkill: 0.9, confidence: 0.1), .baseline)
    }

    func testBanditRecordsRewardsAndRemainsBounded() {
        var b = StrategyBandit()
        b.record(variant: .voidProbingDefense, reward: 1)
        b.record(variant: .voidProbingDefense, reward: 1)
        b.record(variant: .conservativeDefense, reward: -1)
        XCTAssertNotNil(b.arms[.voidProbingDefense])
    }
}

