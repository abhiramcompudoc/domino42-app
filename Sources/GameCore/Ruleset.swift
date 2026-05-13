import Foundation

public struct Ruleset: Sendable, Equatable, Codable {
    public enum DominoSet: Sendable, Equatable, Codable {
        case doubleSix
    }

    public enum GameGoal: Sendable, Equatable, Codable {
        /// “Points” match: accumulate hand points into the Pts column until `target`, then win a game.
        case points(target: Int)
        /// “Marks” match: accumulate marks into the Mk column until `target`, then win a game.
        /// This matches the APK’s marks-mode scoreboard behavior (`*_MarksPoints_m` reaching `gameSize_m`).
        case marks(target: Int)
    }

    public enum Team: Int, Sendable, Equatable, CaseIterable, Codable {
        case us = 0
        case them = 1
    }

    /// Mirrors the Android app’s visible scoreboard columns.
    public struct Scoreboard: Sendable, Equatable, Codable {
        public var pointsUs: Int
        public var pointsThem: Int
        public var marksUs: Int
        public var marksThem: Int
        public var gamesUs: Int
        public var gamesThem: Int

        public init(pointsUs: Int = 0, pointsThem: Int = 0, marksUs: Int = 0, marksThem: Int = 0, gamesUs: Int = 0, gamesThem: Int = 0) {
            self.pointsUs = pointsUs
            self.pointsThem = pointsThem
            self.marksUs = marksUs
            self.marksThem = marksThem
            self.gamesUs = gamesUs
            self.gamesThem = gamesThem
        }
    }

    public var dominoSet: DominoSet
    public var goal: GameGoal
    public var playersPerGame: Int
    public var handSize: Int

    /// Contract menu observed in APK:
    /// - numeric: 30...41 (stats schema references w30..w41)
    /// - marks: 1...7
    /// - specials: low, splash, plunge, sevens, noTrump
    public var numericBidRange: ClosedRange<Int>
    public var maxMarksBid: Int

    // APK-like option flags that affect bidding availability.
    public var allowLow: Bool
    public var allowLowForceOnly: Bool
    public var allowSevens: Bool
    public var allowSevensForceOnly: Bool
    public var allowSplash: Bool
    public var forceLastBidder: Bool
    public var allowNello: Bool
    public var allowDoubleTrump: Bool
    public var allowLowDoublesHigh: Bool
    public var allowLowDoublesLow: Bool

    public init(
        dominoSet: DominoSet = .doubleSix,
        goal: GameGoal = .points(target: 250),
        playersPerGame: Int = 4,
        handSize: Int = 7,
        numericBidRange: ClosedRange<Int> = 30...41,
        maxMarksBid: Int = 7,
        allowLow: Bool = true,
        allowLowForceOnly: Bool = false,
        allowSevens: Bool = true,
        allowSevensForceOnly: Bool = false,
        allowSplash: Bool = true,
        forceLastBidder: Bool = false,
        allowNello: Bool = false,
        allowDoubleTrump: Bool = true,
        allowLowDoublesHigh: Bool = true,
        allowLowDoublesLow: Bool = true
    ) {
        self.dominoSet = dominoSet
        self.goal = goal
        self.playersPerGame = playersPerGame
        self.handSize = handSize
        self.numericBidRange = numericBidRange
        self.maxMarksBid = maxMarksBid
        self.allowLow = allowLow
        self.allowLowForceOnly = allowLowForceOnly
        self.allowSevens = allowSevens
        self.allowSevensForceOnly = allowSevensForceOnly
        self.allowSplash = allowSplash
        self.forceLastBidder = forceLastBidder
        self.allowNello = allowNello
        self.allowDoubleTrump = allowDoubleTrump
        self.allowLowDoublesHigh = allowLowDoublesHigh
        self.allowLowDoublesLow = allowLowDoublesLow
    }

    // Back-compat initializer to avoid breaking downstream binaries that still reference the
    // pre-Nel-O symbol (SwiftPM snapshot tests can otherwise fail to link on incremental builds).
    public init(
        dominoSet: DominoSet,
        goal: GameGoal,
        playersPerGame: Int,
        handSize: Int,
        numericBidRange: ClosedRange<Int>,
        maxMarksBid: Int,
        allowLow: Bool,
        allowLowForceOnly: Bool,
        allowSevens: Bool,
        allowSevensForceOnly: Bool,
        allowSplash: Bool,
        forceLastBidder: Bool,
        allowDoubleTrump: Bool,
        allowLowDoublesHigh: Bool,
        allowLowDoublesLow: Bool
    ) {
        self.init(
            dominoSet: dominoSet,
            goal: goal,
            playersPerGame: playersPerGame,
            handSize: handSize,
            numericBidRange: numericBidRange,
            maxMarksBid: maxMarksBid,
            allowLow: allowLow,
            allowLowForceOnly: allowLowForceOnly,
            allowSevens: allowSevens,
            allowSevensForceOnly: allowSevensForceOnly,
            allowSplash: allowSplash,
            forceLastBidder: forceLastBidder,
            allowNello: false,
            allowDoubleTrump: allowDoubleTrump,
            allowLowDoublesHigh: allowLowDoublesHigh,
            allowLowDoublesLow: allowLowDoublesLow
        )
    }

