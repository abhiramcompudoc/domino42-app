import XCTest
@testable import GameAI
@testable import GameCore

final class AIBidCapTests: XCTestCase {
    func testChooseBid_DoesNotRaiseTo31Over30WithDoubleOnlyTrump() {
        let ai = GameAI()
        var rules = Ruleset()
        rules.allowSevens = false
        rules.allowSplash = false
        rules.allowLow = false
        var state = GameState(rules: rules, seed: 1778597498, dealer: .north)
        state.phase = .bidding(
            current: .east,
            highest: BidState(bidder: .south, contract: .points(30))
        )
        state.hands[.east] = [
            Domino(6, 6), Domino(5, 5), Domino(4, 4), Domino(3, 3), Domino(2, 2), Domino(1, 1), Domino(0, 0),
        ].map { $0.normalized }

        let ev = BidEvaluator(hand: state.hands[.east]!)
        XCTAssertEqual(ev.likelyTrumpSuit().trumpLength, 1)
        XCTAssertTrue(ev.likelyTrumpSuit().hasDouble)

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .veryAggressive)
        let bid = ai.chooseBid(state: state, seat: .east, config: cfg)
        if case .points(let v) = bid {
            XCTAssertLessThanOrEqual(v, 30)
        } else {
            XCTAssertNotEqual(bid, .points(31))
        }
    }

    func testChooseBid_CanRaiseTo31Over30WithThreeTrumpsIncludingDouble() {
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
        if case .points(let v) = bid {
            XCTAssertGreaterThanOrEqual(v, 31)
        } else {
            XCTFail("Expected a raise with strong sixes shape, got \(bid)")
        }
    }

    func testChooseTrump_WhenSixIsOnlyDoublePrefersLongerSuit() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 404, dealer: .north)
        state.phase = .selectingTrump(by: .east, contract: .points(31))
        state.hands[.east] = [
            Domino(6, 6),
            Domino(5, 4), Domino(5, 3),
            Domino(4, 3), Domino(4, 2),
            Domino(3, 1), Domino(2, 0),
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .normal)
        let trump = ai.chooseTrump(state: state, seat: .east, contract: .points(31), config: cfg)
        XCTAssertNotEqual(trump, .suit(.six))
    }

    func testChoosePointsBid_DoesNotOpen41AtModerateStrength() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 123, dealer: .north)
        // Set bidding phase with no prior high bid; it's east's turn.
        state.phase = .bidding(current: .east, highest: .init())

        // Construct a moderate hand: some pips and a double, but not huge control.
        state.hands[.east] = [
            Domino(6, 6), Domino(6, 1), Domino(5, 0), Domino(4, 2), Domino(3, 1), Domino(2, 0), Domino(1, 0)
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .normal)
        let bid = ai.chooseBid(state: state, seat: .east, config: cfg)
        XCTAssertNotEqual(bid, .points(41))
    }

    func testChoosePointsBid_DoesNotOpen33PlusWithoutDoubleInLikelyTrumpSuit() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 456, dealer: .north)
        state.phase = .bidding(current: .east, highest: .init())

        // Many 5s, but notably *no* 5-5.
        state.hands[.east] = [
            Domino(5, 6), Domino(5, 4), Domino(5, 3), Domino(5, 2), Domino(5, 1),
            Domino(6, 6), Domino(0, 0)
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .veryAggressive)
        let bid = ai.chooseBid(state: state, seat: .east, config: cfg)
        if case .points(let v) = bid {
            XCTAssertLessThanOrEqual(v, 32)
        } else {
            // Passing is always acceptable here; we're only preventing dumb 33+ openings.
            XCTAssertEqual(bid, .pass)
        }
    }

    func testChooseBid_PassesRatherThanMinimumRaiseAboveHandCeiling() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 999, dealer: .north)
        // East must respond; high bid is 36. Hand has length in sixes but *no* count tiles, so the
        // conservative numeric ceiling stays low — no viable raise — and strength stays below the marks jump.
        state.phase = .bidding(
            current: .east,
            highest: BidState(bidder: .south, contract: .points(36))
        )
        state.hands[.east] = [
            Domino(4, 4), Domino(6, 5), Domino(6, 3), Domino(6, 2), Domino(6, 1), Domino(6, 0), Domino(5, 4)
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .normal)
        let bid = ai.chooseBid(state: state, seat: .east, config: cfg)
        XCTAssertEqual(bid, .pass)
    }

    func testChooseTrump_PrefersThreePlusSuitOverTwoSuitEvenIfTwoSuitHasCount() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 101, dealer: .north)
        state.phase = .selectingTrump(by: .east, contract: .points(30))

        // Make 3s a real 3+ suit, while 5s is only length 2 but contains a count tile (5-0).
        state.hands[.east] = [
            Domino(3, 6), Domino(3, 1), Domino(3, 0), // three 3-suit tiles (no 5 on either end)
            Domino(5, 0), Domino(5, 2), // two 5-suit tiles, includes a 5-count
            Domino(6, 6), Domino(1, 1),
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .normal)
        let trump = ai.chooseTrump(state: state, seat: .east, contract: .points(30), config: cfg)
        XCTAssertEqual(trump, .suit(.three))
    }

    func testChooseBid_DoesNotOpen32WhenLikelyTrumpLengthIsTwo() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 202, dealer: .north)
        state.phase = .bidding(current: .east, highest: .init())

        // Likely trump suit is 6 (contains count tile 6-4) but only two 6-suit tiles.
        state.hands[.east] = [
            Domino(6, 4), Domino(6, 1), // two trumps if 6 is called
            Domino(5, 5), Domino(0, 5), // lots of count, but not trump length
            Domino(3, 3), Domino(2, 2), Domino(1, 0),
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .veryAggressive)
        let bid = ai.chooseBid(state: state, seat: .east, config: cfg)
        if case .points(let v) = bid {
            XCTAssertLessThanOrEqual(v, 31)
        } else {
            // pass is acceptable; the key is “no dumb 32+ open”
            XCTAssertEqual(bid, .pass)
        }
    }

    /// Three tiles in likely trump but **no** double in that suit, <2 doubles in hand — do not open 31 (prefer 30 or pass).
    func testChooseBid_DoesNotOpen31OnFreshAuctionWithThinTrumpAndNoDoubleInSuit() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 1778688009, dealer: .north)
        state.phase = .bidding(current: .east, highest: .init())
        // Three sixes without 6-6; one other double; avoid count tiles (no 6-4 / 5-5 / 5-0 / 4-1 / 3-2 / 6-0).
        state.hands[.east] = [
            Domino(6, 5), Domino(6, 3), Domino(6, 2),
            Domino(1, 1), Domino(0, 1), Domino(2, 4), Domino(3, 5),
        ].map { $0.normalized }

        let hand = state.hands[.east]!
        let ev = BidEvaluator(hand: hand)
        XCTAssertEqual(ev.likelyTrumpSuit().trumpLength, 3)
        XCTAssertFalse(ev.likelyTrumpSuit().hasDouble)
        XCTAssertEqual(hand.filter(\.isDouble).count, 1)
        XCTAssertLessThan(ev.estimateMakeProbability(bidValue: 31), 0.62)

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .veryAggressive)
        let bid = ai.chooseBid(state: state, seat: .east, config: cfg)
        if case .points(let v) = bid {
            XCTAssertLessThanOrEqual(v, 30)
        } else {
            XCTAssertEqual(bid, .pass)
        }
    }

    /// Own the trump double with 3+ length — opening 31+ remains available on a fresh auction.
    func testChooseBid_CanOpen31OrHigherOnFreshAuctionWithTrumpDoubleAndLength() {
        let ai = GameAI()
        var state = GameState(rules: Ruleset(), seed: 501, dealer: .north)
        state.phase = .bidding(current: .east, highest: .init())
        state.hands[.east] = [
            Domino(6, 6), Domino(6, 5), Domino(6, 4),
            Domino(5, 2), Domino(4, 1), Domino(3, 0), Domino(1, 0),
        ].map { $0.normalized }

        let cfg = AIConfig(difficulty: .normal, hideRareBids: false, neverBids: false, aggression: .veryAggressive)
        let bid = ai.chooseBid(state: state, seat: .east, config: cfg)
        guard case .points(let v) = bid else {
            XCTFail("Expected a numeric open with strong sixes + double, got \(bid)")
            return
        }
        XCTAssertGreaterThanOrEqual(v, 31)
    }
}

