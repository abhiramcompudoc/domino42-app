import Foundation

extension GameEngine {
    // MARK: - APK scoring ports (Game.smali::updateScoreMarks / updateScorePoints)

    /// APK-style stored bid integer (`highBid_m`).
    /// Evidence:
    /// - `PlayActivity.smali` initializes `bidValues_ma` (includes 42, 84, splash/plunge values)
    /// - `PlayActivity.smali::humanHighLow` applies offsets: Low `+1`, Sevens `+4`
    internal static func apkStoredBidValue(for contract: Contract) -> Int {
        // Matches the APK’s stored `highBid_m` encoding observed in `PlayActivity.uiHumanBid`:
        // mark bid types are encoded as remainder offsets (low +1, sevens +4).
        switch contract {
        case .pass:
            return 0
        case .points(let v):
            return v
        case .marks(let m, let t):
            let base = 42 * m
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
            return 297
        case .low:
            // APK: Low is selected from a base bid value 42, then `PlayActivity.humanHighLow` adds +1.
            // So the stored `highBid_m` becomes 43 (rem 1).
            return 43
        case .sevens:
            // APK: Sevens is selected from a base bid value 84, then `PlayActivity.humanHighLow` adds +4.
            // So the stored `highBid_m` becomes 88 (rem 4).
            return 88
        }
    }

    /// Returns nil if no quit-early hint should be shown; otherwise returns the APK `quitEarlyWinner_m` flag.
    ///
    /// Port of the core `quitEarly(...)` conditions in:
    /// `decoded_apk/smali/com/gmail/droid42app/Game.smali::completePlay`.
    ///
    /// Notes:
    /// - We intentionally do NOT model the Hand-dependent gates:
    ///   `Hand.haveRemainingTricksForQuitEarly()` and `Game.haveLaydownSevensHand()`.
    ///   Those require additional APK hand-state modeling and are tracked as UNKNOWN.
    func apkQuitEarlySuggestion(
        state: GameState,
        bidder: Seat,
        nextPlayer: Seat,
        contract: Contract,
        highBid: Int,
        gameObjective: Int,
        trump: Trump
    ) -> Bool? {
        let usPointValue = handTrickPoints(state: state, team: .us)
        let themPointValue = handTrickPoints(state: state, team: .them)

        let haveRemainingTricksForQuitEarly = apkHaveRemainingTricksForQuitEarly(
            state: state,
            bidder: bidder,
            trump: trump
        )
        let haveLaydownSevensHand = apkHaveLaydownSevensHand(state: state, bidder: bidder)

        let bidderIsUs = (bidder == .north || bidder == .south)
        let one = 1
        let fortyTwo = 42
        let two = 2

        // Normalize `v6` as in smali:
        // if highBid > 42:
        //   if rem == 1 -> v6 = 0 else v6 = 42
        // else v6 = highBid
        let v6: Int = {
            if highBid > fortyTwo {
                let r = highBid % fortyTwo
                return (r == one) ? 0 : fortyTwo
            }
            return highBid
        }()

        if bidderIsUs {
            let v7 = (fortyTwo - v6) - usPointValue
            let v9 = v6 - themPointValue

            // quitEarly(true) block (check icon in APK) — exact condition port.
            if v7 < 0, gameObjective == 0 { return true }
            if v7 < 0, highBid >= fortyTwo, gameObjective == 1 { return true }
            if (highBid % fortyTwo) == 1, themPointValue > 0 { return true }

            // quitEarly(false) block (X icon) — partial port; skips Hand/laydown gates.
            if (highBid % fortyTwo) != 1 {
                if usPointValue >= v6, gameObjective == 0 { return false }
                if nextPlayer == bidder, (highBid % fortyTwo) == 0, haveRemainingTricksForQuitEarly {
                    return false
                }
                if nextPlayer == bidder, (highBid % fortyTwo) == two, haveLaydownSevensHand {
                    return false
                }
            }
            _ = v9
            return nil
        } else {
            let v7 = (fortyTwo - v6) - themPointValue
            let v9 = v6 - usPointValue

            // quitEarly(false) in this branch (since `v0` is 0 here in smali).
            if v7 < 0, gameObjective == 0 { return false }
            if v7 < 0, highBid >= fortyTwo, gameObjective == 1 { return false }
            if (highBid % fortyTwo) == 1, usPointValue > 0 { return false }

            // quitEarly(true) block in this branch (smali uses `v3` == 1).
            if (highBid % fortyTwo) != 1 {
                if themPointValue >= v6, gameObjective == 0 { return true }
                if nextPlayer == bidder, (highBid % fortyTwo) == 0, haveRemainingTricksForQuitEarly {
                    return true
                }
                if nextPlayer == bidder, (highBid % fortyTwo) == two, haveLaydownSevensHand {
                    return true
                }
            }
            _ = v9
            return nil
        }
    }

    /// Port of `Game.smali::haveLaydownSevensHand` using our hand representation.
    /// - Returns: true iff for every distance threshold 0..8, no other seat has more "close-to-seven" tiles than the bidder.
    func apkHaveLaydownSevensHand(state: GameState, bidder: Seat) -> Bool {
        guard bidder.rawValue < 4 else { return false }
        for dist in 0...8 {
            var counts: [Seat: Int] = [:]
            for s in Seat.allCases {
                let hand = state.hands[s] ?? []
                let c = hand.reduce(0) { acc, d in
                    let sum = d.a + d.b
                    let delta = abs(sum - 7)
                    return acc + (delta <= dist ? 1 : 0)
                }
                counts[s] = c
            }
            let b = counts[bidder] ?? 0
            for s in Seat.allCases where s != bidder {
                if (counts[s] ?? 0) > b { return false }
            }
        }
        return true
    }