    // MARK: - Presets

    /// Intersection-only rules across the external Texas 42 sources we’re using as truth:
    /// - 4-handed partnership
    /// - numeric bids 30...41
    /// - doubles-high ranking
    /// - standard honors + trick points scoring (42 total per hand)
    ///
    /// Variants (Splash/Plunge/Sevens/Low/etc, forced bid, marks-goal) are intentionally **off** by default.
    public static var texas42IntersectionDefault: Ruleset {
        Ruleset(
            goal: .points(target: 250),
            numericBidRange: 30...41,
            maxMarksBid: 7,
            allowLow: false,
            allowSevens: false,
            allowSplash: false,
            // Default per your preference: dealer is forced to open at 30 if first three pass.
            forceLastBidder: true,
            // Nel-O is a house/advanced bid; keep it optional.
            allowNello: false,
            // Doubles trump is common enough to keep available as an option; still optional.
            allowDoubleTrump: true,
            allowLowDoublesHigh: true,
            allowLowDoublesLow: true
        )
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case dominoSet
        case goal
        case playersPerGame
        case handSize
        case numericBidMin
        case numericBidMax
        case maxMarksBid
        case allowLow
        case allowLowForceOnly
        case allowSevens
        case allowSevensForceOnly
        case allowSplash
        case forceLastBidder
        case allowNello
        case allowDoubleTrump
        case allowLowDoublesHigh
        case allowLowDoublesLow
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.dominoSet = try c.decode(DominoSet.self, forKey: .dominoSet)
        // Backward compatible: older snapshots only had points-goal.
        self.goal = (try? c.decode(GameGoal.self, forKey: .goal)) ?? .points(target: 250)
        self.playersPerGame = try c.decode(Int.self, forKey: .playersPerGame)
        self.handSize = try c.decode(Int.self, forKey: .handSize)
        let min = try c.decode(Int.self, forKey: .numericBidMin)
        let max = try c.decode(Int.self, forKey: .numericBidMax)
        self.numericBidRange = min...max
        self.maxMarksBid = try c.decode(Int.self, forKey: .maxMarksBid)
        self.allowLow = try c.decodeIfPresent(Bool.self, forKey: .allowLow) ?? true
        self.allowLowForceOnly = try c.decodeIfPresent(Bool.self, forKey: .allowLowForceOnly) ?? false
        self.allowSevens = try c.decodeIfPresent(Bool.self, forKey: .allowSevens) ?? true
        self.allowSevensForceOnly = try c.decodeIfPresent(Bool.self, forKey: .allowSevensForceOnly) ?? false
        self.allowSplash = try c.decodeIfPresent(Bool.self, forKey: .allowSplash) ?? true
        self.forceLastBidder = try c.decodeIfPresent(Bool.self, forKey: .forceLastBidder) ?? false
        self.allowNello = try c.decodeIfPresent(Bool.self, forKey: .allowNello) ?? false
        self.allowDoubleTrump = try c.decodeIfPresent(Bool.self, forKey: .allowDoubleTrump) ?? true
        self.allowLowDoublesHigh = try c.decodeIfPresent(Bool.self, forKey: .allowLowDoublesHigh) ?? true
        self.allowLowDoublesLow = try c.decodeIfPresent(Bool.self, forKey: .allowLowDoublesLow) ?? true
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(dominoSet, forKey: .dominoSet)
        try c.encode(goal, forKey: .goal)
        try c.encode(playersPerGame, forKey: .playersPerGame)
        try c.encode(handSize, forKey: .handSize)
        try c.encode(numericBidRange.lowerBound, forKey: .numericBidMin)
        try c.encode(numericBidRange.upperBound, forKey: .numericBidMax)
        try c.encode(maxMarksBid, forKey: .maxMarksBid)
        try c.encode(allowLow, forKey: .allowLow)
        try c.encode(allowLowForceOnly, forKey: .allowLowForceOnly)
        try c.encode(allowSevens, forKey: .allowSevens)
        try c.encode(allowSevensForceOnly, forKey: .allowSevensForceOnly)
        try c.encode(allowSplash, forKey: .allowSplash)
        try c.encode(forceLastBidder, forKey: .forceLastBidder)
        try c.encode(allowNello, forKey: .allowNello)
        try c.encode(allowDoubleTrump, forKey: .allowDoubleTrump)
        try c.encode(allowLowDoublesHigh, forKey: .allowLowDoublesHigh)
        try c.encode(allowLowDoublesLow, forKey: .allowLowDoublesLow)
    }
}

