import Foundation

extension GameEngine {
    /// Public so AI (and tools) can match table resolution without duplicating trump / sevens rules.
    public func winningSeat(for trick: Trick, trump: Trump, contract: Contract) -> Seat {
        trickWinner(trick: trick, trump: trump, contract: contract)
    }

    /// APK parity helper (`Trick.didPlayerFollowSuit`): returns whether the specified seat followed suit
    /// (or was void in the led suit). If the seat hasn't played in this trick yet, returns true.
    public func didPlayerFollowSuit(trick: Trick, seat: Seat, trump: Trump) -> Bool {
        guard let lead = trick.plays.first?.domino else { return true }
        let (trumpInt, doubleHandle) = apkTrumpParameters(for: trump)
        let leadSuitInt = apkDominoSuit(lead, trumpInt: trumpInt, doubleHandle: doubleHandle)

        // If the player hasn't played yet, the APK returns true.
        guard let play = trick.plays.first(where: { $0.seat == seat }) else { return true }

        // Determine if player *could* have followed from their current hand snapshot is not possible here;
        // we match the APK semantic on the trick only: played tile must be in led suit to count as "followed".
        return apkIsSuit(play.domino, trumpInt: trumpInt, suit: leadSuitInt, doubleHandle: doubleHandle)
    }

    /// APK parity helper (subset of `Trick.didPrevOppPlayTrump`): whether the previous opponent (to `seat`)
    /// has played a trump tile in the current trick. If they haven't played yet, returns false.
    public func didPrevOpponentPlayTrump(trick: Trick, seat: Seat, trump: Trump) -> Bool {
        let prevOpp = seat.prevOpponent
        return didSeatPlayTrump(trick: trick, seat: prevOpp, trump: trump)
    }

    /// APK parity helper (subset of `Trick.didNextOppPlayTrump`): whether the next opponent (to `seat`)
    /// has played a trump tile in the current trick. If they haven't played yet, returns false.
    public func didNextOpponentPlayTrump(trick: Trick, seat: Seat, trump: Trump) -> Bool {
        let nextOpp = seat.nextOpponent
        return didSeatPlayTrump(trick: trick, seat: nextOpp, trump: trump)
    }

    /// APK suit-of-led-domino helper for accurate HUD/debugging.
    /// - Returns: A `Suit` matching the APK `Domino.getSuit` / `Trick` lead-suit semantics, or `nil` if unset/unspecified.
    public func ledSuit(trick: Trick, trump: Trump) -> Suit? {
        guard let led = trick.plays.first?.domino else { return nil }
        let (trumpInt, doubleHandle) = apkTrumpParameters(for: trump)
        let suitInt = apkDominoSuit(led, trumpInt: trumpInt, doubleHandle: doubleHandle)
        return Suit(pip: suitInt)
    }

    /// APK-aligned suit for any domino under `trump` (AI / follow-suit grouping; matches trick evaluation).
    public func dominoPlaySuit(domino: Domino, trump: Trump) -> Suit {
        let (trumpInt, doubleHandle) = apkTrumpParameters(for: trump)
        let pip = apkDominoSuit(domino, trumpInt: trumpInt, doubleHandle: doubleHandle)
        return Suit(pip: pip) ?? .blank
    }

    internal func didSeatPlayTrump(trick: Trick, seat: Seat, trump: Trump) -> Bool {
        guard let play = trick.plays.first(where: { $0.seat == seat }) else { return false }
        let (trumpInt, _) = apkTrumpParameters(for: trump)
        return apkIsTrump(play.domino, trumpInt: trumpInt)
    }

    internal func trickWinner(trick: Trick, trump: Trump, contract: Contract) -> Seat {
        if contract == .sevens || contract.isMarksSevens {
            // Winner is the domino closest to 7 (tie breaks to first played).
            var best = trick.plays[0]
            var bestD = abs(best.domino.pipsTotal - 7)
            for play in trick.plays.dropFirst() {
                let d = abs(play.domino.pipsTotal - 7)
                if d < bestD {
                    best = play
                    bestD = d
                }
            }
            return best.seat
        }

        if contract.isNello {
            // Nel-O: no trump; follow-suit by higher-number suit; doubles behavior depends on chosen mode.
            let led = trick.plays[0].domino
            let ledSuit = max(led.a, led.b)
            let mode: NelloDoublesMode = {
                if case .nello(let m) = trump { return m }
                return .ownSuitLow
            }()
            var best = trick.plays[0]
            for play in trick.plays.dropFirst() {
                if nelloBeats(play.domino, best.domino, ledSuit: ledSuit, mode: mode) {
                    best = play
                }
            }
            return best.seat
        }

        let (trumpInt, doubleHandle) = apkTrumpParameters(for: trump)
        let ledSuitInt = apkDominoSuit(trick.plays[0].domino, trumpInt: trumpInt, doubleHandle: doubleHandle)
        var best = trick.plays[0]
        for play in trick.plays.dropFirst() {
            if beats(play.domino, best.domino, ledSuitInt: ledSuitInt, trump: trump) {
                best = play
            }
        }
        return best.seat
    }

    internal func nelloBeats(_ a: Domino, _ b: Domino, ledSuit: Int, mode: NelloDoublesMode) -> Bool {
        // Follow-suit is enforced in `legalPlays`, so both tiles should be in led suit unless someone is void.
        // In void case, any off-suit tile cannot win (no trump in Nel-O).
        func inLedSuit(_ d: Domino) -> Bool {
            if d.isDouble {
                switch mode {
                case .doublesSuit: return false
                case .ownSuitHigh, .ownSuitLow: return d.a == ledSuit
                }
            }
            return d.a == ledSuit || d.b == ledSuit
        }

        let aInSuit = inLedSuit(a)
        let bInSuit = inLedSuit(b)
        if aInSuit != bInSuit { return aInSuit }
        if !aInSuit, !bInSuit { return false } // tie -> first played

        // Determine "off" pip (the non-led pip).
        func offPip(_ d: Domino) -> Int {
            if d.a == ledSuit { return d.b }
            if d.b == ledSuit { return d.a }
            return max(d.a, d.b)
        }

        func rank(_ d: Domino) -> Int {
            if d.isDouble, d.a == ledSuit {
                switch mode {
                case .ownSuitLow:
                    // Double is lowest.
                    return 0
                case .ownSuitHigh:
                    // Double is highest.
                    return 8
                case .doublesSuit:
                    // Should not happen in led suit comparisons.
                    return 0
                }
            }
            // Non-double: higher off pip is higher.
            return offPip(d) + 1 // 1..7, where 7 (off=6) is highest
        }

        return rank(a) > rank(b)
    }

    internal func beats(_ a: Domino, _ b: Domino, ledSuitInt: Int, trump: Trump) -> Bool {
        // Port of the APK's comparison: Trick.calcHighValue uses Domino.getValue(trump, leadSuit).
        let (trumpInt, doubleHandle) = apkTrumpParameters(for: trump)
        return apkDominoValue(a, trumpInt: trumpInt, leadSuitInt: ledSuitInt, doubleHandle: doubleHandle) >
            apkDominoValue(b, trumpInt: trumpInt, leadSuitInt: ledSuitInt, doubleHandle: doubleHandle)
    }
}

