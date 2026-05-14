import Foundation
import GameCore

/// One row of bidding-side features for offline dataset builds (no hidden info beyond that seat’s hand).
public struct BiddingFeatureRow: Sendable, Codable, Equatable {
    public var step: Int
    public var seat: Int
    public var contractSummary: String
    public var bidNumeric: Int?
    public var handPipTotal: Int
    public var doublesInHand: Int
    public var maxSuitTouches: Int
    public var evaluatorTrumpLen: Int
    public var evaluatorHasTrumpDouble: Bool
    public var estimateMake30: Double
}

/// Export simple bidding features while replaying a [`GameTrace`].
public enum TraceFeatureExporter {
    public static func biddingRows(from trace: GameTrace, engine: GameEngine = GameEngine()) throws -> [BiddingFeatureRow] {
        var st = trace.initial.state
        var rows: [BiddingFeatureRow] = []
        var step = 0
        for a in trace.actions {
            if case .bid(let seat, let contract) = a {
                let hand = st.hands[seat] ?? []
                let total = hand.reduce(0) { $0 + $1.pipsTotal }
                let doubles = hand.filter(\.isDouble).count
                var suitCounts: [Suit: Int] = [:]
                for d in hand {
                    if let s = Suit(pip: max(d.a, d.b)) {
                        suitCounts[s, default: 0] += 1
                    }
                }
                let maxSuit = suitCounts.values.max() ?? 0
                let ev = BidEvaluator(hand: hand)
                let e = ev.likelyTrumpSuit()
                let num: Int? = {
                    if case .points(let v) = contract { return v }
                    return nil
                }()
                rows.append(
                    BiddingFeatureRow(
                        step: step,
                        seat: seat.rawValue,
                        contractSummary: String(describing: contract),
                        bidNumeric: num,
                        handPipTotal: total,
                        doublesInHand: doubles,
                        maxSuitTouches: maxSuit,
                        evaluatorTrumpLen: e.trumpLength,
                        evaluatorHasTrumpDouble: e.hasDouble,
                        estimateMake30: ev.estimateMakeProbability(bidValue: 30)
                    )
                )
                step += 1
            }
            try engine.reduce(state: &st, action: a)
        }
        return rows
    }
}
