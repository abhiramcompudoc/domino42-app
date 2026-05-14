import XCTest
@testable import GameAI
@testable import GameCore

final class TraceFeatureExporterTests: XCTestCase {
    func testBiddingRows_RecordsHumanBidsDuringReplay() throws {
        let engine = GameEngine()
        var state = GameState(rules: .texas42IntersectionDefault, seed: 42, dealer: .north)
        let initial = GameSnapshot(state: state)
        var actions: [GameAction] = [.newHand]

        try engine.reduce(state: &state, action: .newHand)

        if case .bidding(let current, _) = state.phase {
            let legal = engine.legalBids(state: state, seat: current, hideRareBids: false)
            XCTAssertFalse(legal.isEmpty)
            let pick = legal[0]
            actions.append(.bid(seat: current, contract: pick))
            try engine.reduce(state: &state, action: .bid(seat: current, contract: pick))
        }

        let trace = GameTrace(initial: initial, actions: actions)
        let rows = try TraceFeatureExporter.biddingRows(from: trace, engine: engine)
        XCTAssertEqual(rows.count, 1)
    }
}
