import Foundation

public struct GameEngine: Sendable {
    public init() {}

    private func isForcedBidTurn(state: GameState) -> Bool {
        guard case .bidding(let current, let highest) = state.phase else { return false }
        guard state.rules.forceLastBidder else { return false }
        // If the first three seats have passed with no opening bid, the last seat in rotation (the dealer)
        // must bid (APK-style “force last bidder”).
        return highest.contract == nil && highest.passedOut.count == 3 && current == state.dealer
    }

    public func reduce(state: inout GameState, action: GameAction) throws {
        switch action {
        case .newHand:
            startNewHand(state: &state)

        case .bid(let seat, let contract):
            try applyBid(state: &state, seat: seat, contract: contract)

        case .selectMarkBidType(let seat, let type):
            try applyMarkBidType(state: &state, seat: seat, type: type)

        case .selectTrump(let seat, let trump):
            try applyTrump(state: &state, seat: seat, trump: trump)

        case .selectDoubles(let seat, let handle):
            try applyDoubles(state: &state, seat: seat, handle: handle)

        case .selectNelloDoubles(let seat, let mode):
            try applyNelloDoubles(state: &state, seat: seat, mode: mode)

        case .play(let seat, let domino):
            try applyPlay(state: &state, seat: seat, domino: domino)

        case .acknowledgeHandSummary:
            try applyAcknowledgeSummary(state: &state)
        }
    }

    // MARK: - Legal action generation (authoritative)

    public func legalBids(state: GameState, seat: Seat, hideRareBids: Bool = false) -> [Contract] {
        guard case .bidding(let current, let highest) = state.phase, current == seat else { return [] }
        // Defensive: a seat that has already passed out should never be prompted again.
        // (If a persisted snapshot ever ends up with `current` pointing at a passed-out seat,
        // returning an empty menu prevents “pass twice” loops.)
        if highest.passedOut.contains(seat) { return [] }
        // One-round bidding: a seat that already acted (bid or pass) should never be prompted again.
        if highest.acted.contains(seat) { return [] }

        // APK-style bid menu construction (ported from `PlayActivity.uiHumanBid`).
        let hand = state.hands[seat] ?? []
        let doublesCount = hand.filter(\.isDouble).count

        func contractToApkBidValue(_ c: Contract) -> Int? {
            switch c {
            case .pass:
                return 0
            case .points(let v):
                return v
            case .marks(let m, let t):
                let base = 42 * m
                // APK `humanHighLow`: low +1, sevens +4.
                switch t {
                case .high: return base
                case .low: return base + 1
                case .sevens: return base + 4
                case .nello: return base
                }
            case .splash(let tier):
                let t = max(1, min(5, tier))
                return 128 + (t - 1) * 42
            case .plunge:
                return 171
            case .noTrump:
                // Follow-me isn't a `bidValues_ma` entry; keep it as a top-end option.
                return 10_000
            case .low, .sevens:
                // Offered via mark-bid-type in the APK, not as standalone bids.
                return nil
            }
        }

        let rawHigh = highest.contract.flatMap(contractToApkBidValue) ?? 0
        var normalizedHigh = rawHigh
        let rem = normalizedHigh % 42
        if (1...4).contains(rem) { normalizedHigh -= rem }

        var menu: [Contract] = isForcedBidTurn(state: state) ? [] : [.pass]

        // Points 30..41, with APK hide-rare behavior on 37..41.
        for v in state.rules.numericBidRange {
            guard normalizedHigh < v else { continue }
            if hideRareBids, v >= 37, (normalizedHigh <= 35 || normalizedHigh >= 42) {
                continue
            }
            menu.append(.points(v))
        }

        // Marks: 1–2 are added by “greater-than”; 3–7 are “next rung” only if the high bid is exactly
        // on the prior rung (APK’s menu prevents skipping ahead).
        if normalizedHigh < 42 { menu.append(.marks(1, .high)) }
        if normalizedHigh < 84 { menu.append(.marks(2, .high)) }

        func addRung(nextMarks: Int, splashTier: Int) {
            if (1...state.rules.maxMarksBid).contains(nextMarks) { menu.append(.marks(nextMarks, .high)) }
            if state.rules.allowSplash, doublesCount > 2 { menu.append(.splash(splashTier)) }
            if state.rules.allowSplash, doublesCount > 3 { menu.append(.plunge) }
        }

        switch normalizedHigh {
        case 84: addRung(nextMarks: 3, splashTier: 1)
        case 126: addRung(nextMarks: 4, splashTier: 2)
        case 168: addRung(nextMarks: 5, splashTier: 3)
        case 210: addRung(nextMarks: 6, splashTier: 4)
        case 252: addRung(nextMarks: 7, splashTier: 5)
        default:
            // APK menu only offers splash/plunge as a “next rung” option once the auction is on the
            // 2-marks ladder (84,126,...) — do not offer them as generic opening bids.
            break
        }

        // No-trump (“follow me”): only offered deep in the auction (high marks / splash ladder).
        if normalizedHigh >= 168 {
            menu.append(.noTrump)
        }

        // Filter to allowed + beating current highest (if any), and enforce opening 2-mark cap.
        let prev = highest.contract
        return menu.filter { c in
            guard isContractAllowed(rules: state.rules, contract: c) else { return false }
            if c == .pass { return true }
            if let p = prev { return contractBeats(c, p) }
            if case .marks(let m, _) = c, m > 2 { return false }
            return true
        }
    }

