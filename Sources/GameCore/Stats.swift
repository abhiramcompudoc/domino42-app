import Foundation

public struct MyBidHandRecord: Sendable, Codable, Equatable {
    public let key: String
    public let won: Bool

    public init(key: String, won: Bool) {
        self.key = key
        self.won = won
    }
}

public struct ContractStats: Sendable, Codable, Equatable {
    public var wins: Int
    public var losses: Int

    public init(wins: Int = 0, losses: Int = 0) {
        self.wins = wins
        self.losses = losses
    }

    public var games: Int { wins + losses }
    public var winRate: Double { games == 0 ? 0 : Double(wins) / Double(games) }
}

public struct GameStats: Sendable, Codable, Equatable {
    public var handsPlayed: Int
    public var usHandsWon: Int
    public var themHandsWon: Int

    public var numeric: [Int: ContractStats]          // 30..41
    public var marks: [Int: ContractStats]            // 1..7
    public var low: ContractStats
    public var sevens: ContractStats
    public var splash: ContractStats
    public var plunge: ContractStats
    public var noTrump: ContractStats

    /// Chronological human-bidder outcomes for filtered “last N hands” stats views.
    public var myBidHandHistory: [MyBidHandRecord]

    /// Human was high bidder on points ≥ 33 and made the contract.
    public var wonAsBidderPoints33Plus: Int
    /// Human was high bidder on points ≥ 33 and was set.
    public var setAsBidderPoints33Plus: Int

    public init() {
        self.handsPlayed = 0
        self.usHandsWon = 0
        self.themHandsWon = 0
        self.numeric = [:]
        self.marks = [:]
        self.low = .init()
        self.sevens = .init()
        self.splash = .init()
        self.plunge = .init()
        self.noTrump = .init()
        self.myBidHandHistory = []
        self.wonAsBidderPoints33Plus = 0
        self.setAsBidderPoints33Plus = 0
    }

    public mutating func clearAll() {
        self = .init()
    }

    public mutating func record(contract: Contract, didWin: Bool) {
        func bump(_ s: inout ContractStats) {
            if didWin { s.wins += 1 } else { s.losses += 1 }
        }
        switch contract {
        case .points(let v):
            var s = numeric[v, default: .init()]
            bump(&s)
            numeric[v] = s
        case .marks(let m, _):
            var s = marks[m, default: .init()]
            bump(&s)
            marks[m] = s
        case .low: bump(&low)
        case .sevens: bump(&sevens)
        case .splash: bump(&splash)
        case .plunge: bump(&plunge)
        case .noTrump: bump(&noTrump)
        case .pass:
            break
        }
    }
}

extension GameStats {
    private enum CodingKeys: String, CodingKey {
        case handsPlayed, usHandsWon, themHandsWon
        case numeric, marks, low, sevens, splash, plunge, noTrump
        case myBidHandHistory
        case wonAsBidderPoints33Plus, setAsBidderPoints33Plus
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.handsPlayed = try c.decodeIfPresent(Int.self, forKey: .handsPlayed) ?? 0
        self.usHandsWon = try c.decodeIfPresent(Int.self, forKey: .usHandsWon) ?? 0
        self.themHandsWon = try c.decodeIfPresent(Int.self, forKey: .themHandsWon) ?? 0
        self.numeric = try c.decodeIfPresent([Int: ContractStats].self, forKey: .numeric) ?? [:]
        self.marks = try c.decodeIfPresent([Int: ContractStats].self, forKey: .marks) ?? [:]
        self.low = try c.decodeIfPresent(ContractStats.self, forKey: .low) ?? .init()
        self.sevens = try c.decodeIfPresent(ContractStats.self, forKey: .sevens) ?? .init()
        self.splash = try c.decodeIfPresent(ContractStats.self, forKey: .splash) ?? .init()
        self.plunge = try c.decodeIfPresent(ContractStats.self, forKey: .plunge) ?? .init()
        self.noTrump = try c.decodeIfPresent(ContractStats.self, forKey: .noTrump) ?? .init()
        self.myBidHandHistory = try c.decodeIfPresent([MyBidHandRecord].self, forKey: .myBidHandHistory) ?? []
        self.wonAsBidderPoints33Plus = try c.decodeIfPresent(Int.self, forKey: .wonAsBidderPoints33Plus) ?? 0
        self.setAsBidderPoints33Plus = try c.decodeIfPresent(Int.self, forKey: .setAsBidderPoints33Plus) ?? 0
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(handsPlayed, forKey: .handsPlayed)
        try c.encode(usHandsWon, forKey: .usHandsWon)
        try c.encode(themHandsWon, forKey: .themHandsWon)
        try c.encode(numeric, forKey: .numeric)
        try c.encode(marks, forKey: .marks)
        try c.encode(low, forKey: .low)
        try c.encode(sevens, forKey: .sevens)
        try c.encode(splash, forKey: .splash)
        try c.encode(plunge, forKey: .plunge)
        try c.encode(noTrump, forKey: .noTrump)
        try c.encode(myBidHandHistory, forKey: .myBidHandHistory)
        try c.encode(wonAsBidderPoints33Plus, forKey: .wonAsBidderPoints33Plus)
        try c.encode(setAsBidderPoints33Plus, forKey: .setAsBidderPoints33Plus)
    }
}

