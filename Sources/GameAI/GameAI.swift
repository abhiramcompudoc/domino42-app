import Foundation
import GameCore

public struct AIConfig: Sendable, Codable, Equatable {
    public enum Difficulty: String, Sendable, Codable, Equatable, CaseIterable {
        case easy
        case normal
    }
    
    public enum Aggression: String, Sendable, Codable, Equatable, CaseIterable {
        case normal
        case aggressive
        case veryAggressive
        
        var bidBias: Int {
            switch self {
            case .normal: 0
            case .aggressive: 6
            case .veryAggressive: 12
            }
        }
        
        var specialBias: Int {
            switch self {
            case .normal: 0
            case .aggressive: 3
            case .veryAggressive: 6
            }
        }
    }

    public var difficulty: Difficulty
    /// When true, AI uses the same trimmed bid menu as “Hide rare bids” for humans.
    public var hideRareBids: Bool
    /// When true, AI opponents always pass during bidding.
    public var neverBids: Bool
    /// How willing the AI is to enter / raise auctions.
    public var aggression: Aggression
    /// Play-phase heuristics (slough, trump-in, count). Defaults to `aggression` when omitted.
    public var playAggression: Aggression
    /// When true, AI applies “tips & tricks” strategy heuristics (walker leads, count donation, etc.).
    public var useTipsHeuristics: Bool
    /// When true, AI uses slightly tighter numeric ceilings (club-style).
    public var conservativeBidding: Bool

    /// When true, AI caps fresh numeric opens at 31 until an opponent enters the auction.
    public var learnerOpeningBidCap31: Bool

    /// Extra score added when **defending** in `choosePlay` tips heuristics (from adaptive pattern counter).
    public var adaptiveDefensePlayBonus: Int

    private enum CodingKeys: String, CodingKey {
        case difficulty
        case hideRareBids
        case neverBids
        case aggression
        case playAggression
        case useTipsHeuristics
        case conservativeBidding
        case learnerOpeningBidCap31
        case adaptiveDefensePlayBonus
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        difficulty = try c.decode(Difficulty.self, forKey: .difficulty)
        hideRareBids = try c.decodeIfPresent(Bool.self, forKey: .hideRareBids) ?? false
        neverBids = try c.decodeIfPresent(Bool.self, forKey: .neverBids) ?? false
        aggression = try c.decode(Aggression.self, forKey: .aggression)
        playAggression = try c.decodeIfPresent(Aggression.self, forKey: .playAggression)
            ?? Self.defaultPlayAggression(forBidAggression: aggression)
        useTipsHeuristics = try c.decodeIfPresent(Bool.self, forKey: .useTipsHeuristics) ?? true
        conservativeBidding = try c.decodeIfPresent(Bool.self, forKey: .conservativeBidding) ?? false
        learnerOpeningBidCap31 = try c.decodeIfPresent(Bool.self, forKey: .learnerOpeningBidCap31) ?? false
        adaptiveDefensePlayBonus = try c.decodeIfPresent(Int.self, forKey: .adaptiveDefensePlayBonus) ?? 0
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(difficulty, forKey: .difficulty)
        try c.encode(hideRareBids, forKey: .hideRareBids)
        try c.encode(neverBids, forKey: .neverBids)
        try c.encode(aggression, forKey: .aggression)
        try c.encode(playAggression, forKey: .playAggression)
        try c.encode(useTipsHeuristics, forKey: .useTipsHeuristics)
        try c.encode(conservativeBidding, forKey: .conservativeBidding)
        try c.encode(learnerOpeningBidCap31, forKey: .learnerOpeningBidCap31)
        try c.encode(adaptiveDefensePlayBonus, forKey: .adaptiveDefensePlayBonus)
    }

    public init(
        difficulty: Difficulty = .normal,
        hideRareBids: Bool = false,
        neverBids: Bool = false,
        aggression: Aggression = .normal,
        playAggression: Aggression? = nil,
        useTipsHeuristics: Bool = true,
        conservativeBidding: Bool = false,
        learnerOpeningBidCap31: Bool = false,
        adaptiveDefensePlayBonus: Int = 0
    ) {
        self.difficulty = difficulty
        self.hideRareBids = hideRareBids
        self.neverBids = neverBids
        self.aggression = aggression
        self.playAggression = playAggression ?? Self.defaultPlayAggression(forBidAggression: aggression)
        self.useTipsHeuristics = useTipsHeuristics
        self.conservativeBidding = conservativeBidding
        self.learnerOpeningBidCap31 = learnerOpeningBidCap31
        self.adaptiveDefensePlayBonus = adaptiveDefensePlayBonus
    }

    /// Softer play heuristics than bidding for the same menu aggression (human-paced feel).
    public static func defaultPlayAggression(forBidAggression bid: Aggression) -> Aggression {
        switch bid {
        case .veryAggressive: return .aggressive
        case .aggressive: return .normal
        case .normal: return .normal
        }
    }
}

public struct GameAI: Sendable {
    /// Optional learned play overlay (CoreML path in future). Heuristics remain primary.
    public var gameplayPolicyOverlay: (any GameplayPolicyScoring)?

    public init(gameplayPolicyOverlay: (any GameplayPolicyScoring)? = nil) {
        self.gameplayPolicyOverlay = gameplayPolicyOverlay
    }