    /// Bids treated as “rare” for the hide-rare-bids setting (APK-style menu trimming).
    private func isRareBidMenuChoice(_ c: Contract) -> Bool {
        switch c {
        case .low, .sevens, .splash, .plunge, .noTrump: return true
        case .marks(let m, _): return m > 2
        case .pass, .points: return false
        }
    }

    /// Whether some non-rare bid can strictly beat `prev` under the ruleset.
    private func hasNonRareBidBeating(prev: Contract, rules: Ruleset) -> Bool {
        for v in rules.numericBidRange {
            let c = Contract.points(v)
            if contractBeats(c, prev) { return true }
        }
        let maxOrdinaryMarks = min(2, rules.maxMarksBid)
        if maxOrdinaryMarks >= 1 {
            for m in 1...maxOrdinaryMarks {
                let c = Contract.marks(m, .high)
                if contractBeats(c, prev) { return true }
            }
        }
        return false
    }

    public func legalTrumpChoices(state: GameState, seat: Seat) -> [Trump] {
        guard case .selectingTrump(let by, let contract) = state.phase, by == seat else { return [] }
        guard contract != .noTrump else { return [] }
        // Allow doubles-trump variant plus regular suits.
        var out = Trump.allSuits + [.none]
        if state.rules.allowDoubleTrump {
            out.append(.doubles(.ownSuit))
        }
        return out
    }

    public func legalMarkBidTypes(state: GameState, seat: Seat, marks: Int) -> [MarkBidType] {
        let forced: Bool
        switch state.phase {
        case .bidding(let current, _):
            guard current == seat else { return [] }
            forced = isForcedBidTurn(state: state)
        case .selectingMarkBidType(let by, _):
            guard by == seat else { return [] }
            forced = false
        default:
            return []
        }
        guard (1...state.rules.maxMarksBid).contains(marks) else { return [] }
        var out: [MarkBidType] = [.high]
        if state.rules.allowLow, (!state.rules.allowLowForceOnly || forced) { out.append(.low) }
        if state.rules.allowSevens, (!state.rules.allowSevensForceOnly || forced) { out.append(.sevens) }
        // Nel-O is only offered in marks-goal games.
        if state.rules.allowNello, marks == 1, case .marks = state.rules.goal { out.append(.nello) }
        return out
    }

    public func legalDoublesHandles(state: GameState, seat: Seat) -> [DoublesHandle] {
        guard case .selectingDoubles(let by, let contract) = state.phase, by == seat else { return [] }
        var out: [DoublesHandle] = [.ownSuit]
        // APK uiHumanDoubles only optionally includes High/Low, always includes Own Suit.
        if state.rules.allowLowDoublesHigh { out.append(.high) }
        if state.rules.allowLowDoublesLow { out.append(.low) }
        // If we're not choosing doubles for a low bid flow, keep all allowed (engine supports it).
        // The APK only prompts doubles handle for Low path; this preserves determinism without breaking.
        switch contract {
        case .marks(_, let t) where t == .low:
            return out
        default:
            return out
        }
    }

    public func legalPlays(state: GameState, seat: Seat) -> [Domino] {
        guard case .playing(_, let current, let contract, let trump, let trick) = state.phase, current == seat else { return [] }
        let hand = state.hands[seat] ?? []
        guard !hand.isEmpty else { return [] }

        if contract.isNello {
            // Nel-O: must follow suit by the *higher number suit* of the led tile.
            guard let lead = trick.plays.first?.domino else { return hand }
            let ledSuit = max(lead.a, lead.b)
            let mode: NelloDoublesMode = {
                if case .nello(let m) = trump { return m }
                return state.nelloDoublesMode ?? .ownSuitLow
            }()

            func isInLedSuit(_ d: Domino) -> Bool {
                if d.isDouble {
                    switch mode {
                    case .doublesSuit:
                        return false
                    case .ownSuitHigh, .ownSuitLow:
                        return d.a == ledSuit
                    }
                }
                return d.a == ledSuit || d.b == ledSuit
            }

            let hasLedSuit = hand.contains(where: isInLedSuit)
            if !hasLedSuit { return hand }
            return hand.filter(isInLedSuit)
        }

        if contract == .sevens || contract.isMarksSevens {
            // Sevens (per your rules): no suit/follow-suit.
            // This variant is still “forced closest” in legality: you may only play tiles with minimum distance to 7.
            let best = hand.map { abs($0.pipsTotal - 7) }.min() ?? 0
            return hand.filter { abs($0.pipsTotal - 7) == best }
        }

        // If leading, any domino is legal.
        guard let lead = trick.plays.first?.domino else {
            return hand
        }
        let (trumpInt, doubleHandle) = apkTrumpParameters(for: trump)
        let leadSuitInt = apkDominoSuit(lead, trumpInt: trumpInt, doubleHandle: doubleHandle)
        let hasLedSuit = hand.contains { apkIsSuit($0, trumpInt: trumpInt, suit: leadSuitInt, doubleHandle: doubleHandle) }
        if !hasLedSuit { return hand }
        return hand.filter { apkIsSuit($0, trumpInt: trumpInt, suit: leadSuitInt, doubleHandle: doubleHandle) }
    }

