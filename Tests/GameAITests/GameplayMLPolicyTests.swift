import XCTest
@testable import GameAI
@testable import GameCore

final class GameplayMLPolicyTests: XCTestCase {
    func testStubPolicy_IsDeterministicSmallBonus() {
        let policy = StubLearnedGameplayPolicy(seed: 7)
        var state = GameState(rules: .texas42IntersectionDefault, seed: 1, dealer: .north)
        let b = policy.playTieBreakBonus(state: state, seat: .south, domino: Domino(6, 6))
        XCTAssertGreaterThanOrEqual(b, -0.2)
        XCTAssertLessThanOrEqual(b, 0.2)
    }

    func testNullPolicy_IsZero() {
        let policy = NullGameplayPolicy()
        var state = GameState(rules: .texas42IntersectionDefault, seed: 1, dealer: .north)
        XCTAssertEqual(policy.playTieBreakBonus(state: state, seat: .south, domino: Domino(0, 0)), 0)
    }
}