    public func chooseBid(state: GameState, seat: Seat, config: AIConfig) -> Contract {
        let engine = GameEngine()
        let legal = engine.legalBids(state: state, seat: seat, hideRareBids: config.hideRareBids)
        if legal.isEmpty { return .pass }

        // Keep "never bids" legality-safe: forced bidder turns may disallow Pass.
        if config.neverBids {
            if legal.contains(.pass) { return .pass }
            return legal.min(by: { $0.bidRank < $1.bidRank }) ?? legal[0]
        }

        let hand = state.hands[seat] ?? []
        guard !hand.isEmpty else { return legal.contains(.pass) ? .pass : (legal.min(by: { $0.bidRank < $1.bidRank }) ?? legal[0]) }
        let evaluator = BidEvaluator(hand: hand)

        let total = hand.reduce(0) { $0 + $1.pipsTotal }
        let doubles = hand.filter(\.isDouble).count
        let countPointsInHand = hand.reduce(0) { $0 + $1.countPoints }

        var suitCounts: [Suit: Int] = [:]
        for d in hand {
            if let s = Suit(pip: max(d.a, d.b)) {
                suitCounts[s, default: 0] += 1
            }
        }
        let maxSuit = suitCounts.values.max() ?? 0

        guard case .bidding(_, let highest) = state.phase else {
            return .pass
        }

        // Strength: cap how much raw count inflates the score (otherwise two 10-counts look “unbeatable”
        // and the AI bids 39–41 it can’t make).
        let strength = biddingStrength(
            totalPips: total,
            doubles: doubles,
            maxSuit: maxSuit,
            countPointsInHand: countPointsInHand,
            bidBias: config.aggression.bidBias
        )

        // “Helping hand” convention: open at 30 to support partner when we have goodies (count/doubles)
        // but no clear 3+ suit to name — only when overall strength / make-prob agree (avoid marginal taps).
        if highest.contract == nil,
           legal.contains(.points(30)),
           maxSuit < 3,
           doubles >= 1,
           countPointsInHand >= 10,
           strength >= 88,
           evaluator.estimateMakeProbability(bidValue: 30) >= 0.50 {
            return .points(30)
        }

        let hasThreeDoubles = doubles >= 3
        let hasFourDoubles = doubles >= 4

        func bestAvailable(_ filter: (Contract) -> Bool) -> Contract? {
            legal.filter(filter).max(by: { $0.bidRank < $1.bidRank })
        }

        switch config.difficulty {
        case .easy:
            if strength < 82 { return .pass }
            if let c = choosePointsBid(
                legal: legal,
                highest: highest,
                state: state,
                seat: seat,
                hand: hand,
                evaluator: evaluator,
                strength: strength,
                config: config,
                preferWinning: false
            ) { return c }
            if strength > 88, let c = bestAvailable({ if case .marks = $0 { true } else { false } }) { return c }
            if strength > 72, legal.contains(.low) { return .low }
            return .pass
        case .normal:
            // Special contracts (common 42 heuristics).
            // Plunge is extremely rare; only take it when the current menu explicitly offers it
            // (i.e. on the mark ladder rung) and the hand is very strong.
            let makeP30 = evaluator.estimateMakeProbability(bidValue: 30)
            let numericCeiling = evaluator.estimateMaxReasonablePointsBid()
            let ntCeiling = evaluator.estimateMaxReasonablePointsBidNoTrump()
            if hasFourDoubles,
               makeP30 >= 0.78,
               strength > 110 - config.aggression.specialBias,
               numericCeiling >= 35,
               legal.contains(.plunge) { return .plunge }
            if hasThreeDoubles {
                if let bestSplash = legal.compactMap({ c -> Contract? in
                    if case .splash = c { return c }
                    return nil
                }).max(by: { $0.bidRank < $1.bidRank }) {
                    // Splash only when we’re strong enough to plausibly make it.
                    if makeP30 >= 0.73, strength > 100 - config.aggression.specialBias, numericCeiling >= 34 { return bestSplash }
                }
            }
            if legal.contains(.sevens) {
                // Sevens needs the right shape; require a tighter probability bar than points(30).
                let p = evaluator.estimateMakeProbability(bidValue: 30)
                if p >= 0.66,
                   strength > 98 - config.aggression.specialBias,
                   ntCeiling >= 31 { return .sevens }
            }

            // Win-or-pass: only bid when we have a plausible make, but tune that threshold via aggression.
            if strength > 86 - config.aggression.bidBias / 3,
               let c = choosePointsBid(
                legal: legal,
                highest: highest,
                state: state,
                seat: seat,
                hand: hand,
                evaluator: evaluator,
                strength: strength,
                config: config,
                preferWinning: true
               ) { return c }
            if strength > 104 - config.aggression.bidBias / 2,
               let c = bestAvailable({ if case .marks = $0 { true } else { false } }) {
                // Marks are high-stakes; only bid them when the evaluator likes us at points(34) too.
                let p = evaluator.estimateMakeProbability(bidValue: 34)
                if p >= 0.62 { return c }
            }
            if legal.contains(.low) {
                // Low requires shape; only allow when evaluator sees us as weak for points.
                let p = evaluator.estimateMakeProbability(bidValue: 30)
                if p <= 0.40, strength > 72 { return .low }
            }
            if legal.contains(.noTrump) {
                let ntm = evaluator.noTrumpMetrics()
                let pNT = evaluator.estimateMakeProbabilityNoTrump(bidValue: 30)
                if ntm.controlScore >= 88,
                   ntm.longestSuitLen >= 4,
                   ntm.totalCountPoints >= 12,
                   pNT >= 0.62,
                   ntCeiling >= 31,
                   strength > 108 - config.aggression.specialBias {
                    return .noTrump
                }
            }
            return .pass
        }
    }

    /// After **partner** opens or raises a numeric bid, prefer the next rung only (`31` after `30`) unless
    /// our own hand clears strict support gates (still using only this seat’s tiles + public `BidState`).
    private func partnerNumericRaiseLevel(
        pick: Int,
        minRaise: Int,
        handCeiling: Int,
        evalCeiling: Int,
        strength: Int,
        evaluator: BidEvaluator
    ) -> Int {
        guard pick > minRaise else { return minRaise }
        let combined = min(handCeiling, evalCeiling)
        let ceilingOK = combined >= minRaise + 2
        let strengthOK = strength >= 98
        let e = evaluator.likelyTrumpSuit()
        let trumpDepthOK = e.trumpLength >= 4
        let shapeOK = meetsRaiseTrumpShapeForPoints(evaluator: evaluator)
        let evOK = evaluator.expectedValue(for: pick) - evaluator.expectedValue(for: minRaise) > 0.35
        if shapeOK, ceilingOK, strengthOK, trumpDepthOK, evOK {
            return pick
        }
        return minRaise
    }

