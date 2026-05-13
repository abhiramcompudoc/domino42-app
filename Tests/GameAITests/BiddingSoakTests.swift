import XCTest
@testable import GameAI
@testable import GameCore

final class BiddingSoakTests: XCTestCase {
    func testBiddingDistribution_IsReasonableOverManyRandomHands() throws {
        let engine = GameEngine()
        let ai = GameAI()
        let rules = Ruleset()

        var totalOpens = 0
        var totalBidValue = 0
        var highOpens = 0 // 39–41

        for seed in 0..<500 {
            var state = GameState(rules: rules, seed: UInt64(seed), dealer: .north)
            try engine.reduce(state: &state, action: .newHand)
            state.phase = .bidding(current: .east, highest: .init())

            let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .normal)
            let bid = ai.chooseBid(state: state, seat: .east, config: cfg)

            if case .points(let v) = bid {
                totalOpens += 1
                totalBidValue += v
                if v >= 39 { highOpens += 1 }
            }
        }

        if totalOpens > 0 {
            let avg = Double(totalBidValue) / Double(totalOpens)
            XCTAssertLessThan(avg, 34.5, "Average opening bid too high: \(avg)")
        }
        XCTAssertLessThan(highOpens, 25, "39–41 openings should be rare; got \(highOpens)/500")
    }
}

