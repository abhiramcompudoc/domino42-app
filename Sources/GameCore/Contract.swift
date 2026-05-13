import Foundation

public enum Contract: Sendable, Codable, Equatable, Hashable {
    case pass
    case points(Int)      // numeric bids: 30...41 (observed)
    case marks(Int, MarkBidType) // 1...7 marks + type
    case low              // "BID_LOW" / "Select Bid Type" / "HIGH LOW"
    case sevens
    case splash(Int)      // APK has 5 splash strength tiers (1...5)
    case plunge
    case noTrump

    public var displayName: String {
        switch self {
        case .pass: return "Pass"
        case .points(let v): return "\(v)"
        case .marks(let m, _): return "\(m) Mark" + (m == 1 ? "" : "s")
        case .low: return "Low"
        case .sevens: return "Sevens"
        case .splash: return "Splash"
        case .plunge: return "Plunge"
        case .noTrump: return "No Trump"
        }
    }

    /// Stable key for statistics / history rows (marks collapse bid type).
    public var bidStatsKey: String {
        switch self {
        case .pass: return "Pass"
        case .points(let v): return "\(v)"
        case .marks(let m, _): return "\(m) Mark" + (m == 1 ? "" : "s")
        case .low: return "Low"
        case .sevens: return "Sevens"
        case .splash: return "Splash"
        case .plunge: return "Plunge"
        case .noTrump: return "No Trump"
        }
    }

    /// Lexicographic bid strength aligned with the reference APK (`PlayActivity.setupBidMenu` /
    /// `bidValues_ma` + `Game.completeBidding` max bid).
    ///
    /// - `primary` mirrors stored bid integers: points 30–41, marks `42 * m`, weakest splash `128`,
    ///   plunge `171`, and a synthetic value for ``noTrump`` above every menu bid.
    /// - `secondary` breaks ties in the `42 * m` band (mark bid type and ``sevens`` vs same-tier marks).
    private var apkBidKey: (Int, Int) {
        switch self {
        case .pass:
            return (0, 0)
        case .points(let v):
            return (v, 0)
        case .low:
            return (42, 0)
        case .sevens:
            // Same primary tier as `marks(2, _)` (84); sits between low and high two-mark bids.
            return (84, 1)
        case .marks(let m, let t):
            let s: Int
            switch t {
            case .low: s = 0
            case .sevens: s = 1
            case .high: s = 2
            case .nello: s = 3
            }
            return (42 * m, s)
        case .splash(let tier):
            // APK menu: `0x80` (128) then +42 each tier.
            let t = max(1, min(5, tier))
            return (128 + (t - 1) * 42, 0)
        case .plunge:
            return (171, 0)
        case .noTrump:
            // Not a separate `bidValues_ma` entry; must strictly beat every other modeled contract.
            return (297, 0)
        }
    }

    /// Dense integer suitable for `max(by:)` (e.g. AI). Ordering matches ``beats(_:)``.
    public var bidRank: Int {
        let k = apkBidKey
        // `secondary` is always small (0…2); keeps a total order without colliding with the next primary.
        return k.0 * 10 + k.1
    }

    public func beats(_ other: Contract) -> Bool {
        apkBidKey > other.apkBidKey
    }
}

extension Contract {
    public var isMarksSevens: Bool {
        if case .marks(_, let t) = self { return t == .sevens }
        return false
    }

    public var isNello: Bool {
        if case .marks(1, let t) = self { return t == .nello }
        return false
    }

    private enum CodingKeys: String, CodingKey { case kind, v, t }
    private enum Kind: String, Codable { case pass, points, marks, low, sevens, splash, plunge, noTrump }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try c.decode(Kind.self, forKey: .kind)
        switch kind {
        case .pass: self = .pass
        case .points: self = .points(try c.decode(Int.self, forKey: .v))
        case .marks:
            let m = try c.decode(Int.self, forKey: .v)
            // Back-compat: older snapshots stored marks without type.
            let t = (try? c.decode(MarkBidType.self, forKey: .t)) ?? .high
            self = .marks(m, t)
        case .low: self = .low
        case .sevens: self = .sevens
        case .splash:
            // Back-compat: older snapshots stored splash without tier.
            let tier = (try? c.decode(Int.self, forKey: .v)) ?? 1
            self = .splash(tier)
        case .plunge: self = .plunge
        case .noTrump: self = .noTrump
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .pass:
            try c.encode(Kind.pass, forKey: .kind)
        case .points(let v):
            try c.encode(Kind.points, forKey: .kind)
            try c.encode(v, forKey: .v)
        case .marks(let m, let t):
            try c.encode(Kind.marks, forKey: .kind)
            try c.encode(m, forKey: .v)
            try c.encode(t, forKey: .t)
        case .low:
            try c.encode(Kind.low, forKey: .kind)
        case .sevens:
            try c.encode(Kind.sevens, forKey: .kind)
        case .splash(let tier):
            try c.encode(Kind.splash, forKey: .kind)
            try c.encode(tier, forKey: .v)
        case .plunge:
            try c.encode(Kind.plunge, forKey: .kind)
        case .noTrump:
            try c.encode(Kind.noTrump, forKey: .kind)
        }
    }
}

public enum MarkBidType: Int, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case high = 0
    case low = 1
    case sevens = 2
    case nello = 3

    public var displayName: String {
        switch self {
        case .high: return "High"
        case .low: return "Low"
        case .sevens: return "Sevens"
        case .nello: return "Nel-O"
        }
    }
}

public enum Trump: Sendable, Codable, Equatable, Hashable {
    case suit(Suit)
    case doubles(DoublesHandle)
    case nello(NelloDoublesMode)
    case none

    public static var allSuits: [Trump] {
        Suit.allCases.map { .suit($0) }
    }

    public var displayName: String {
        switch self {
        case .none: return "No Trump"
        case .suit(let s): return s.trumpLabel
        case .doubles: return "Doubles"
        case .nello: return "No Trump"
        }
    }

    /// Shorter / clearer labels for HUD where space is tight (includes doubles handle and Nel-O mode).
    public var hudDisplayName: String {
        switch self {
        case .none: return "No Trump"
        case .suit(let s): return s.trumpLabel
        case .doubles(let h): return "Doubles (\(h.displayName))"
        case .nello(let m):
            switch m {
            case .ownSuitHigh: return "Nel-O (own high)"
            case .ownSuitLow: return "Nel-O (own low)"
            case .doublesSuit: return "Nel-O (dbl suit)"
            }
        }
    }
}

public enum DoublesHandle: Int, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case ownSuit = 0
    case high = 1
    case low = 2

    public var displayName: String {
        switch self {
        case .ownSuit: return "Own Suit"
        case .high: return "High"
        case .low: return "Low"
        }
    }
}

