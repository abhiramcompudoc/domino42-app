import Foundation

public struct PlayerID: Hashable, Sendable, Codable {
    public let rawValue: Int
    public init(_ rawValue: Int) { self.rawValue = rawValue }
}

public enum Seat: Int, Sendable, Codable, CaseIterable, Equatable {
    case north = 0
    case east = 1
    case south = 2
    case west = 3

    public var next: Seat { Seat(rawValue: (rawValue + 1) % 4)! }

    /// Table sides: North+South vs East+West (matches `GameEngine` scoring).
    public var rulesetTeam: Ruleset.Team {
        switch self {
        case .north, .south: return .us
        case .east, .west: return .them
        }
    }

    public var partner: Seat { Seat(rawValue: (rawValue + 2) % 4)! }

    /// Seats adjacent around the table are opponents.
    public var nextOpponent: Seat { Seat(rawValue: (rawValue + 1) % 4)! }
    public var prevOpponent: Seat { Seat(rawValue: (rawValue + 3) % 4)! }
}

public struct Trick: Sendable, Codable, Equatable {
    public struct Play: Sendable, Codable, Equatable {
        public let seat: Seat
        public let domino: Domino
        public init(seat: Seat, domino: Domino) {
            self.seat = seat
            self.domino = domino
        }
    }

    public var plays: [Play]
    public var leader: Seat

    public init(leader: Seat, plays: [Play] = []) {
        self.leader = leader
        self.plays = plays
    }

    public var isComplete: Bool { plays.count == 4 }
}

public enum Phase: Sendable, Codable, Equatable {
    case bidding(current: Seat, highest: BidState)
    case selectingMarkBidType(by: Seat, marks: Int)
    case selectingTrump(by: Seat, contract: Contract)
    case selectingDoubles(by: Seat, contract: Contract)
    case selectingNelloDoubles(by: Seat)
    case playing(bidder: Seat, current: Seat, contract: Contract, trump: Trump, trick: Trick)
    case handSummary
    case gameOver(winner: Ruleset.Team)
}

public enum NelloDoublesMode: Int, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case ownSuitHigh = 0
    case ownSuitLow = 1
    case doublesSuit = 2

    public var displayName: String {
        switch self {
        case .ownSuitHigh: return "Own suit (doubles high)"
        case .ownSuitLow: return "Own suit (doubles low)"
        case .doublesSuit: return "Doubles are their own suit"
        }
    }
}

public struct BidLogEntry: Sendable, Codable, Equatable {
    public let seat: Seat
    public let contract: Contract

    public init(seat: Seat, contract: Contract) {
        self.seat = seat
        self.contract = contract
    }
}

public struct BidState: Sendable, Equatable {
    public var bidder: Seat?
    public var contract: Contract?
    /// Auction rule (your requested behavior): once a seat passes, they are out for the rest of the auction.
    public var passedOut: Set<Seat>
    /// One-round bidding rule: seats that have already acted (bid or pass) this hand.
    public var acted: Set<Seat>

    public init(bidder: Seat? = nil, contract: Contract? = nil, passedOut: Set<Seat> = [], acted: Set<Seat> = []) {
        self.bidder = bidder
        self.contract = contract
        self.passedOut = passedOut
        self.acted = acted
    }
}

extension BidState: Codable {
    private enum CodingKeys: String, CodingKey {
        case bidder, contract, passedOut, acted, passesSinceLastBid, passed
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bidder = try c.decodeIfPresent(Seat.self, forKey: .bidder)
        contract = try c.decodeIfPresent(Contract.self, forKey: .contract)
        acted = try c.decodeIfPresent(Set<Seat>.self, forKey: .acted) ?? []
        // New format.
        if let po = try c.decodeIfPresent(Set<Seat>.self, forKey: .passedOut) {
            passedOut = po
        } else {
            // Legacy: either a Set<Seat> under `passed`, or an Int `passesSinceLastBid`.
            // We interpret legacy values as “already passed out” to keep old snapshots loadable.
            let legacySet = try c.decodeIfPresent(Set<Seat>.self, forKey: .passed) ?? []
            if !legacySet.isEmpty {
                passedOut = legacySet
            } else if let legacyCount = try c.decodeIfPresent(Int.self, forKey: .passesSinceLastBid) {
                // Best-effort: if we only have a count, assume the earliest seats in rotation passed.
                // (Only used for loading old snapshots; new games always encode `passedOut` explicitly.)
                passedOut = Set(Seat.allCases.prefix(max(0, min(4, legacyCount))))
            } else {
                passedOut = []
            }
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(bidder, forKey: .bidder)
        try c.encodeIfPresent(contract, forKey: .contract)
        try c.encode(passedOut, forKey: .passedOut)
        try c.encode(acted, forKey: .acted)
    }
}

public struct GameState: Sendable, Equatable {
    public var rules: Ruleset
    public var seed: UInt64

    public var scoreboard: Ruleset.Scoreboard

    public var hands: [Seat: [Domino]]
    public var tricksWon: [Ruleset.Team: [[Domino]]] // array of tricks, each trick is 4 dominoes

    /// Nel-O (Nello) solo-hand mode: bidder plays alone; their partner sits out.
    /// When non-nil, that seat is skipped in turn rotation and does not contribute to tricks.
    public var satOutSeat: Seat?
    public var nelloDoublesMode: NelloDoublesMode?

    /// APK parity: `Hand.leadSplash_m` (set via `Hand.setLeadSplash()` during complete-bidding for Splash/Plunge).
    /// We persist this so UI/engine can enforce any downstream constraints once fully modeled.
    public var leadSplash: Bool