    /// At least three trump in likely suit, or two including a non-double trump (double + companion).
    private func meetsRaiseTrumpShapeForPoints(evaluator: BidEvaluator) -> Bool {
        let e = evaluator.likelyTrumpSuit()
        if e.trumpLength >= 3 { return true }
        if e.trumpLength >= 2 {
            if !e.hasDouble { return true }
            let pip = e.suit.pip
            return evaluator.hand.contains { d in (d.a == pip || d.b == pip) && !d.isDouble }
        }
        return false
    }

    /// Picks a numeric bid without always taking the maximum (41), which made every auction look identical.
    private func choosePointsBid(
        legal: [Contract],
        highest: BidState,
        state: GameState,
        seat: Seat,
        hand: [Domino],
        evaluator: BidEvaluator,
        strength: Int,
        config: AIConfig,
        preferWinning: Bool = false
    ) -> Contract? {
        let pointValues = legal.compactMap { c -> Int? in
            if case .points(let v) = c { return v }
            return nil
        }.sorted()
        guard !pointValues.isEmpty else { return nil }

        var handCeiling = conservativePointsCeiling(hand: hand)
        if config.conservativeBidding {
            let e = evaluator.likelyTrumpSuit()
            if e.trumpLength <= 2 { handCeiling = min(handCeiling, 31) }
            if e.trumpLength <= 1 { handCeiling = min(handCeiling, 30) }
        }

        var evalCeiling = evaluator.estimateMaxReasonablePointsBid()
        if evaluator.likelyTrumpSuit().trumpLength < 3 {
            evalCeiling = min(evalCeiling, evaluator.estimateMaxReasonablePointsBidNoTrump())
        }

        if let prev = highest.contract {
            switch prev {
            case .points(let pv):
                let candidates = pointValues.filter { $0 > pv }
                guard !candidates.isEmpty else { return nil }
                // Raises are *stricter* than openings: partner/opponents already showed values.
                var cap = min(handCeiling, evalCeiling)
                if !meetsRaiseTrumpShapeForPoints(evaluator: evaluator) {
                    cap = min(cap, 30)
                }
                cap = applyDoubleInTrumpCap(hand: hand, minLevelForDoubleRule: 33, cap: cap)
                cap = min(cap, strengthTierCap(strength: strength, raise: true))
                let viable = candidates.filter { $0 <= cap }
                guard !viable.isEmpty else { return nil }
                let pick = viable.max(by: { evaluator.expectedValue(for: $0) < evaluator.expectedValue(for: $1) })!
                let minRaise = viable.min()!
                if highest.bidder == seat.partner {
                    let level = partnerNumericRaiseLevel(
                        pick: pick,
                        minRaise: minRaise,
                        handCeiling: handCeiling,
                        evalCeiling: evalCeiling,
                        strength: strength,
                        evaluator: evaluator
                    )
                    return .points(level)
                }
                if preferWinning {
                    return .points(pick)
                }
                if evaluator.expectedValue(for: pick) - evaluator.expectedValue(for: minRaise) > 0.35 {
                    return .points(pick)
                }
                return .points(minRaise)
            case .marks, .low, .sevens, .splash, .plunge, .noTrump:
                var cap = min(pointValues.last!, handCeiling, evalCeiling, strengthTierCap(strength: strength, raise: false))
                cap = applyDoubleInTrumpCap(hand: hand, minLevelForDoubleRule: 33, cap: cap)
                let viable = pointValues.filter { $0 <= cap }
                guard let v = viable.first else { return nil }
                return .points(v)
            case .pass:
                break
            }
            return nil
        }

        // Fresh auction: map hand strength to a *band* of bids, then jitter so seats diverge.
        let maxV = pointValues.last!
        let span = max(1, maxV - pointValues.first!)
        let tier = min(span, max(0, (strength - 70) / 6))
        let hiIdx = min(pointValues.count - 1, tier)
        let loIdx = max(0, hiIdx - min(4, hiIdx))
        var strengthCap = min(handCeiling, evalCeiling, strengthTierCap(strength: strength, raise: false))
        strengthCap = applyDoubleInTrumpCap(hand: hand, minLevelForDoubleRule: 33, cap: strengthCap)
        if config.learnerOpeningBidCap31, highest.contract == nil {
            strengthCap = min(strengthCap, 31)
        }

        let capped = pointValues.filter { $0 <= min(maxV, strengthCap) }
        let baseSlice = capped.isEmpty ? pointValues : capped
        // Indices were computed against `pointValues`; re-clamp to the potentially smaller `baseSlice`.
        let hi = min(baseSlice.count - 1, hiIdx)
        let lo = min(hi, max(0, loIdx))
        let slice = Array(baseSlice[lo ... hi])

        // Prefer the max-EV bid in slice; keep a small deterministic jitter so AI seats differ.
        let best = slice.max(by: { evaluator.expectedValue(for: $0) < evaluator.expectedValue(for: $1) })!
        let salt = Int((state.seed ^ (UInt64(seat.rawValue) * 1_039) ^ (UInt64(strength) * 97)) & 0xFFFF_FFFF)
        var chosen = best
        // Occasionally pick a nearby lower bid if EV is close (prevents “always same number”).
        if slice.count >= 2 {
            let sortedByValue = slice.sorted()
            let alt = sortedByValue[max(0, sortedByValue.firstIndex(of: best)! - 1)]
            if evaluator.expectedValue(for: best) - evaluator.expectedValue(for: alt) < 0.20 {
                chosen = (salt % 3 == 0) ? alt : best
            }
        }
        return resolveFreshAuctionOpeningPoints(
            chosen: chosen,
            slice: slice,
            baseSlice: baseSlice,
            evaluator: evaluator,
            hand: hand
        )
    }

