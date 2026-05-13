import XCTest
@testable import GameAI
@testable import GameCore

final class PartnerLadderBiddingTests: XCTestCase {
    /// Partner (South) holds 30; North should ladder to **31**, not skip to 32, when the old EV rule would prefer 32.
    func testPartnerNumericRaise_prefers31AfterPartner30() {
        let ai = GameAI()
        var rules = Ruleset()
        rules.allowSevens = false
        rules.allowSplash = false
        rules.allowLow = false
        var state = GameState(rules: rules, seed: 303, dealer: .north)
        state.phase = .bidding(
            current: .north,
            highest: BidState(bidder: .south, contract: .points(30))
        )
        state.hands[.north] = [
            Domino(6, 6), Domino(6, 5), Domino(6, 4),
            Domino(5, 5), Domino(0, 5), Domino(3, 2), Domino(1, 0),
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .veryAggressive)
        let bid = ai.chooseBid(state: state, seat: .north, config: cfg)
        guard case .points(let v) = bid else {
            return XCTFail("Expected numeric raise over partner 30, got \(bid)")
        }
        XCTAssertEqual(v, 31, "Partner ladder: raise one rung at a time unless strict support gates pass.")
    }

    /// Opponent high bid: partner ladder does **not** apply — same hand may still use the legacy min-vs-EV rule (often 31).
    func testOpponentNumericRaise_doesNotForcePartnerLadder() {
        let ai = GameAI()
        var rules = Ruleset()
        rules.allowSevens = false
        rules.allowSplash = false
        rules.allowLow = false
        var state = GameState(rules: rules, seed: 303, dealer: .north)
        state.phase = .bidding(
            current: .east,
            highest: BidState(bidder: .south, contract: .points(30))
        )
        state.hands[.east] = [
            Domino(6, 6), Domino(6, 5), Domino(6, 4),
            Domino(5, 5), Domino(0, 5), Domino(3, 2), Domino(1, 0),
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .veryAggressive)
        let bid = ai.chooseBid(state: state, seat: .east, config: cfg)
        guard case .points(let v) = bid else {
            return XCTFail("Expected numeric raise, got \(bid)")
        }
        XCTAssertGreaterThanOrEqual(v, 31)
    }

    /// With a very strong fit, partner may still raise more than one rung (all support gates satisfied).
    func testPartnerNumericRaise_canSkipRungsWhenHandClearsSupportGates() {
        let ai = GameAI()
        var rules = Ruleset()
        rules.allowSevens = false
        rules.allowSplash = false
        rules.allowLow = false
        var state = GameState(rules: rules, seed: 42, dealer: .north)
        state.phase = .bidding(
            current: .north,
            highest: BidState(bidder: .south, contract: .points(30))
        )
        // Seven sixes + companion count — long trump, high strength, ceilings allow 33+.
        state.hands[.north] = [
            Domino(6, 6), Domino(6, 5), Domino(6, 4), Domino(6, 3), Domino(6, 2), Domino(6, 1), Domino(5, 4),
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .veryAggressive)
        let bid = ai.chooseBid(state: state, seat: .north, config: cfg)
        guard case .points(let v) = bid else {
            return XCTFail("Expected numeric raise, got \(bid)")
        }
        XCTAssertGreaterThanOrEqual(v, 32, "Monster fit should still be allowed to skip rungs over partner 30.")
    }

    /// When partner has already shown **31**, any numeric raise must be **≥ 32** (never an illegal “31 over 31”).
    func testPartnerNumericRaise_afterPartner31_isAtLeast32() {
        let ai = GameAI()
        var rules = Ruleset()
        rules.allowSevens = false
        rules.allowSplash = false
        rules.allowLow = false
        var state = GameState(rules: rules, seed: 42, dealer: .north)
        state.phase = .bidding(
            current: .north,
            highest: BidState(bidder: .south, contract: .points(31))
        )
        state.hands[.north] = [
            Domino(6, 6), Domino(6, 5), Domino(6, 4), Domino(6, 3), Domino(6, 2), Domino(6, 1), Domino(5, 4),
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .veryAggressive)
        let bid = ai.chooseBid(state: state, seat: .north, config: cfg)
        guard case .points(let v) = bid else {
            return XCTFail("Expected numeric raise over partner 31, got \(bid)")
        }
        XCTAssertGreaterThanOrEqual(v, 32)
    }
}
