import Foundation
import GameCore

/// Short, post-decision explanations for AI seats using **public** table facts only (no hidden hands).
public enum AIRationale {
    public static func afterBid(seat: Seat, contract: Contract, bidState: BidState) -> String {
        let seatName = Self.seatLabel(seat)
        switch contract {
        case .pass:
            if bidState.contract == nil {
                return "\(seatName) passed with no contract on the table yet."
            }
            if let high = bidState.contract, let who = bidState.bidder {
                return "\(seatName) passed, leaving \(Self.seatLabel(who))’s \(high.displayName) as the high bid."
            }
            return "\(seatName) passed."
        case .points(let v):
            if let high = bidState.contract, let who = bidState.bidder, high != contract {
                return "\(seatName) raised to \(v) over \(Self.seatLabel(who))’s \(high.displayName)."
            }
            return "\(seatName) opened the auction at \(v)."
        case .marks(let m, let t):
            return "\(seatName) bid \(m) marks (\(t.displayName))."
        case .low:
            return "\(seatName) took the Low contract."
        case .sevens:
            return "\(seatName) bid Sevens."
        case .splash:
            return "\(seatName) bid Splash."
        case .plunge:
            return "\(seatName) bid Plunge."
        case .noTrump:
            return "\(seatName) bid Follow-me (no trump)."
        }
    }

    public static func afterTrumpChoice(contract: Contract, trump: Trump) -> String {
        switch trump {
        case .none:
            return "Named follow-me (no trump) after \(contract.displayName)."
        case .suit(let s):
            return "Named \(s.trumpLabel.lowercased()) trump after \(contract.displayName)."
        case .doubles(let handle):
            return "Named doubles trump (\(handle.displayName)) after \(contract.displayName)."
        case .nello:
            return "Configured Nel-O doubles handling after \(contract.displayName)."
        }
    }

    public static func afterDoublesHandle(_ handle: DoublesHandle) -> String {
        switch handle {
        case .high:
            return "Chose doubles-high for doubles as trump."
        case .low:
            return "Chose doubles-low for doubles as trump."
        case .ownSuit:
            return "Kept doubles on their own suit."
        }
    }

    public static func afterNelloDoublesMode(_ mode: NelloDoublesMode) -> String {
        "Selected doubles mode: \(mode.displayName)."
    }

    public static func afterMarkBidType(_ type: MarkBidType) -> String {
        "Chose \(type.displayName) for the marks ladder."
    }

    public static func afterPlay(seat: Seat, domino: Domino, contract: Contract, trump: Trump, trick: Trick) -> String {
        let who = Self.seatLabel(seat)
        let tile = "\(domino.a)-\(domino.b)"
        let trumpPhrase: String = {
            switch trump {
            case .none: return "follow-me"
            case .suit(let s): return "\(s.trumpLabel.lowercased()) trump"
            case .doubles: return "doubles trump"
            case .nello: return "Nel-O"
            }
        }()
        if trick.plays.count == 1 {
            return "\(who) led \(tile) on \(contract.displayName) (\(trumpPhrase))."
        }
        return "\(who) played \(tile) (\(trick.plays.count) of 4 on this trick)."
    }

    private static func seatLabel(_ seat: Seat) -> String {
        switch seat {
        case .north: return "North"
        case .east: return "East"
        case .south: return "South"
        case .west: return "West"
        }
    }
}
