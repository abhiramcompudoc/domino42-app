import XCTest
@testable import GameAI
@testable import GameCore

final class AdaptiveDefenderEventTests: XCTestCase {
    func testHumanDefenderHandResolved_updatesDefenderEMA() {
        var stats = AdaptiveAIStats()
        AdaptiveAIStatsMutator.apply(.humanDefenderHandResolved(stoppedContract: true), to: &stats)
        XCTAssertTrue(stats.defenderStopRateLong.isInitialized)
        XCTAssertGreaterThan(stats.defenderStopRateLong.value, 0.9)
    }
}