    /// Fresh auction only: avoid naming 31 on marginal shape (thin trump / few doubles / low make odds).
    private func openingThirtyOneAllowed(evaluator: BidEvaluator, hand: [Domino]) -> Bool {
        let doubles = hand.filter(\.isDouble).count
        let e = evaluator.likelyTrumpSuit()
        if doubles >= 2 { return true }
        if e.trumpLength >= 4 { return true }
        if e.trumpLength >= 3, e.hasDouble { return true }
        if evaluator.estimateMakeProbability(bidValue: 31) >= 0.62 { return true }
        return false
    }

    /// If `chosen` is 31+ and fails the opening gate, fall back to the strongest bid ≤30 in `slice`, then `baseSlice`.
    private func resolveFreshAuctionOpeningPoints(
        chosen: Int,
        slice: [Int],
        baseSlice: [Int],
        evaluator: BidEvaluator,
        hand: [Domino]
    ) -> Contract? {
        guard chosen >= 31 else { return .points(chosen) }
        if openingThirtyOneAllowed(evaluator: evaluator, hand: hand) { return .points(chosen) }
        let pickMaxEV: ([Int]) -> Int? = { vals in
            let le30 = vals.filter { $0 <= 30 }
            guard !le30.isEmpty else { return nil }
            return le30.max(by: { evaluator.expectedValue(for: $0) < evaluator.expectedValue(for: $1) })
        }
        if let v = pickMaxEV(slice) { return .points(v) }
        if let v = pickMaxEV(baseSlice) { return .points(v) }
        return nil
    }

    /// Strength for bidding only; count bonus is capped so two big count dominoes don’t imply a 41 bid.
    private func biddingStrength(
        totalPips: Int,
        doubles: Int,
        maxSuit: Int,
        countPointsInHand: Int,
        bidBias: Int
    ) -> Int {
        let countBonus = min(22, countPointsInHand + countPointsInHand / 3)
        return totalPips + (doubles * 8) + (maxSuit * 6) + countBonus + bidBias
    }

    /// Conservative ceiling from what’s in hand (count + shape). Doesn’t assume perfect play or partner help.
    private func conservativePointsCeiling(hand: [Domino]) -> Int {
        let countPts = hand.reduce(0) { $0 + $1.countPoints }
        let doubles = hand.filter(\.isDouble).count
        var suitLengths: [Suit: Int] = [:]
        for d in hand {
            if let s = Suit(pip: max(d.a, d.b)) {
                suitLengths[s, default: 0] += 1
            }
            if !d.isDouble {
                let lo = min(d.a, d.b)
                if let s2 = Suit(pip: lo), s2 != Suit(pip: max(d.a, d.b)) {
                    suitLengths[s2, default: 0] += 1
                }
            }
        }
        let longest = suitLengths.values.max() ?? 0
        var cap = 30 + min(11, max(0, countPts) / 2)
        if doubles >= 2 { cap += 1 }
        if doubles >= 3 { cap += 2 }
        if longest >= 4 { cap += 1 }
        if longest >= 5 { cap += 1 }

        // Shape guard: don’t open 32+ unless `BidEvaluator`’s best trump suit has 3+ tiles.
        if cap >= 32 {
            let ev = BidEvaluator(hand: hand)
            let len = ev.likelyTrumpSuit().trumpLength
            if len < 3 { cap = min(cap, 31) }
        }

        return min(41, cap)
    }

    private func strengthTierCap(strength: Int, raise: Bool) -> Int {
        let slack = raise ? 6 : 0
        let s = strength - slack
        switch s {
        case ..<82: return 31
        case ..<90: return 33
        case ..<98: return 35
        case ..<106: return 37
        case ..<115: return 39
        default: return 41
        }
    }

    /// Don’t bid 33+ in a suit we don’t own the double of (likely trump), unless cap already lower.
    private func applyDoubleInTrumpCap(hand: [Domino], minLevelForDoubleRule: Int, cap: Int) -> Int {
        guard cap >= minLevelForDoubleRule, !hand.isEmpty else { return cap }
        var suitWeights: [Suit: Int] = [:]
        var suitLengths: [Suit: Int] = [:]
        for d in hand {
            if let s = Suit(pip: max(d.a, d.b)) {
                suitWeights[s, default: 0] += 4 + d.countPoints
                suitLengths[s, default: 0] += 1
            }
            if !d.isDouble {
                let lo = min(d.a, d.b)
                if let s2 = Suit(pip: lo), s2 != Suit(pip: max(d.a, d.b)) {
                    suitWeights[s2, default: 0] += 1
                    suitLengths[s2, default: 0] += 1
                }
            }
        }
        guard let bestSuit = suitWeights.max(by: { $0.value < $1.value })?.key else { return cap }
        var out = cap
        let hasDouble = hand.contains(Domino(bestSuit.pip, bestSuit.pip))
        let len = suitLengths[bestSuit, default: 0]
        if !hasDouble { out = min(out, 32) }
        if out >= 35, len < 3 { out = min(out, 33) }
        return out
    }

