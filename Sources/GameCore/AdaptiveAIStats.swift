import Foundation

/// Long-memory, bounded, offline-only learning state for a single profile.
/// Stores aggregates (EMAs/counters) rather than raw hand histories.
public struct AdaptiveAIStats: Sendable, Codable, Equatable {
    public struct EMA: Sendable, Codable, Equatable {
        public var alpha: Double
        public var value: Double
        public var isInitialized: Bool

        public init(alpha: Double, value: Double = 0, isInitialized: Bool = false) {
            self.alpha = alpha
            self.value = value
            self.isInitialized = isInitialized
        }

        public mutating func update(sample: Double) {
            if !isInitialized {
                value = sample
                isInitialized = true
                return
            }
            value = alpha * sample + (1 - alpha) * value
        }
    }

    // MARK: - Bidding aggregates

    public var openRateShort: EMA
    public var openRateLong: EMA
    public var avgOpenBidShort: EMA
    public var avgOpenBidLong: EMA
    public var jumpBidRateShort: EMA
    public var jumpBidRateLong: EMA

    // MARK: - Play aggregates

    public var illegalAttemptRateShort: EMA
    public var illegalAttemptRateLong: EMA

    // MARK: - Outcomes

    public var handsPlayed: Int
    public var contractsMadeRateShort: EMA
    public var contractsMadeRateLong: EMA

    // MARK: - Engagement

    public var abandonMidHandRateShort: EMA
    public var abandonMidHandRateLong: EMA
    public var avgSessionSecondsShort: EMA
    public var avgSessionSecondsLong: EMA

    /// When the human is on the **non-bidding** team, how often the contract is stopped (`!made`).
    public var defenderStopRateShort: EMA
    public var defenderStopRateLong: EMA

    public init() {
        // Short-term reacts faster; long-term is stable.
        self.openRateShort = EMA(alpha: 0.25)
        self.openRateLong = EMA(alpha: 0.05)
        self.avgOpenBidShort = EMA(alpha: 0.25)
        self.avgOpenBidLong = EMA(alpha: 0.05)
        self.jumpBidRateShort = EMA(alpha: 0.25)
        self.jumpBidRateLong = EMA(alpha: 0.05)

        self.illegalAttemptRateShort = EMA(alpha: 0.35)
        self.illegalAttemptRateLong = EMA(alpha: 0.07)

        self.handsPlayed = 0
        self.contractsMadeRateShort = EMA(alpha: 0.2)
        self.contractsMadeRateLong = EMA(alpha: 0.04)

        self.abandonMidHandRateShort = EMA(alpha: 0.25)
        self.abandonMidHandRateLong = EMA(alpha: 0.05)
        self.avgSessionSecondsShort = EMA(alpha: 0.2)
        self.avgSessionSecondsLong = EMA(alpha: 0.04)

        self.defenderStopRateShort = EMA(alpha: 0.28)
        self.defenderStopRateLong = EMA(alpha: 0.06)
    }
}

/// Persisted container for all profiles.
public struct AdaptiveAIStoreSnapshot: Sendable, Codable, Equatable {
    public var version: Int
    public var activeProfileID: UUID
    public var profiles: [PlayerProfile]
    public var statsByProfileID: [UUID: AdaptiveAIStats]

    public init(
        version: Int = 1,
        activeProfileID: UUID,
        profiles: [PlayerProfile],
        statsByProfileID: [UUID: AdaptiveAIStats]
    ) {
        self.version = version
        self.activeProfileID = activeProfileID
        self.profiles = profiles
        self.statsByProfileID = statsByProfileID
    }

    public static func freshDefault() -> AdaptiveAIStoreSnapshot {
        let p = PlayerProfile(name: "Default")
        return AdaptiveAIStoreSnapshot(
            activeProfileID: p.id,
            profiles: [p],
            statsByProfileID: [p.id: AdaptiveAIStats()]
        )
    }
}