    // MARK: - Hand lifecycle

    private func startNewHand(state: inout GameState) {
        var rng = SplitMix64(state.seed)
        let deck = DominoFactory.doubleSix().shuffled(using: &rng)
        state.seed = rng.state

        state.hands = [:]
        state.tricksWon = [.us: [], .them: []]
        state.biddingLog = []
        state.playHistory = []
        state.playedDominos = []
        state.trickWinners = []
        state.satOutSeat = nil
        state.nelloDoublesMode = nil
        state.leadSplash = false
        state.quitEarlySuggestion = nil

        let dealOrder = Self.dealOrderForShake(dealer: state.dealer)
        var idx = 0
        for seat in dealOrder {
            // Deal then shuffle each hand order for extra “shuffled” feel (deterministic via seed).
            var hand = Array(deck[idx..<idx + state.rules.handSize])
            hand.shuffle(using: &rng)
            state.hands[seat] = hand
            idx += state.rules.handSize
        }

        state.phase = .bidding(current: state.dealer.next, highest: .init())
    }

    internal static func dealOrderForShake(dealer: Seat) -> [Seat] {
        // Traditional draw order: opposing team first (both opponents), then dealer’s partner, then dealer last.
        // We keep a stable order for determinism.
        return [dealer.nextOpponent, dealer.prevOpponent, dealer.partner, dealer]
    }

    // MARK: - Bidding

    private func applyBid(state: inout GameState, seat: Seat, contract: Contract) throws {
        guard case .bidding(let current, var highest) = state.phase else { throw GameError.invalidPhase }
        guard seat == current else { throw GameError.notYourTurn }

        state.biddingLog.append(BidLogEntry(seat: seat, contract: contract))
        highest.acted.insert(seat)

        if contract == .pass {
            if isForcedBidTurn(state: state) { throw GameError.invalidBid }
            highest.passedOut.insert(seat)
        } else {
            guard isContractAllowed(rules: state.rules, contract: contract) else { throw GameError.invalidBid }
            // APK-style: opening bid cannot exceed 2 marks.
            if highest.contract == nil, case .marks(let m, _) = contract, m > 2 {
                throw GameError.invalidBid
            }
            // APK-style mark ladder: from 2 marks upward, you may only bid the *next* rung when the
            // current high bid is exactly at the prior rung (no skipping directly to 6/7, etc.).
            if let prev = highest.contract, case .marks(let m, _) = contract {
                if case .marks(let prevM, _) = prev, prevM >= 2 {
                    let allowed = min(state.rules.maxMarksBid, prevM + 1)
                    if m != allowed { throw GameError.invalidBid }
                }
            }
            if let prev = highest.contract {
                guard contractBeats(contract, prev) else { throw GameError.invalidBid }
            }
            highest.contract = contract
            highest.bidder = seat
        }

        func nextEligible(after seat: Seat) -> Seat? {
            var s = seat
            // One-round bidding: only consider seats that haven't acted yet.
            for _ in 0..<3 {
                s = s.next
                if !highest.acted.contains(s) { return s }
            }
            return nil
        }

        // One-round bidding completes after all 4 seats have acted once.
        let biddingComplete = highest.acted.count >= 4

        if biddingComplete, highest.contract == nil {
            // everyone passed: redeal, rotate dealer
            state.dealer = state.dealer.next
            startNewHand(state: &state)
            return
        }

        if biddingComplete, let bidder = highest.bidder, let wonContract = highest.contract {
            // Marks bids carry their type on the contract (chosen in the bid UI). High → trump; low/sevens → play.
            if case .marks(_, let markType) = wonContract {
                switch markType {
                case .high:
                    state.phase = .selectingTrump(by: bidder, contract: wonContract)
                case .low, .sevens:
                    state.phase = .playing(bidder: bidder, current: bidder, contract: wonContract, trump: .none, trick: .init(leader: bidder))
                case .nello:
                    // Nel-O: bidder plays alone; partner sits out; no trump.
                    // After winning the bid, bidder chooses how doubles behave this hand.
                    state.satOutSeat = bidder.partner
                    state.nelloDoublesMode = nil
                    state.phase = .selectingNelloDoubles(by: bidder)
                }
                return
            }
            if requiresTrumpSelection(contract: wonContract) {
                // APK `Game.completeBidding`: on splash/plunge, bidder is shifted to partner (+2)
                // and that seat leads/trump-selects.
                let chooser: Seat = {
                    switch wonContract {
                    case .splash, .plunge:
                        // APK parity: `Hand.setLeadSplash()` is invoked on the shifted bidder during bidding completion.
                        // The method sets `leadSplash_m = true` and rewrites `bid_m = 42` (Hand.smali::setLeadSplash).
                        state.leadSplash = true
                        return bidder.partner
                    default:
                        return bidder
                    }
                }()
                state.phase = .selectingTrump(by: chooser, contract: wonContract)
            } else {
                let trump = inferredTrump(contract: wonContract)
                state.phase = .playing(bidder: bidder, current: bidder, contract: wonContract, trump: trump, trick: .init(leader: bidder))
            }
            return
        }

        guard let next = nextEligible(after: current) else {
            // Defensive: if no eligible seat remains, treat as redeal when no bid, else close auction.
            if highest.contract == nil {
                state.dealer = state.dealer.next
                startNewHand(state: &state)
            } else if let bidder = highest.bidder, let wonContract = highest.contract {
                if requiresTrumpSelection(contract: wonContract) {
                    state.phase = .selectingTrump(by: bidder, contract: wonContract)
                } else {
                    let trump = inferredTrump(contract: wonContract)
                    state.phase = .playing(bidder: bidder, current: bidder, contract: wonContract, trump: trump, trick: .init(leader: bidder))
                }
            }
            return
        }
        state.phase = .bidding(current: next, highest: highest)
    }