    public func chooseTrump(state: GameState, seat: Seat, contract: Contract, config: AIConfig) -> Trump {
        let hand = state.hands[seat] ?? []
        let engine = GameEngine()
        let legal = engine.legalTrumpChoices(state: state, seat: seat)
        if legal.isEmpty { return .suit(.six) }

        // Prefer suit trump with real length/control. This avoids “2 trump” calls when a 3+ suit exists.
        var suitWeights: [Suit: Int] = [:]
        var suitLengths: [Suit: Int] = [:]
        for d in hand {
            if let s = Suit(pip: max(d.a, d.b)) {
                suitLengths[s, default: 0] += 1
                suitWeights[s, default: 0] += 6 + d.countPoints + (d.isDouble ? 2 : 0)
            }
            if !d.isDouble {
                let lo = min(d.a, d.b)
                if let s2 = Suit(pip: lo), s2 != Suit(pip: max(d.a, d.b)) {
                    suitLengths[s2, default: 0] += 1
                    suitWeights[s2, default: 0] += 1
                }
            }
        }

        let evaluator = BidEvaluator(hand: hand)
        let evalPreferredSuit = evaluator.bestSuit

        let anyThreePlus = suitLengths.values.contains(where: { $0 >= 3 })
        let candidates: [Suit] = Suit.allCases.filter { s in
            if case .suit = Trump.suit(s) { /* keep */ }
            if !legal.contains(.suit(s)) { return false }
            if anyThreePlus { return (suitLengths[s, default: 0] >= 3) }
            return true
        }

        let bestSuit: Suit = {
            if candidates.contains(evalPreferredSuit) {
                return evalPreferredSuit
            }
            if let c = candidates.max(by: { a, b in
                let la = suitLengths[a, default: 0]
                let lb = suitLengths[b, default: 0]
                if la != lb { return la < lb }
                return (suitWeights[a, default: 0] < suitWeights[b, default: 0])
            }) {
                return c
            }
            // Fallback: any legal suit.
            return Suit.allCases.first(where: { legal.contains(.suit($0)) }) ?? .six
        }()

        let suitTrump = Trump.suit(bestSuit)
        let bestLen = suitLengths[bestSuit, default: 0]
        let onlyTrumpDoubleInBest =
            bestLen == 1 && hand.contains(Domino(bestSuit.pip, bestSuit.pip))

        if onlyTrumpDoubleInBest {
            let ntm = evaluator.noTrumpMetrics()
            if legal.contains(.none), ntm.longestSuitLen >= 4, ntm.controlScore >= 72 {
                return .none
            }
            if let alt = Suit.allCases.first(where: { other in
                other != bestSuit && legal.contains(.suit(other)) && suitLengths[other, default: 0] >= 2
            }) {
                return .suit(alt)
            }
        }

        if legal.contains(suitTrump) { return suitTrump }
        return legal.first ?? suitTrump
    }

    public func chooseDoublesHandle(state: GameState, seat: Seat, config: AIConfig) -> DoublesHandle {
        let engine = GameEngine()
        let legal = engine.legalDoublesHandles(state: state, seat: seat)
        return legal.contains(.high) ? .high : (legal.first ?? .ownSuit)
    }

    /// Chooses marks follow-up (High / Low / Sevens / Nel-O) from **own hand** and `legalMarkBidTypes` only.
    public func chooseMarkBidType(state: GameState, seat: Seat, marks: Int, config: AIConfig) -> MarkBidType {
        let engine = GameEngine()
        let legal = engine.legalMarkBidTypes(state: state, seat: seat, marks: marks)
        guard !legal.isEmpty else { return .high }
        if legal.count == 1 { return legal[0] }

        let hand = state.hands[seat] ?? []
        guard !hand.isEmpty else { return legal.contains(.high) ? .high : legal[0] }

        let ev = BidEvaluator(hand: hand)
        let e = ev.likelyTrumpSuit()
        let p30 = ev.estimateMakeProbability(bidValue: 30)
        let ntm = ev.noTrumpMetrics()
        let numericCeiling = ev.estimateMaxReasonablePointsBid()

        if legal.contains(.nello), marks == 1,
           !config.conservativeBidding,
           e.trumpLength <= 1,
           p30 < 0.36,
           ntm.doublesCount >= 2,
           ntm.longestSuitLen <= 3 {
            return .nello
        }

        if legal.contains(.sevens),
           e.trumpLength <= 2,
           ntm.longestSuitLen >= 4,
           p30 >= 0.54, p30 <= 0.68,
           numericCeiling <= 33,
           !config.conservativeBidding || p30 >= 0.60 {
            return .sevens
        }

        if legal.contains(.low),
           e.trumpLength <= 2,
           p30 <= 0.46,
           ntm.controlScore >= 58,
           numericCeiling <= 32 {
            return .low
        }

        return legal.contains(.high) ? .high : legal[0]
    }

    public func chooseNelloDoublesMode(state: GameState, seat: Seat, config: AIConfig) -> NelloDoublesMode {
        // Heuristic: if we have many doubles, keeping them as a separate suit can help us avoid
        // being forced into a numeric suit follow; otherwise, prefer doubles-low for safety.
        let hand = state.hands[seat] ?? []
        let doubles = hand.filter(\.isDouble)
        if doubles.count >= 3 { return .doublesSuit }
        let hasDanger = doubles.contains { $0.a >= 5 } // 5-5 / 6-6 are “dangerous” in Nel-O
        if hasDanger { return .ownSuitLow }
        // Default: own suit high feels like standard unless hand suggests otherwise.
        return .ownSuitHigh
    }

