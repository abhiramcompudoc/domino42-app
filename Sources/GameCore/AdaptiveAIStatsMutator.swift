import Foundation

public enum AdaptiveAIEvent: Sendable, Codable, Equatable {
    case humanBid(opened: Bool, bidValue: Int?)
    case humanIllegalAttempt
    case humanBidderHandResolved(made: Bool)
    /// Human was not on the bidding team; `stoppedContract` is true when opponents failed the bid.
    case humanDefenderHandResolved(stoppedContract: Bool)
    case sessionEnded(seconds: Double, abandonedMidHand: Bool)
}

public enum AdaptiveAIStatsMutator {
    public static func apply(_ event: AdaptiveAIEvent, to stats: inout AdaptiveAIStats) {
        switch event {
        case .humanBid(let opened, let bidValue):
            stats.openRateShort.update(sample: opened ? 1 : 0)
            stats.openRateLong.update(sample: opened ? 1 : 0)
            if let v = bidValue {
                stats.avgOpenBidShort.update(sample: Double(v))
                stats.avgOpenBidLong.update(sample: Double(v))
            }

        case .humanIllegalAttempt:
            stats.illegalAttemptRateShort.update(sample: 1)
            stats.illegalAttemptRateLong.update(sample: 1)

        case .humanBidderHandResolved(let made):
            stats.handsPlayed += 1
            stats.contractsMadeRateShort.update(sample: made ? 1 : 0)
            stats.contractsMadeRateLong.update(sample: made ? 1 : 0)

        case .humanDefenderHandResolved(let stopped):
            stats.handsPlayed += 1
            stats.defenderStopRateShort.update(sample: stopped ? 1 : 0)
            stats.defenderStopRateLong.update(sample: stopped ? 1 : 0)

        case .sessionEnded(let seconds, let abandonedMidHand):
            stats.avgSessionSecondsShort.update(sample: seconds)
            stats.avgSessionSecondsLong.update(sample: seconds)
            stats.abandonMidHandRateShort.update(sample: abandonedMidHand ? 1 : 0)
            stats.abandonMidHandRateLong.update(sample: abandonedMidHand ? 1 : 0)
        }
    }
}