    private func isContractAllowed(rules: Ruleset, contract: Contract) -> Bool {
        switch contract {
        case .pass: return true
        case .points(let v): return rules.numericBidRange.contains(v)
        case .marks(let m, _): return (1...rules.maxMarksBid).contains(m)
        case .low:
            return rules.allowLow
        case .sevens:
            return rules.allowSevens
        case .splash, .plunge, .noTrump:
            return true
        }
    }

    private func contractBeats(_ a: Contract, _ b: Contract) -> Bool {
        a.beats(b)
    }

    private func requiresTrumpSelection(contract: Contract) -> Bool {
        switch contract {
        case .noTrump:
            return false
        case .pass:
            return false
        case .marks:
            return false
        case .sevens, .low:
            return false
        case .splash, .plunge:
            return true
        default:
            return true
        }
    }

    private func inferredTrump(contract: Contract) -> Trump {
        switch contract {
        case .noTrump:
            return .none
        case .sevens, .low:
            return .none
        default:
            return .none
        }
    }

    // MARK: - Mark bid type

    private func applyMarkBidType(state: inout GameState, seat: Seat, type: MarkBidType) throws {
        guard case .selectingMarkBidType(let by, let marks) = state.phase else { throw GameError.invalidPhase }
        guard seat == by else { throw GameError.notYourTurn }

        let allowed = legalMarkBidTypes(state: state, seat: seat, marks: marks)
        guard allowed.contains(type) else { throw GameError.invalidBid }

        let contract: Contract = .marks(marks, type)
        // High mark bid proceeds to trump selection. Low/sevens are treated as "no trump" variants.
        switch type {
        case .high:
            state.phase = .selectingTrump(by: by, contract: contract)
        case .low, .sevens:
            state.phase = .playing(bidder: by, current: by, contract: contract, trump: .none, trick: .init(leader: by))
        case .nello:
            state.satOutSeat = by.partner
            state.nelloDoublesMode = nil
            state.phase = .selectingNelloDoubles(by: by)
        }
    }

    // MARK: - Trump selection

    private func applyTrump(state: inout GameState, seat: Seat, trump: Trump) throws {
        guard case .selectingTrump(let by, let contract) = state.phase else { throw GameError.invalidPhase }
        guard seat == by else { throw GameError.notYourTurn }
        guard contract != .noTrump else { throw GameError.invalidTrumpSelection }

        switch trump {
        case .doubles:
            // APK-style: doubles handle prompt is part of the Low flow. For other contracts, treat “Doubles”
            // as immediate doubles-trump with default handle.
            if case .marks(_, let t) = contract, t == .low {
                state.phase = .selectingDoubles(by: by, contract: contract)
            } else {
                let bidder: Seat
                let leader: Seat
                switch contract {
                case .splash, .plunge:
                    // APK: splash/plunge "bidder" is already shifted to the partner that chose trump.
                    bidder = by
                    leader = by
                default:
                    bidder = by
                    leader = by
                }
                state.phase = .playing(bidder: bidder, current: leader, contract: contract, trump: .doubles(.ownSuit), trick: .init(leader: leader))
            }
        default:
            let bidder: Seat
            let leader: Seat
            switch contract {
            case .splash, .plunge:
                bidder = by
                leader = by
            default:
                bidder = by
                leader = by
            }
            state.phase = .playing(bidder: bidder, current: leader, contract: contract, trump: trump, trick: .init(leader: leader))
        }
    }

