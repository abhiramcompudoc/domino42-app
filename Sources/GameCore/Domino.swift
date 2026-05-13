import Foundation

public struct Domino: Hashable, Sendable, Codable {
    public let a: Int
    public let b: Int

    public init(_ a: Int, _ b: Int) {
        self.a = a
        self.b = b
    }

    public var isDouble: Bool { a == b }

    public var pipsTotal: Int { a + b }

    /// 42 "count" points for this domino.
    /// Total count points across the hand is 35 (plus 7 trick points = 42).
    public var countPoints: Int {
        // Standard 42 honors:
        // 6-4 and 5-5 are 10 each; 5-0, 4-1, 3-2 are 5 each.
        let x = normalized
        switch (x.a, x.b) {
        case (4, 6), (5, 5):
            return 10
        case (0, 5), (1, 4), (2, 3):
            return 5
        default:
            return 0
        }
    }

    public var normalized: Domino {
        if a <= b { return self }
        return Domino(b, a)
    }
}

public enum Suit: Sendable, Codable, Equatable, CaseIterable {
    case blank, one, two, three, four, five, six
    /// Doubles "suit" used when doubles are trump.
    case double

    public var pip: Int {
        switch self {
        case .blank: return 0
        case .one: return 1
        case .two: return 2
        case .three: return 3
        case .four: return 4
        case .five: return 5
        case .six: return 6
        case .double: return 7
        }
    }

    public init?(pip: Int) {
        switch pip {
        case 0: self = .blank
        case 1: self = .one
        case 2: self = .two
        case 3: self = .three
        case 4: self = .four
        case 5: self = .five
        case 6: self = .six
        case 7: self = .double
        default: return nil
        }
    }

    /// Human-readable suit name for trump HUD (e.g. “Threes”).
    public var trumpLabel: String {
        switch self {
        case .blank: return "Blanks"
        case .one: return "Ones"
        case .two: return "Twos"
        case .three: return "Threes"
        case .four: return "Fours"
        case .five: return "Fives"
        case .six: return "Sixes"
        case .double: return "Doubles"
        }
    }
}