    /// Port of `Hand.smali::haveRemainingTricksForQuitEarly` using information available in our engine.
    ///
    /// NOTE: The APK also requires `haveAllTrumpAndDouble()` and checks trump-left using a global remaining-dominos table.
    /// We approximate that as:
    /// - bidder must still have >= 2 tiles
    /// - bidder still holds all unplayed trump tiles (APK `numOfTrump == numOfTrumpLeft`)
    func apkHaveRemainingTricksForQuitEarly(state: GameState, bidder: Seat, trump: Trump) -> Bool {
        let hand = state.hands[bidder] ?? []
        if hand.count < 2 { return false }

        let (trumpInt, doubleHandle) = apkTrumpParameters(for: trump)
        if !apkBidderHasAllTrumpLeft(state: state, bidder: bidder, trumpInt: trumpInt) { return false }

        // Port `haveAllTrumpAndDouble` with "high-equivalent" allowance using remaining-domino knowledge.
        // NOTE: This is still partial vs APK because our "remaining dominos" uses a global played set
        // and does not track the APK's per-suit arrays beyond exact membership.
        let allTrumpAndDoubleOrHighEq = hand.allSatisfy { d in
            if apkIsTrump(d, trumpInt: trumpInt) { return true }
            if d.isDouble { return true }
            let suit = apkDominoSuit(d, trumpInt: trumpInt, doubleHandle: doubleHandle)
            return apkIsDominoHighEquivalent(
                candidate: d,
                suit: suit,
                hand: hand,
                played: state.playedDominos,
                trumpInt: trumpInt,
                doubleHandle: doubleHandle
            )
        }
        return allTrumpAndDoubleOrHighEq
    }

    /// Returns true iff every unplayed trump tile is in the bidder's hand.
    /// This is a direct, engine-friendly equivalent of APK `numOfTrump == numOfTrumpLeft`.
    func apkBidderHasAllTrumpLeft(state: GameState, bidder: Seat, trumpInt: Int) -> Bool {
        if trumpInt == 7 { return true } // no-trump: vacuously true
        let hand = state.hands[bidder] ?? []
        let played = state.playedDominos

        for d in Self.apkAllDominos() {
            if played.contains(d) { continue }
            if apkIsTrump(d, trumpInt: trumpInt) {
                if !hand.contains(d) { return false }
            }
        }
        return true
    }

    /// Port of `Hand.isDominoHighEquivalent(Domino, suit)` using our unplayed set.
    /// Suit must be 0...7 (7 == doubles suit in doubles-trump own-suit mode).
    func apkIsDominoHighEquivalent(
        candidate: Domino,
        suit: Int,
        hand: [Domino],
        played: Set<Domino>,
        trumpInt: Int,
        doubleHandle: ApkDoubleHandle
    ) -> Bool {
        if suit >= 8 { return false }

        let candValue = apkDominoValue(candidate, trumpInt: trumpInt, leadSuitInt: suit, doubleHandle: doubleHandle)

        for d in Self.apkDominosInSuit(suit: suit) {
            if played.contains(d) { continue }
            if hand.contains(d) { continue }
            let v = apkDominoValue(d, trumpInt: trumpInt, leadSuitInt: suit, doubleHandle: doubleHandle)
            if v > candValue {
                // If this suit is trump suit, any higher unplayed tile means candidate is not high-equivalent.
                if Self.apkIsSuitTrump(suit: suit, trumpInt: trumpInt) { return false }
                // If the higher tile is not trump, candidate is not high-equivalent.
                if !apkIsTrump(d, trumpInt: trumpInt) { return false }
            }
        }
        return true
    }

    internal static func apkIsSuitTrump(suit: Int, trumpInt: Int) -> Bool {
        if trumpInt == 7 { return false }
        if trumpInt == 8 { return suit == 7 }
        return suit == trumpInt
    }

    /// APK remainingDominos_ma equivalent: 7 dominos per suit index.
    /// - suit 0...6: all dominos containing that pip (suit, 0...6)
    /// - suit 7: doubles (0-0...6-6)
    internal static func apkDominosInSuit(suit: Int) -> [Domino] {
        if suit == 7 {
            return (0...6).map { Domino($0, $0) }
        }
        guard (0...6).contains(suit) else { return [] }
        return (0...6).map { Domino(suit, $0).normalized }
    }

    internal static func apkAllDominos() -> [Domino] {
        var out: [Domino] = []
        out.reserveCapacity(28)
        for a in 0...6 {
            for b in a...6 {
                out.append(Domino(a, b).normalized)
            }
        }
        return out
    }

    /// Test-only bridge for validating the APK high-equivalent port.
    /// Avoids exposing the private `ApkDoubleHandle` type outside this file.
    internal func apkIsDominoHighEquivalentForTest(
        candidate: Domino,
        suit: Int,
        hand: [Domino],
        played: Set<Domino>,
        trumpInt: Int,
        doubleHandleRaw: Int
    ) -> Bool {
        let dh: ApkDoubleHandle = switch doubleHandleRaw {
        case 1: .high
        case 2: .low
        default: .ownSuit
        }
        return apkIsDominoHighEquivalent(
            candidate: candidate,
            suit: suit,
            hand: hand,
            played: played,
            trumpInt: trumpInt,
            doubleHandle: dh
        )
    }
}

