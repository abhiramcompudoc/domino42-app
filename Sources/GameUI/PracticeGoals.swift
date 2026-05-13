import Foundation
import GameCore

/// Stats-backed micro-goals (MVP strip in hand summary when enabled in preferences).
public enum PracticeGoals {
    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String { definition.id }
        public let definition: Definition
        public let current: Int
        public let target: Int

        public var isComplete: Bool { current >= target }
        public var fraction: Double {
            guard target > 0 else { return 0 }
            return min(1.0, Double(current) / Double(target))
        }
    }

    public struct Definition: Sendable, Equatable {
        public let id: String
        public let title: String
        public let target: Int
    }

    public static let definitions: [Definition] = [
        .init(id: "play5", title: "Play 5 complete hands", target: 5),
        .init(id: "usWins3", title: "Win 3 hands as Us", target: 3),
        .init(id: "makeBid3", title: "Make your bid 3 times", target: 3),
        .init(id: "win30", title: "Win a 30-bid as bidder", target: 1),
        .init(id: "tryNT", title: "Play a No-Trump contract as bidder", target: 1),
        .init(id: "tryMark", title: "Play a marks contract as bidder", target: 1),
        .init(id: "specialOnce", title: "Bid Low, Sevens, or Splash once", target: 1),
        .init(id: "highBidWin", title: "Make a 33+ points bid as bidder", target: 1),
        .init(id: "bidder5", title: "Finish 5 hands as the bidder", target: 5),
        .init(id: "usWins10", title: "Win 10 hands as Us", target: 10),
        .init(id: "hands20", title: "Play 20 hands total", target: 20),
        .init(id: "marksWin", title: "Win any marks hand as bidder", target: 1),
    ]

    public static func rows(stats: GameStats) -> [Row] {
        let myBidWins = stats.myBidHandHistory.filter(\.won).count
        let noTrumpGames = stats.noTrump.wins + stats.noTrump.losses
        let markGames = stats.marks.values.reduce(0) { $0 + $1.games }
        let specialGames = stats.low.games + stats.sevens.games + stats.splash.games
        let won30 = stats.numeric[30]?.wins ?? 0
        let marksWinsTotal = stats.marks.values.reduce(0) { $0 + $1.wins }
        let bidderHands = stats.myBidHandHistory.count

        return definitions.map { def in
            let cur: Int = switch def.id {
            case "play5": stats.handsPlayed
            case "usWins3", "usWins10": stats.usHandsWon
            case "makeBid3": myBidWins
            case "win30": won30
            case "tryNT": noTrumpGames
            case "tryMark": markGames
            case "specialOnce": specialGames
            case "highBidWin": stats.wonAsBidderPoints33Plus
            case "bidder5": bidderHands
            case "hands20": stats.handsPlayed
            case "marksWin": marksWinsTotal
            default: 0
            }
            return Row(definition: def, current: cur, target: def.target)
        }
    }
}
