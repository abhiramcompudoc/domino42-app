import Foundation

extension GameEngine {
    // MARK: - APK-compatible trick values

    enum ApkDoubleHandle: Int {
        case ownSuit = 0
        case high = 1
        case low = 2
    }

    func apkTrumpParameters(for trump: Trump) -> (trumpInt: Int, doubleHandle: ApkDoubleHandle) {
        switch trump {
        case .none:
            return (7, .ownSuit) // `isTrump(7)` is always false in the APK.
        case .nello:
            return (7, .ownSuit)
        case .suit(let s):
            return (s.pip, .ownSuit)
        case .doubles(let h):
            // In the APK, doubles-trump uses `trump_m == 7` and the chosen handle is stored separately.
            let dh: ApkDoubleHandle
            switch h {
            case .ownSuit: dh = .ownSuit
            case .high: dh = .high
            case .low: dh = .low
            }
            // APK Domino.isTrump: when trump == 8, any double is trump.
            return (8, dh)
        }
    }

    func apkIsTrump(_ d: Domino, trumpInt: Int) -> Bool {
        if trumpInt == 7 { return false }
        if trumpInt == 8 { return d.isDouble } // Not used in our mapping but matches APK.
        return d.a == trumpInt || d.b == trumpInt
    }

    func apkIsSuit(_ d: Domino, trumpInt: Int, suit: Int, doubleHandle: ApkDoubleHandle) -> Bool {
        // Port of Domino.isSuit(trump, suit)
        if apkIsTrump(d, trumpInt: trumpInt) {
            if trumpInt == 8 { return suit == 7 }
            return trumpInt == suit
        }
        if d.isDouble {
            // In the APK, treating doubles as a separate "doubles suit" only happens in doubles-trump.
            // For ordinary suit/no-trump hands, doubles follow their pip suit (e.g., 2-2 follows twos).
            if trumpInt == 8, doubleHandle == .ownSuit {
                return suit == 7
            }
            return d.a == suit
        }
        return d.a == suit || d.b == suit
    }

    func apkDominoSuit(_ d: Domino, trumpInt: Int, doubleHandle: ApkDoubleHandle) -> Int {
        // Port of Domino.getSuit(trump), with suit-trump follow semantics:
        // Under suit trump, a trump tile's suit for lead/follow is trump (must follow in trump),
        // not the non-trump high pip (e.g. blanks trump + lead 0-5 → follow blanks, not fives).
        if trumpInt == 8 {
            switch doubleHandle {
            case .high, .low:
                return apkIsTrump(d, trumpInt: trumpInt) ? trumpInt : max(d.a, d.b)
            case .ownSuit:
                if d.isDouble { return 7 }
                return max(d.a, d.b)
            }
        }
        if trumpInt != 7, apkIsTrump(d, trumpInt: trumpInt) {
            return trumpInt
        }
        return max(d.a, d.b)
    }

    func apkDominoValue(_ d: Domino, trumpInt: Int, leadSuitInt: Int, doubleHandle: ApkDoubleHandle) -> Int {
        // Port of Domino.getValue(trump, leadSuit)
        let low = min(d.a, d.b)
        let high = max(d.a, d.b)

        if apkIsTrump(d, trumpInt: trumpInt) {
            var v = 7
            if d.isDouble {
                // Standard 42: double is highest in its suit (including in trump suit).
                // Exception: in doubles-trump (`trumpInt == 8`), doubles are ranked by their pip (6-6..0-0),
                // and no-trump variants may invert or special-case via `doubleHandle`.
                if trumpInt == 8 {
                    // Doubles-trump: in Own Suit mode, doubles are ranked by their pip.
                    // In High/Low handle modes, doubles are equal-strength trump (tie breaks to first played).
                    v = (doubleHandle == .ownSuit) ? high : 7
                } else if doubleHandle == .ownSuit {
                    v = 7
                }
            } else {
                v = low
                if trumpInt == low { v = high }
            }
            return v + 8
        }

        if apkIsSuit(d, trumpInt: trumpInt, suit: leadSuitInt, doubleHandle: doubleHandle) {
            var v = 7
            if d.isDouble {
                switch doubleHandle {
                case .ownSuit:
                    // Standard 42: double is highest in its suit.
                    // In doubles-trump, doubles are a separate suit handled above by `apkIsTrump`.
                    v = 7
                case .high:
                    break
                case .low:
                    v = -1
                }
            } else {
                v = low
                if leadSuitInt == low { v = high }
            }
            return v
        }

        // Off-suit
        if d.isDouble {
            switch doubleHandle {
            case .ownSuit:
                // Count down from -3 as suit gets closer to 6.
                var v = -3
                var s = 6
                while s > high { v -= 1; s -= 1 }
                return v
            case .high:
                return -2
            case .low:
                return -10
            }
        } else {
            var v = -3
            var s = 6
            while s > low { v -= 1; s -= 1 }
            return v
        }
    }

    /// Whether `domino` counts as a trump tile under `trump` (matches trick evaluation / APK `isTrump`).
    public func isDominoTrump(_ domino: Domino, trump: Trump) -> Bool {
        let (trumpInt, _) = apkTrumpParameters(for: trump)
        return apkIsTrump(domino, trumpInt: trumpInt)
    }
}