    /// APK parity: `Game.quitEarly_m` + `Game.quitEarlyWinner_m`.
    /// In the reference APK this drives a UI button showing a check (likely-win) or X (likely-set) suggestion.
    /// We model it as an informational hint; play is not auto-stopped.
    public var quitEarlySuggestion: QuitEarlySuggestion?

    public var dealer: Seat
    public var phase: Phase
    public var lastHand: HandResult?

    /// Full auction history for the current hand (passes and bids), cleared on `newHand`.
    public var biddingLog: [BidLogEntry]

    /// Full per-hand play history (seat + domino), in order. Cleared on `newHand`.
    /// Needed for APK parity checks that inspect what a specific player has already played (e.g. quit-early gates).
    public var playHistory: [Trick.Play]

    /// Winner seat for each completed trick in this hand, in order. Cleared on `newHand`.
    /// Needed for solo variants like Nel-O (bidder must lose every trick).
    public var trickWinners: [Seat]

    /// All dominoes that have been played so far this hand (any seat). Cleared on `newHand`.
    /// APK parity: replaces `remainingDominos_ma[*][*].played` flags.
    public var playedDominos: Set<Domino>

    public init(rules: Ruleset, seed: UInt64, dealer: Seat = .north) {
        self.rules = rules
        self.seed = seed
        self.scoreboard = .init()
        self.hands = [:]
        self.tricksWon = [.us: [], .them: []]
        self.satOutSeat = nil
        self.nelloDoublesMode = nil
        self.leadSplash = false
        self.quitEarlySuggestion = nil
        self.dealer = dealer
        self.phase = .bidding(current: dealer.next, highest: .init())
        self.lastHand = nil
        self.biddingLog = []
        self.playHistory = []
        self.trickWinners = []
        self.playedDominos = []
    }
}

public struct QuitEarlySuggestion: Sendable, Codable, Equatable {
    /// Mirrors APK `quitEarlyWinner_m`. We don't yet bind UI meaning beyond "check vs X".
    public var winnerFlag: Bool
    public init(winnerFlag: Bool) { self.winnerFlag = winnerFlag }
}

extension GameState: Codable {
    private enum CodingKeys: String, CodingKey {
        case rules, seed, scoreboard, hands, tricksWon, satOutSeat, nelloDoublesMode, leadSplash, quitEarlySuggestion, dealer, phase, lastHand, biddingLog, playHistory, trickWinners, playedDominos
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.rules = try c.decode(Ruleset.self, forKey: .rules)
        self.seed = try c.decode(UInt64.self, forKey: .seed)
        self.scoreboard = try c.decode(Ruleset.Scoreboard.self, forKey: .scoreboard)
        self.hands = try c.decode([Seat: [Domino]].self, forKey: .hands)
        self.tricksWon = try c.decode([Ruleset.Team: [[Domino]]].self, forKey: .tricksWon)
        self.satOutSeat = try c.decodeIfPresent(Seat.self, forKey: .satOutSeat)
        self.nelloDoublesMode = try c.decodeIfPresent(NelloDoublesMode.self, forKey: .nelloDoublesMode)
        self.leadSplash = try c.decodeIfPresent(Bool.self, forKey: .leadSplash) ?? false
        self.quitEarlySuggestion = try c.decodeIfPresent(QuitEarlySuggestion.self, forKey: .quitEarlySuggestion)
        self.dealer = try c.decode(Seat.self, forKey: .dealer)
        self.phase = try c.decode(Phase.self, forKey: .phase)
        self.lastHand = try c.decodeIfPresent(HandResult.self, forKey: .lastHand)
        self.biddingLog = try c.decodeIfPresent([BidLogEntry].self, forKey: .biddingLog) ?? []
        self.playHistory = try c.decodeIfPresent([Trick.Play].self, forKey: .playHistory) ?? []
        self.trickWinners = try c.decodeIfPresent([Seat].self, forKey: .trickWinners) ?? []
        self.playedDominos = try c.decodeIfPresent(Set<Domino>.self, forKey: .playedDominos) ?? []
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(rules, forKey: .rules)
        try c.encode(seed, forKey: .seed)
        try c.encode(scoreboard, forKey: .scoreboard)
        try c.encode(hands, forKey: .hands)
        try c.encode(tricksWon, forKey: .tricksWon)
        try c.encodeIfPresent(satOutSeat, forKey: .satOutSeat)
        try c.encodeIfPresent(nelloDoublesMode, forKey: .nelloDoublesMode)
        try c.encode(leadSplash, forKey: .leadSplash)
        try c.encodeIfPresent(quitEarlySuggestion, forKey: .quitEarlySuggestion)
        try c.encode(dealer, forKey: .dealer)
        try c.encode(phase, forKey: .phase)
        try c.encodeIfPresent(lastHand, forKey: .lastHand)
        try c.encode(biddingLog, forKey: .biddingLog)
        try c.encode(playHistory, forKey: .playHistory)
        try c.encode(trickWinners, forKey: .trickWinners)
        try c.encode(playedDominos, forKey: .playedDominos)
    }
}

public struct HandResult: Sendable, Codable, Equatable {
    public let bidder: Seat
    public let contract: Contract
    public let bidderTeam: Ruleset.Team
    public let made: Bool
    public let pointsUs: Int
    public let pointsThem: Int
    public let marksDeltaUs: Int
    public let marksDeltaThem: Int
}