    public func choosePlay(state: GameState, seat: Seat, config: AIConfig) -> Domino? {
        guard case .playing(let bidder, _, let contract, let trump, let trick) = state.phase else { return nil }
        let engine = GameEngine()
        let legal = engine.legalPlays(state: state, seat: seat)
        guard !legal.isEmpty else { return nil }

        let myTeam = seat.rulesetTeam
        let bidderTeam = bidder.rulesetTeam
        let defending = myTeam != bidderTeam

        if contract == .low {
            return legal.min(by: { tileValue($0) < tileValue($1) })
        }
        switch contract {
        case .splash, .plunge:
            return legal.max(by: { tileValue($0) < tileValue($1) })
        default:
            break
        }
        if contract == .sevens || contract.isMarksSevens {
            return legal.min(by: { abs($0.pipsTotal - 7) < abs($1.pipsTotal - 7) })
        }

        if trump == .none {
            return choosePlayNoTrump(
                legal: legal,
                seat: seat,
                bidder: bidder,
                contract: contract,
                trick: trick,
                defending: defending,
                config: config,
                engine: engine,
                state: state
            )
        }

        if trick.plays.count == 3 {
            return chooseFourthPlay(
                legal: legal,
                seat: seat,
                bidder: bidder,
                contract: contract,
                trump: trump,
                trick: trick,
                defending: defending,
                engine: engine,
                state: state
            )
        }

        let ledSuit: Suit? = engine.ledSuit(trick: trick, trump: trump)
        let isLeader = trick.plays.isEmpty

        if !config.useTipsHeuristics {
            // Conservative fallback (pre-tips behavior): follow suit low; lead trump high if bidder-team; otherwise shed low.
            if let ledSuit {
                let follow = legal.filter { engine.dominoPlaySuit(domino: $0, trump: trump) == ledSuit }
                if let shed = follow.min(by: { tileValue($0) < tileValue($1) }) { return shed }
            }
            return legal.min(by: { tileValue($0) < tileValue($1) })
        }

        // Strategy scoring (legality-safe): rank legal moves using common 42 heuristics:
        // - double tempo (play 2nd-highest before your double)
        // - lead walkers
        // - donate count when partner is already winning
        // - trump-in to take lead when it helps bidder-team control
        var best: Domino = legal[0]
        var bestScore = Int.min

        let played = state.playedDominos
        let myHand = state.hands[seat] ?? []
        let partnerSeat = seat.partner

        // Current winner if we do nothing further (winner “so far”).
        func winnerSoFar(plays: [Trick.Play]) -> Seat? {
            guard !plays.isEmpty else { return nil }
            let t = Trick(leader: trick.leader, plays: plays)
            return engine.winningSeat(for: t, trump: trump, contract: contract)
        }

        func isTrumpTile(_ d: Domino) -> Bool {
            engine.isDominoTrump(d, trump: trump)
        }

        func suitPipForLed(_ d: Domino) -> Int? {
            if isTrumpTile(d) { return nil }
            return max(d.a, d.b)
        }

        func rankWithinSuit(domino d: Domino, suitPip: Int) -> Int {
            // Double is highest (7). Otherwise rank by the other end.
            if d.isDouble, d.a == suitPip { return 7 }
            if d.a == suitPip { return d.b }
            if d.b == suitPip { return d.a }
            return -1
        }

        func isWalkerLead(_ d: Domino) -> Bool {
            // Only consider walkers when leading a non-trump.
            guard isLeader, !isTrumpTile(d), let suitPip = suitPipForLed(d) else { return false }
            let myRank = rankWithinSuit(domino: d, suitPip: suitPip)
            if myRank < 0 { return false }
            // If any unplayed tile in that suit has a higher rank, it isn’t a walker.
            for t in DominoFactory.doubleSix() {
                if t == d { continue }
                if played.contains(t) { continue }
                // If the higher tile is in our hand, that would still beat us, but we’re leading now;
                // walker means opponents can’t beat it, so higher-in-hand doesn’t invalidate it.
                if myHand.contains(t) { continue }
                let r = rankWithinSuit(domino: t, suitPip: suitPip)
                if r > myRank { return false }
            }
            return true
        }

        func partnerInferencePreferredSuitHint() -> Suit? {
            // Public-info, same-trick inference only: if partner is void and sluffs a double,
            // treat that double’s suit as a “maybe lead me this” hint.
            // (We avoid cross-trick reconstruction because `GameState` doesn’t preserve full trick history.)
            guard let led = trick.plays.first else { return nil }
            let ledSuitHint = engine.dominoPlaySuit(domino: led.domino, trump: trump)
            guard let pPlay = trick.plays.first(where: { $0.seat == partnerSeat }) else { return nil }
            let pSuit = engine.dominoPlaySuit(domino: pPlay.domino, trump: trump)
            guard pSuit != ledSuitHint else { return nil }
            if pPlay.domino.isDouble {
                return Suit(pip: pPlay.domino.a)
            }
            return Suit(pip: max(pPlay.domino.a, pPlay.domino.b))
        }

        let preferredSuitHint = partnerInferencePreferredSuitHint()

        func trumpRemainingNotInHandOrPlayed() -> Int {
            let all = DominoFactory.doubleSix()
            return all.filter { d in
                isTrumpTile(d) && !played.contains(d) && !myHand.contains(d)
            }.count
        }

        let tricksPlayedCount =
            (state.tricksWon[.us]?.count ?? 0) + (state.tricksWon[.them]?.count ?? 0)
        let riskPremiumTrump = shouldRiskPremiumTrump(
            contract: contract,
            bidder: bidder,
            state: state,
            trump: trump,
            myHandCount: myHand.count,
            tricksPlayedCount: tricksPlayedCount,
            isLeader: isLeader,
            legal: legal,
            isTrumpTile: isTrumpTile
        )
        let trumpLedThisTrick = trick.plays.first.map { isTrumpTile($0.domino) } ?? false
        let noLegalPlayWinsTrick = legal.allSatisfy {
            !couldBeatTrickSoFar($0, trick: trick, trump: trump, contract: contract, seat: seat, engine: engine)
        }
        let multipleLegalTrumps = legal.filter { isTrumpTile($0) }.count > 1
        let myTrumpCount = myHand.filter { isTrumpTile($0) }.count

        for d in legal {
            var score = 0

            let dSuit = engine.dominoPlaySuit(domino: d, trump: trump)
            let isCount = d.countPoints > 0
            let couldWin = couldBeatTrickSoFar(d, trick: trick, trump: trump, contract: contract, seat: seat, engine: engine)

            // Base: when defending, favor plays that can win the trick late; when making, favor control.
            if defending {
                if couldWin {
                    score += 40 + config.adaptiveDefensePlayBonus
                }
                // Prefer shedding count when defending (avoid donating it to bidder team).
                if isCount { score -= 10 }
            } else {
                // Bidder team: taking control and banking count matters.
                if couldWin {
                    score += 25
                }
                if isCount { score += 8 }
            }

            score += TableInference.trumpInVoidProbeBonus(
                seat: seat,
                domino: d,
                state: state,
                trick: trick,
                trump: trump,
                engine: engine,
                ledSuit: ledSuit,
                dSuit: dSuit,
                isTrumpTile: isTrumpTile,
                couldBeat: couldWin
            )

            // Lead walkers aggressively (unless defending and it would donate count later).
            if isWalkerLead(d) { score += 35 }

            // “Pull trump” as bidder: if we’re leading and have trump, lead high trump until trumps are mostly cleared.
            if isLeader, seat == bidder, !defending, isTrumpTile(d) {
                let unknownTrump = trumpRemainingNotInHandOrPlayed()
                if unknownTrump > 0 {
                    var pull = 28
                    if myTrumpCount <= 2, unknownTrump >= 3 {
                        pull = min(pull, 12)
                    }
                    if case .suit = trump, d.countPoints >= 5, unknownTrump > 2 {
                        pull = min(pull, 8)
                    }
                    score += pull
                }
            }

            // Suit trump: avoid leading premium count trump (e.g. 0-5, 5-5) early unless hand is late or contract is hot.
            if isLeader, isTrumpTile(d), d.countPoints >= 5, case .suit = trump, !riskPremiumTrump {
                score -= 55
            }

            // If we’re leading, bias toward partner-inferred suit to help coordination.
            if isLeader, let preferredSuitHint, dSuit == preferredSuitHint { score += 10 }

            // Count donation: if partner is already winning “so far”, donate count as long as our play
            // does not flip the winner away from partner.
            if !defending, isCount {
                let before = winnerSoFar(plays: trick.plays)
                var plays = trick.plays
                plays.append(.init(seat: seat, domino: d))
                let after = winnerSoFar(plays: plays)
                if before == partnerSeat, after == partnerSeat {
                    // Extra caution for 10-counts.
                    score += (d.countPoints == 10 ? 24 : 14)
                }
            }

            // Trump-in to take lead: when void (not following led suit) and we can win, that can be good
            // for bidder team control.
            if !defending, let ledSuit, dSuit != ledSuit, couldWin {
                if isTrumpTile(d) { score += 14 }
            }

            // Trump lead (suit trump): if every legal loses, prefer not to burn count trump when multiple trumps legal.
            if trumpLedThisTrick, case .suit = trump, !isLeader, multipleLegalTrumps, noLegalPlayWinsTrick,
               isTrumpTile(d), d.countPoints >= 5 {
                score -= 38
            } else if trumpLedThisTrick, case .suit = trump, !isLeader, multipleLegalTrumps, noLegalPlayWinsTrick,
                      isTrumpTile(d), d.countPoints > 0, defending {
                score -= 14
            }

            // Double-tempo: if led suit is active and we hold double+next-highest, prefer next-highest.
            if let ledSuit, dSuit == ledSuit, !isLeader {
                // Determine suit pip.
                let suitPip: Int? = {
                    switch ledSuit {
                    case .double: return nil
                    default: return ledSuit.pip
                    }
                }()
                if let suitPip {
                    let doubleTile = Domino(suitPip, suitPip)
                    if myHand.contains(doubleTile) {
                        let myRank = rankWithinSuit(domino: d, suitPip: suitPip)
                        // “Next-highest” is rank 6 (since double is 7).
                        if myRank == 6 { score += 12 }
                        if d == doubleTile { score -= 6 } // keep double back when possible
                    }
                }
            }

            // Tie-break: prefer lower tile value when scores equal (avoid burning high control).
            let ml = Int((gameplayPolicyOverlay?.playTieBreakBonus(state: state, seat: seat, domino: d) ?? 0) * 40)
            let metric = (score + ml, -tileValue(d))
            let bestMetric = (bestScore, -tileValue(best))
            if metric > bestMetric {
                best = d
                bestScore = score
            }
        }
        return best
    }