    private func applyDoubles(state: inout GameState, seat: Seat, handle: DoublesHandle) throws {
        guard case .selectingDoubles(let by, let contract) = state.phase else { throw GameError.invalidPhase }
        guard seat == by else { throw GameError.notYourTurn }
        let legal = legalDoublesHandles(state: state, seat: seat)
        guard legal.contains(handle) else { throw GameError.invalidTrumpSelection }
        state.phase = .playing(bidder: by, current: by, contract: contract, trump: .doubles(handle), trick: .init(leader: by))
    }

    private func applyNelloDoubles(state: inout GameState, seat: Seat, mode: NelloDoublesMode) throws {
        guard case .selectingNelloDoubles(let by) = state.phase else { throw GameError.invalidPhase }
        guard seat == by else { throw GameError.notYourTurn }
        state.nelloDoublesMode = mode
        let contract: Contract = .marks(1, .nello)
        state.phase = .playing(bidder: by, current: by, contract: contract, trump: .nello(mode), trick: .init(leader: by))
    }

    // MARK: - Play

    private func applyPlay(state: inout GameState, seat: Seat, domino: Domino) throws {
        guard case .playing(let bidder, let current, let contract, let trump, var trick) = state.phase else { throw GameError.invalidPhase }
        guard seat == current else { throw GameError.notYourTurn }
        if state.satOutSeat == seat { throw GameError.illegalPlay }
        guard var hand = state.hands[seat], let idx = hand.firstIndex(of: domino) else { throw GameError.dominoNotInHand }

        let legal = legalPlays(state: state, seat: seat)
        guard legal.contains(domino) else { throw GameError.illegalPlay }

        hand.remove(at: idx)
        state.hands[seat] = hand

        trick.plays.append(.init(seat: seat, domino: domino))
        state.playHistory.append(.init(seat: seat, domino: domino))
        state.playedDominos.insert(domino)

        let playsPerTrick = (state.satOutSeat == nil) ? 4 : 3
        if trick.plays.count >= playsPerTrick {
            let winner = trickWinner(trick: trick, trump: trump, contract: contract)
            state.trickWinners.append(winner)
            let team = teamFor(seat: winner)
            state.tricksWon[team, default: []].append(trick.plays.map(\.domino))

            // APK-style quit-early suggestion (ported from `Game.completePlay` core conditions).
            let bidValue = Self.apkStoredBidValue(for: contract)
            let objectiveInt: Int = {
                // APK: gameObjective_m == 1 triggers points-mode behaviors.
                switch state.rules.goal {
                case .points: return 1
                case .marks: return 0
                }
            }()
            let quitEarlyFlag = apkQuitEarlySuggestion(
                state: state,
                bidder: bidder,
                nextPlayer: winner,
                contract: contract,
                highBid: bidValue,
                gameObjective: objectiveInt,
                trump: trump
            )
            state.quitEarlySuggestion = quitEarlyFlag.map { QuitEarlySuggestion(winnerFlag: $0) }

            // new trick led by winner
            let nextTrick = Trick(leader: winner)

            // end of hand after 7 tricks
            let tricksCount = (state.tricksWon[.us]?.count ?? 0) + (state.tricksWon[.them]?.count ?? 0)
            if tricksCount >= state.rules.handSize {
                // End of hand: resolve contract + scoring.
                applyEndOfHandScoring(state: &state, contract: contract, bidder: bidder)
                state.phase = .handSummary
            } else {
                state.phase = .playing(bidder: bidder, current: winner, contract: contract, trump: trump, trick: nextTrick)
            }
        } else {
            var next = current.next
            if let sat = state.satOutSeat, next == sat {
                next = next.next
            }
            state.phase = .playing(bidder: bidder, current: next, contract: contract, trump: trump, trick: trick)
        }
    }

    internal func handTrickPoints(state: GameState, team: Ruleset.Team) -> Int {
        let tricks = state.tricksWon[team] ?? []
        var count = 0
        for trick in tricks {
            for d in trick { count += d.countPoints }
        }
        return tricks.count + count
    }

