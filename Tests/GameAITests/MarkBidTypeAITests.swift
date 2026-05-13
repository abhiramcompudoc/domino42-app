import XCTest
@testable import GameAI
@testable import GameCore

final class MarkBidTypeAITests: XCTestCase {
    func testChooseMarkBidType_alwaysLegalWhenAllMarkTypesAllowed() {
        let ai = GameAI()
        var rules = Ruleset(goal: .marks(target: 7))
        rules.allowLow = true
        rules.allowSevens = true
        rules.allowNello = true
        var state = GameState(rules: rules, seed: 42, dealer: .north)
        state.phase = .selectingMarkBidType(by: .east, marks: 1)
        state.hands[.east] = [
            Domino(6, 6), Domino(6, 5), Domino(6, 4),
            Domino(5, 5), Domino(0, 5), Domino(3, 2), Domino(1, 0),
        ].map(\.normalized)

        let engine = GameEngine()
        let legal = engine.legalMarkBidTypes(state: state, seat: .east, marks: 1)
        XCTAssertTrue(legal.count >= 2)
        let choice = ai.chooseMarkBidType(state: state, seat: .east, marks: 1, config: .init())
        XCTAssertTrue(
            legal.contains(choice),
            "chooseMarkBidType must stay inside legalMarkBidTypes; got \(choice) legal=\(legal)"
        )
    }

    func testChooseMarkBidType_highOnlyMenu() {
        let ai = GameAI()
        var rules = Ruleset(goal: .marks(target: 7))
        rules.allowLow = false
        rules.allowSevens = false
        rules.allowNello = false
        var state = GameState(rules: rules, seed: 1, dealer: .north)
        state.phase = .selectingMarkBidType(by: .south, marks: 2)
        state.hands[.south] = DominoFactory.doubleSix()

        let legal = GameEngine().legalMarkBidTypes(state: state, seat: .south, marks: 2)
        XCTAssertEqual(legal, [.high])
        XCTAssertEqual(ai.chooseMarkBidType(state: state, seat: .south, marks: 2, config: .init()), .high)
    }
}