    /// No-trump / “follow me”: led suit from high end; emphasize in-suit rank and conserving count on lost tricks.
    private func choosePlayNoTrump(
        legal: [Domino],
        seat: Seat,
        bidder: Seat,
        contract: Contract,
        trick: Trick,
        defending: Bool,
        config: AIConfig,
        engine: GameEngine,
        state: GameState
    ) -> Domino? {
        if trick.plays.count == 3 {
            return chooseFourthPlay(
                legal: legal,
                seat: seat,
                bidder: bidder,
                contract: contract,
                trump: .none,
                trick: trick,
                defending: defending,
                engine: engine,
                state: state
            )
        }

        let myHand = state.hands[seat] ?? []
        let partnerSeat = seat.partner
        let played = state.playedDominos
        let playCaution: Int = {
            switch config.playAggression {
            case .normal: return 10
            case .aggressive: return 4
            case .veryAggressive: return 0
            }
        }()

        func suitNT(_ d: Domino) -> Suit {
            Suit(pip: max(d.a, d.b)) ?? .blank
        }

        func winnerSoFar(plays: [Trick.Play]) -> Seat? {
            guard !plays.isEmpty else { return nil }
            let t = Trick(leader: trick.leader, plays: plays)
            return engine.winningSeat(for: t, trump: .none, contract: contract)
        }

        func couldBeat(_ d: Domino) -> Bool {
            couldBeatTrickSoFar(d, trick: trick, trump: .none, contract: contract, seat: seat, engine: engine)
        }

        func rankInLedSuit(domino d: Domino, suitPip: Int) -> Int {
            if d.isDouble, d.a == suitPip { return 7 }
            if d.a == suitPip { return d.b }
            if d.b == suitPip { return d.a }
            return -1
        }

        func isWalkerLeadNT(_ d: Domino) -> Bool {
            guard trick.plays.isEmpty else { return false }
            let suitPip = max(d.a, d.b)
            let myRank = rankInLedSuit(domino: d, suitPip: suitPip)
            if myRank < 0 { return false }
            for t in DominoFactory.doubleSix() {
                if t == d { continue }
                if played.contains(t) { continue }
                if myHand.contains(t) { continue }
                let r = rankInLedSuit(domino: t, suitPip: suitPip)
                if r > myRank { return false }
            }
            return true
        }

        if !config.useTipsHeuristics {
            if let led = trick.plays.first {
                let sp = max(led.domino.a, led.domino.b)
                let follow = legal.filter { $0.a == sp || $0.b == sp }
                if let shed = follow.min(by: { tileValue($0) < tileValue($1) }) { return shed }
            }
            return legal.min(by: { tileValue($0) < tileValue($1) })
        }

        let ledSuit: Suit? = trick.plays.first.map { suitNT($0.domino) }
        let isLeader = trick.plays.isEmpty
        let noLegalWins = legal.allSatisfy { !couldBeat($0) }

        var best = legal[0]
        var bestScore = Int.min

        for d in legal {
            var score = 0
            let dSuit = suitNT(d)
            let isCount = d.countPoints > 0

            if defending {
                if couldBeat(d) { score += 40 + config.adaptiveDefensePlayBonus }
                if isCount { score -= 8 }
            } else {
                if couldBeat(d) { score += 25 }
                if isCount { score += 6 }
            }

            score -= playCaution / 2

            if isLeader, isWalkerLeadNT(d) { score += 32 }

            if let ledSuit, dSuit == ledSuit, !isLeader {
                let suitPip = ledSuit.pip
                let doubleTile = Domino(suitPip, suitPip)
                if myHand.contains(doubleTile) {
                    let myRank = rankInLedSuit(domino: d, suitPip: suitPip)
                    if myRank == 6 { score += 14 }
                    if d == doubleTile { score -= 8 }
                }
            }

            if !defending, isCount {
                let before = winnerSoFar(plays: trick.plays)
                var plays = trick.plays
                plays.append(.init(seat: seat, domino: d))
                let after = winnerSoFar(plays: plays)
                if before == partnerSeat, after == partnerSeat {
                    score += (d.countPoints >= 10 ? 20 : 12)
                }
            }

            if !isLeader, noLegalWins, isCount, legal.count > 1 {
                score -= (d.countPoints >= 5 ? 28 : 10)
            }

            let ml = Int((gameplayPolicyOverlay?.playTieBreakBonus(state: state, seat: seat, domino: d) ?? 0) * 40)
            let metric = (score + ml, -tileValue(d))
            let bestMetric = (bestScore, -tileValue(best))
            if metric > bestMetric {
                best = d
                bestScore = score
            }
        }
        return best
    }