    private func applyEndOfHandScoring(state: inout GameState, contract: Contract, bidder: Seat) {
        // Per-hand point value (APK `Trick.getPointValue` summed via `Game.sumPointValue`).
        // Total is always 42 across both teams.
        func handPoints(for team: Ruleset.Team) -> Int {
            let tricks = state.tricksWon[team, default: []]
            let trickPoints = tricks.count
            var countPoints = 0
            for trick in tricks {
                for d in trick { countPoints += d.countPoints }
            }
            return trickPoints + countPoints
        }

        let pointsUs = handPoints(for: .us)     // APK: `usPointValue_m`
        let pointsThem = handPoints(for: .them) // APK: `themPointValue_m`

        let bidderTeam: Ruleset.Team = teamFor(seat: bidder)

        let beforeMarksUs = state.scoreboard.marksUs
        let beforeMarksThem = state.scoreboard.marksThem

        // Marks goal + numeric points contract: award exactly one mark to whoever made the contract.
        // (This avoids relying on the APK's `updateScoreMarks` internal point-sign conventions.)
        if case .marks(let target) = state.rules.goal, case .points(let v) = contract {
            let bidderTeamPoints = (bidderTeam == .us) ? pointsUs : pointsThem
            let made = bidderTeamPoints >= v

            if bidderTeam == .us {
                if made { state.scoreboard.marksUs += 1 } else { state.scoreboard.marksThem += 1 }
            } else {
                if made { state.scoreboard.marksThem += 1 } else { state.scoreboard.marksUs += 1 }
            }

            if state.scoreboard.marksUs >= target {
                state.scoreboard.gamesUs += 1
                state.scoreboard.marksUs = 0
                state.scoreboard.marksThem = 0
            }
            if state.scoreboard.marksThem >= target {
                state.scoreboard.gamesThem += 1
                state.scoreboard.marksUs = 0
                state.scoreboard.marksThem = 0
            }

            state.lastHand = HandResult(
                bidder: bidder,
                contract: contract,
                bidderTeam: bidderTeam,
                made: made,
                pointsUs: pointsUs,
                pointsThem: pointsThem,
                marksDeltaUs: state.scoreboard.marksUs - beforeMarksUs,
                marksDeltaThem: state.scoreboard.marksThem - beforeMarksThem
            )
            return
        }

        // Nel-O: bidder plays alone and must lose every trick.
        // Scoring is mark-based: success -> bidder team +1 mark; failure -> defenders +1 mark.
        if case .marks(1, .nello) = contract {
            let made = !state.trickWinners.contains(bidder)

            switch state.rules.goal {
            case .marks(let target):
                if bidderTeam == .us {
                    if made { state.scoreboard.marksUs += 1 } else { state.scoreboard.marksThem += 1 }
                } else {
                    if made { state.scoreboard.marksThem += 1 } else { state.scoreboard.marksUs += 1 }
                }

                // Game win checks (marks objective): reaching target awards a game, then resets marks points.
                if state.scoreboard.marksUs >= target {
                    state.scoreboard.gamesUs += 1
                    state.scoreboard.marksUs = 0
                    state.scoreboard.marksThem = 0
                }
                if state.scoreboard.marksThem >= target {
                    state.scoreboard.gamesThem += 1
                    state.scoreboard.marksUs = 0
                    state.scoreboard.marksThem = 0
                }

            case .points:
                // Nel-O isn't supported under points-goal games; treat as no-op scoreboard-wise.
                break
            }

            state.lastHand = HandResult(
                bidder: bidder,
                contract: contract,
                bidderTeam: bidderTeam,
                made: made,
                pointsUs: pointsUs,
                pointsThem: pointsThem,
                marksDeltaUs: state.scoreboard.marksUs - beforeMarksUs,
                marksDeltaThem: state.scoreboard.marksThem - beforeMarksThem
            )
            return
        }

        let bidValue = Self.apkStoredBidValue(for: contract)
        let bidderIndex = bidder.rawValue

        // Port of `Game.updateScoreMarksPoints`: objective == 1 => points, else marks.
        let objectiveIsPoints: Bool = {
            switch state.rules.goal {
            case .points: return true
            case .marks: return false
            }
        }()

        // APK `usMarksPoints_m` / `themMarksPoints_m` is the objective scoreboard:
        // - points objective => these are running match points
        // - marks objective  => these are running marks
        var usObjective = objectiveIsPoints ? state.scoreboard.pointsUs : state.scoreboard.marksUs
        var themObjective = objectiveIsPoints ? state.scoreboard.pointsThem : state.scoreboard.marksThem

        var usGames = state.scoreboard.gamesUs
        var themGames = state.scoreboard.gamesThem

        let gameSize: Int = {
            switch state.rules.goal {
            case .points(let t): return t
            case .marks(let t): return t
            }
        }()

        let usWin: Bool
        if objectiveIsPoints {
            (usObjective, themObjective, usGames, themGames, usWin) = Self.apkUpdateScorePoints(
                usPointValue: pointsUs,
                themPointValue: pointsThem,
                usMarksPoints: usObjective,
                themMarksPoints: themObjective,
                usGames: usGames,
                themGames: themGames,
                highBid: bidValue,
                bidder: bidderIndex,
                gameSize: gameSize
            )
        } else {
            (usObjective, themObjective, usGames, themGames, usWin) = Self.apkUpdateScoreMarks(
                usPointValue: pointsUs,
                themPointValue: pointsThem,
                usMarksPoints: usObjective,
                themMarksPoints: themObjective,
                usGames: usGames,
                themGames: themGames,
                highBid: bidValue,
                bidder: bidderIndex,
                gameSize: gameSize
            )
        }

        if objectiveIsPoints {
            state.scoreboard.pointsUs = usObjective
            state.scoreboard.pointsThem = themObjective
        } else {
            state.scoreboard.marksUs = usObjective
            state.scoreboard.marksThem = themObjective
        }
        state.scoreboard.gamesUs = usGames
        state.scoreboard.gamesThem = themGames

        // Determine bidder success (`made`).
        // For numeric point contracts, this is purely: bidder team points >= bid value.
        // (Total hand points are 42, so a 41 contract cannot be “made” with 31 points.)
        let made: Bool = Self.didBidderMakeContract(
            contract: contract,
            bidderTeam: bidderTeam,
            pointsUs: pointsUs,
            pointsThem: pointsThem,
            apkUsWin: usWin
        )

        state.lastHand = HandResult(
            bidder: bidder,
            contract: contract,
            bidderTeam: bidderTeam,
            made: made,
            pointsUs: pointsUs,
            pointsThem: pointsThem,
            marksDeltaUs: state.scoreboard.marksUs - beforeMarksUs,
            marksDeltaThem: state.scoreboard.marksThem - beforeMarksThem
        )
    }

