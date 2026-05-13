import Foundation
import GameCore

public enum CoachingCategory: String, Sendable, Codable, Equatable {
    case auction
    case contract
    case defense
    case scoring
}

/// How specific the message is (higher = more “answer-adjacent”; keep low during live play).
public enum CoachingSpoilerTier: Int, Sendable, Codable, Equatable, Comparable {
    case none = 0
    case light = 1
    case direct = 2

    public static func < (lhs: CoachingSpoilerTier, rhs: CoachingSpoilerTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct CoachingMessage: Sendable, Equatable {
    public var text: String
    public var category: CoachingCategory
    public var spoilerTier: CoachingSpoilerTier

    public init(text: String, category: CoachingCategory, spoilerTier: CoachingSpoilerTier) {
        self.text = text
        self.category = category
        self.spoilerTier = spoilerTier
    }
}

/// Short coaching lines tied to outcomes and table-visible facts (no ML).
public enum CoachTips {
    /// Legacy single string for minimal call sites.
    public static func handSummaryTipIfAny(last: HandResult) -> String? {
        handSummaryMessages(last: last).first?.text
    }

    public static func handSummaryMessages(last: HandResult) -> [CoachingMessage] {
        var out: [CoachingMessage] = []

        switch last.contract {
        case .noTrump:
            out.append(.init(
                text: "No-trump (follow-me): follow the led suit; in that suit the double is strongest with no trump override.",
                category: .contract,
                spoilerTier: .light
            ))
        default:
            break
        }

        if !last.made {
            out.append(.init(
                text: "They set the contract—note which count dominoes moved before the next auction.",
                category: .defense,
                spoilerTier: .none
            ))
        } else if last.bidderTeam == .us {
            out.append(.init(
                text: "Bid made—small edges in count and trump control add up across a whole match.",
                category: .scoring,
                spoilerTier: .none
            ))
        }

        if last.marksDeltaUs != 0 || last.marksDeltaThem != 0 {
            out.append(.init(
                text: "Marks swings punish thin contracts; revisit risk when the auction gets loud.",
                category: .scoring,
                spoilerTier: .light
            ))
        }

        return out.sorted { $0.spoilerTier < $1.spoilerTier }
    }

    /// After a completed trick: only public tiles and trump/contract context.
    public static func trickRecapMessages(
        trick: Trick,
        trump: Trump,
        contract: Contract
    ) -> [CoachingMessage] {
        guard trick.isComplete else { return [] }
        var out: [CoachingMessage] = []

        let trumpLabel = trump.displayName
        out.append(.init(
            text: "Trick complete on \(contract.displayName) · \(trumpLabel). Count who captured 5s and 10s—they steer the race.",
            category: .defense,
            spoilerTier: .none
        ))

        if contract == .noTrump || trump == .none {
            out.append(.init(
                text: "Follow-me rewards suit discipline: losing the lead early is costly.",
                category: .contract,
                spoilerTier: .light
            ))
        }

        return out.sorted { $0.spoilerTier < $1.spoilerTier }
    }
}