    private func shouldDuckForPartner(contract: Contract) -> Bool {
        switch contract {
        case .points, .marks, .noTrump: return true
        default: return false
        }
    }

    private func shouldTryWinTrick(contract: Contract, bidderTeam: Ruleset.Team, state: GameState) -> Bool {
        switch contract {
        case .points(let t):
            let bp = handTrickPoints(team: bidderTeam, state: state)
            return bp >= t - 6
        case .marks, .noTrump:
            let bp = handTrickPoints(team: bidderTeam, state: state)
            return bp >= 24
        default:
            return false
        }
    }

    /// Suit-trump only: allow leading or casually following high-count trump when the hand is late or the auction is hot.
    private func shouldRiskPremiumTrump(
        contract: Contract,
        bidder: Seat,
        state: GameState,
        trump: Trump,
        myHandCount: Int,
        tricksPlayedCount: Int,
        isLeader: Bool,
        legal: [Domino],
        isTrumpTile: (Domino) -> Bool
    ) -> Bool {
        guard case .suit = trump else { return true }
        if myHandCount <= 2 { return true }
        if tricksPlayedCount >= 5 { return true }
        if shouldTryWinTrick(contract: contract, bidderTeam: bidder.rulesetTeam, state: state) { return true }
        if isLeader {
            let trumpLegals = legal.filter { isTrumpTile($0) }
            if trumpLegals.count == 1 { return true }
        }
        return false
    }

    /// True if `domino` wins the trick so far when played as `seat`’s card (3 prior plays).
    private func couldBeatTrickSoFar(
        _ domino: Domino,
        trick: Trick,
        trump: Trump,
        contract: Contract,
        seat: Seat,
        engine: GameEngine
    ) -> Bool {
        var plays = trick.plays
        plays.append(.init(seat: seat, domino: domino))
        let t = Trick(leader: trick.leader, plays: plays)
        let w = engine.winningSeat(for: t, trump: trump, contract: contract)
        return w == seat
    }

    /// Ordering helper for shedding / tie-breaks: larger means a “heavier” domino.
    private func tileValue(_ d: Domino) -> Int {
        d.pipsTotal + (d.isDouble ? 20 : 0)
    }

    private func chooseFourthPlay(
        legal: [Domino],
        seat: Seat,
        bidder: Seat,
        contract: Contract,
        trump: Trump,
        trick: Trick,
        defending: Bool,
        engine: GameEngine,
        state: GameState
    ) -> Domino? {
        var best: Domino?
        var bestRank = Int.min
        for d in legal {
            var plays = trick.plays
            plays.append(.init(seat: seat, domino: d))
            let t = Trick(leader: trick.leader, plays: plays)
            let w = engine.winningSeat(for: t, trump: trump, contract: contract)
            let winnerTeam = w.rulesetTeam
            let bidderTeam = bidder.rulesetTeam
            let bidderWonTrick = (winnerTeam == bidderTeam)
            let trickCount = t.plays.reduce(0) { $0 + $1.domino.countPoints }
            let baseRank: Int
            if defending {
                if bidderWonTrick {
                    // We could not stop bidder team: shed count away from them when possible.
                    baseRank = -500 - tileValue(d) - d.countPoints * 4
                } else {
                    // We win the trick as defenders: bank count.
                    baseRank = 500 - tileValue(d) + min(18, trickCount * 2 + d.countPoints * 2)
                }
            } else {
                if bidderWonTrick {
                    baseRank = 500 - tileValue(d) + min(18, trickCount + d.countPoints * 2)
                } else {
                    baseRank = -500 - tileValue(d) - d.countPoints * 3
                }
            }
            let ml = Int((gameplayPolicyOverlay?.playTieBreakBonus(state: state, seat: seat, domino: d) ?? 0) * 40)
            let rank = baseRank + ml
            if rank > bestRank || (rank == bestRank && tileValue(d) < tileValue(best ?? d)) {
                bestRank = rank
                best = d
            }
        }
        return best
    }

    private func handTrickPoints(team: Ruleset.Team, state: GameState) -> Int {
        let tricks = state.tricksWon[team] ?? []
        return tricks.count + tricks.flatMap { $0 }.reduce(0) { $0 + $1.countPoints }
    }
}

private extension Contract {
    var isMarksSevens: Bool {
        if case .marks(_, let t) = self { return t == .sevens }
        return false
    }
}