    internal static func didBidderMakeContract(
        contract: Contract,
        bidderTeam: Ruleset.Team,
        pointsUs: Int,
        pointsThem: Int,
        apkUsWin: Bool
    ) -> Bool {
        switch contract {
        case .points(let v):
            let bidderTeamPoints = (bidderTeam == .us) ? pointsUs : pointsThem
            return bidderTeamPoints >= v
        default:
            // Fallback to APK parity behavior for special/marks-style contracts.
            return (bidderTeam == .us) ? apkUsWin : !apkUsWin
        }
    }

    // MARK: - Test hooks

    /// Finishes the current hand immediately and computes scoring.
    /// Used by unit tests for contract resolution logic.
    internal func finishHandForTest(state: inout GameState) {
        guard case .playing(let bidder, _, let contract, _, _) = state.phase else { return }
        applyEndOfHandScoring(state: &state, contract: contract, bidder: bidder)
        state.phase = .handSummary
    }

    /// Returns updated (usMarksPoints, themMarksPoints, usGames, themGames, usWin).
    /// Port of `decoded_apk/smali/com/gmail/droid42app/Game.smali::updateScoreMarks`.
    internal static func apkUpdateScoreMarks(
        usPointValue: Int,
        themPointValue: Int,
        usMarksPoints: Int,
        themMarksPoints: Int,
        usGames: Int,
        themGames: Int,
        highBid: Int,
        bidder: Int,
        gameSize: Int
    ) -> (Int, Int, Int, Int, Bool) {
        if usPointValue == 0, themPointValue == 0 {
            return (usMarksPoints, themMarksPoints, usGames, themGames, true)
        }

        var usMP = usMarksPoints
        var themMP = themMarksPoints
        var usG = usGames
        var themG = themGames

        let firstScore = (usMP + themMP) == 0

        var usWin = true

        let rem = highBid % 42

        let bidderIsUs = (bidder == 0 || bidder == 2)

        if rem == 1 {
            // Special "low +1" band: add (highBid-1)/42 to a side based on bidder team and point sign.
            let add = (highBid - 1) / 42
            if bidderIsUs {
                if usPointValue > 0 {
                    themMP += add
                } else {
                    usMP += add
                }
                usWin = false
            } else {
                if themPointValue > 0 {
                    usMP += add
                    usWin = true
                } else {
                    themMP += add
                    usWin = false
                }
            }
        } else {
            var marksAward = 1
            var threshold = highBid

            if highBid > 42 {
                var adj = highBid
                let r = highBid % 42
                if r == 2 || r == 3 || r == 4 {
                    adj = highBid - r
                }
                // Map exact rungs to marks count (2..7), else default 1.
                marksAward = switch adj {
                case 0x54: 2   // 84
                case 0x7e: 3   // 126
                case 0xa8: 4   // 168
                case 0xd2: 5   // 210
                case 0xfc: 6   // 252
                case 0x126: 7  // 294
                default: 1
                }
                threshold = 42
            }

            if bidderIsUs {
                if themPointValue >= threshold || usWin == false {
                    // defenders win
                    themMP += marksAward
                    usWin = false
                } else {
                    usMP += marksAward
                    usWin = true
                }
            } else {
                if usPointValue >= threshold || themPointValue == 0 {
                    usMP += marksAward
                    usWin = true
                } else {
                    themMP += marksAward
                    usWin = false
                }
            }
        }

        // Bidder adjustment for stats (kept here only as parity of calculation, not persisted).
        var statBidder = bidder
        let r = highBid % 42
        if r == 2 || r == 3 {
            statBidder = (statBidder + 2) % 4
        }

        // Game win checks (marks objective): reaching gameSize awards a game, then resets marks points.
        if themMP >= gameSize {
            themG += 1
            themMP = 0
            usMP = 0
        }
        if usMP >= gameSize {
            usG += 1
            usMP = 0
            themMP = 0
        }

        _ = statBidder
        _ = firstScore

        return (usMP, themMP, usG, themG, usWin)
    }

