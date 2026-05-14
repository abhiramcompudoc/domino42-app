import XCTest
@testable import GameAI
@testable import GameCore

final class ShallowRolloutTeacherTests: XCTestCase {
    func testAverageTrickWinScore_ReturnsBoundedValue() throws {
        let engine = GameEngine()
        var state = GameState(rules: .texas42IntersectionDefault, seed: 99, dealer: .north)
        try engine.reduce(state: &state, action: .newHand)

        var safety = 0
        while safety < 200 {
            safety += 1
            switch state.phase {
            case .bidding(let current, _):
                let legal = engine.legalBids(state: state, seat: current, hideRareBids: false)
                XCTAssertFalse(legal.isEmpty)
                try engine.reduce(state: &state, action: .bid(seat: current, contract: legal[0]))
            case .selectingMarkBidType(let by, let marks):
                let legal = engine.legalMarkBidTypes(state: state, seat: by, marks: marks)
                try engine.reduce(state: &state, action: .selectMarkBidType(seat: by, type: legal[0]))
            case .selectingTrump(let by, _):
                let legal = engine.legalTrumpChoices(state: state, seat: by)
                try engine.reduce(state: &state, action: .selectTrump(seat: by, trump: legal[0]))
            case .selectingDoubles(let by, _):
                let legal = engine.legalDoublesHandles(state: state, seat: by)
                try engine.reduce(state: &state, action: .selectDoubles(seat: by, handle: legal[0]))
            case .selectingNelloDoubles(let by):
                try engine.reduce(state: &state, action: .selectNelloDoubles(seat: by, mode: .ownSuitLow))
            case .playing:
                break
            default:
                XCTFail("unexpected phase \(state.phase)")
                return
            }
            if case .playing = state.phase { break }
        }

        guard case .playing(_, let current, _, _, _) = state.phase else {
            return XCTFail("expected playing phase")
        }
        let seat = current
        let hand = state.hands[seat] ?? []
        XCTAssertFalse(hand.isEmpty)
        let domino = hand[0]
        let score = try ShallowRolloutTeacher.averageTrickWinScore(
            state: state,
            seat: seat,
            domino: domino,
            samples: 4,
            engine: GameEngine()
        )
        XCTAssertGreaterThanOrEqual(score, 0)
        XCTAssertLessThanOrEqual(score, 1)
    }
}