    /// Returns updated (usMarksPoints, themMarksPoints, usGames, themGames, usWin).
    /// Port of `decoded_apk/smali/com/gmail/droid42app/Game.smali::updateScorePoints`.
    internal static func apkUpdateScorePoints(
        usPointValue: Int,
        themPointValue: Int,
        usMarksPoints: Int,
        themMarksPoints: Int,
        usGames: Int,
        themGames: Int,
        highBid: Int,
        bidder: Int,
        gameSize: Int
    ) -> (Int, Int, Int, Int, Bool) {
        if usPointValue == 0, themPointValue == 0 {
            return (usMarksPoints, themMarksPoints, usGames, themGames, true)
        }

        var usMP = usMarksPoints
        var themMP = themMarksPoints
        var usG = usGames
        var themG = themGames

        let firstScore = (usMP + themMP) == 0

        var usWin = true

        let rem = highBid % 42
        let bidderIsUs = (bidder == 0 || bidder == 2)

        if rem == 1 {
            // Add (highBid-1) points to the winner side (low+1 band).
            let add = (highBid - 1)
            if bidderIsUs {
                if usPointValue > 0 {
                    themMP += add
                    usWin = false
                } else {
                    usMP += add
                    usWin = true
                }
            } else {
                if themPointValue > 0 {
                    usMP += add
                    usWin = true
                } else {
                    themMP += add
                    usWin = false
                }
            }
        } else {
            // General scoring: distributes points with special-casing for bid normalization.
            var adj = highBid
            var threshold = highBid
            if highBid > 42 {
                let r = highBid % 42
                if r == 2 || r == 3 || r == 4 {
                    adj = highBid - r
                }
                threshold = 42
            }

            if bidderIsUs {
                if themPointValue >= threshold || usWin == false {
                    if threshold == 42 {
                        themMP += adj
                    } else {
                        themMP += themPointValue
                        usMP += usPointValue
                    }
                    usWin = false
                } else {
                    if threshold == 42 {
                        usMP += adj
                    } else {
                        usMP += usPointValue
                        themMP += themPointValue
                    }
                    usWin = true
                }
            } else {
                if usPointValue >= threshold || themPointValue == 0 {
                    if threshold == 42 {
                        usMP += adj
                    } else {
                        usMP += usPointValue
                        themMP += themPointValue
                    }
                    usWin = true
                } else {
                    if threshold == 42 {
                        themMP += adj
                    } else {
                        themMP += themPointValue
                        usMP += usPointValue
                    }
                    usWin = false
                }
            }
        }

        // Bidder adjustment for stats.
        var statBidder = bidder
        let r = highBid % 42
        if r == 2 || r == 3 {
            statBidder = (statBidder + 2) % 4
        }

        // Game win checks (points objective): must reach gameSize AND be strictly ahead.
        if themMP >= gameSize, themMP > usMP {
            themG += 1
            themMP = 0
            usMP = 0
        }
        if usMP >= gameSize, usMP > themMP {
            usG += 1
            usMP = 0
            themMP = 0
        }

        _ = statBidder
        _ = firstScore

        return (usMP, themMP, usG, themG, usWin)
    }

    private func applyAcknowledgeSummary(state: inout GameState) throws {
        guard case .handSummary = state.phase else { throw GameError.invalidPhase }
        state.lastHand = nil
        state.dealer = state.dealer.next
        startNewHand(state: &state)
    }

    // MARK: - Trick evaluation

    private func suitFor(domino: Domino, trump: Trump) -> Suit {
        if case .doubles = trump {
            // Doubles are a separate suit.
            if domino.isDouble { return .double }
        }
        if case .suit(let t) = trump, let trumpSuit = Suit(pip: t.pip) {
            // In 42, any domino containing the trump number is treated as trump.
            if domino.a == t.pip || domino.b == t.pip {
                return trumpSuit
            }
        }
        // Otherwise, suit is the "high end" of the domino.
        return Suit(pip: max(domino.a, domino.b)) ?? .blank
    }

    private func teamFor(seat: Seat) -> Ruleset.Team {
        // Partners: N+S vs E+W
        switch seat {
        case .north, .south: return .us
        case .east, .west: return .them
        }
    }

    private func specialMarksValue(for contract: Contract) -> Int {
        switch contract {
        case .low: return 1
        case .sevens: return 2
        case .splash: return 3
        case .plunge: return 4
        default: return 0
        }
    }
}
