import Foundation
@testable import GameCore

/// Decodes `APK_RUN_LOG_FORMAT.md` JSON into something we can replay/diff.
struct ApkRunLog: Codable, Equatable {
    var version: Int
    var game: Game
    var steps: [Step]?
    var actions: [ApkAction]?

    struct Game: Codable, Equatable {
        var seed: UInt64?
        var dealer: SeatCodable?
        var rules: Ruleset?
        var initialHands: [SeatCodable: [DominoCodable]]?
    }

    struct Step: Codable, Equatable {
        var idx: Int
        var action: ApkAction
        var expect: Expectation?
    }

    struct Expectation: Codable, Equatable {
        var phase: String?
        var currentSeat: SeatCodable?
        var contract: String?
        var trump: String?
        var trick: TrickExpectation?
        var legalPlays: [DominoCodable]?
    }

    struct TrickExpectation: Codable, Equatable {
        var leader: SeatCodable?
        var plays: [String]? // "south:6-4"
    }

    enum ApkAction: Codable, Equatable {
        case newHand
        case bid(seat: SeatCodable, contract: String)
        case selectMarkBidType(seat: SeatCodable, type: String)
        case selectTrump(seat: SeatCodable, trump: String)
        case selectDoubles(seat: SeatCodable, handle: String)
        case play(seat: SeatCodable, domino: DominoCodable)
        case acknowledgeHandSummary

        private enum CodingKeys: String, CodingKey { case type, seat, contract, trump, handle, domino }

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let type = try c.decode(String.self, forKey: .type)
            switch type {
            case "newHand":
                self = .newHand
            case "bid":
                self = .bid(seat: try c.decode(SeatCodable.self, forKey: .seat),
                            contract: try c.decode(String.self, forKey: .contract))
            case "selectMarkBidType":
                self = .selectMarkBidType(seat: try c.decode(SeatCodable.self, forKey: .seat),
                                          type: try c.decode(String.self, forKey: .contract))
            case "selectTrump":
                self = .selectTrump(seat: try c.decode(SeatCodable.self, forKey: .seat),
                                    trump: try c.decode(String.self, forKey: .trump))
            case "selectDoubles":
                self = .selectDoubles(seat: try c.decode(SeatCodable.self, forKey: .seat),
                                      handle: try c.decode(String.self, forKey: .handle))
            case "play":
                self = .play(seat: try c.decode(SeatCodable.self, forKey: .seat),
                             domino: try c.decode(DominoCodable.self, forKey: .domino))
            case "acknowledgeHandSummary":
                self = .acknowledgeHandSummary
            default:
                throw DecodingError.dataCorruptedError(forKey: .type, in: c, debugDescription: "Unknown action type: \(type)")
            }
        }

        func encode(to encoder: any Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case .newHand:
                try c.encode("newHand", forKey: .type)
            case .bid(let seat, let contract):
                try c.encode("bid", forKey: .type)
                try c.encode(seat, forKey: .seat)
                try c.encode(contract, forKey: .contract)
            case .selectMarkBidType(let seat, let type):
                try c.encode("selectMarkBidType", forKey: .type)
                try c.encode(seat, forKey: .seat)
                try c.encode(type, forKey: .contract)
            case .selectTrump(let seat, let trump):
                try c.encode("selectTrump", forKey: .type)
                try c.encode(seat, forKey: .seat)
                try c.encode(trump, forKey: .trump)
            case .selectDoubles(let seat, let handle):
                try c.encode("selectDoubles", forKey: .type)
                try c.encode(seat, forKey: .seat)
                try c.encode(handle, forKey: .handle)
            case .play(let seat, let domino):
                try c.encode("play", forKey: .type)
                try c.encode(seat, forKey: .seat)
                try c.encode(domino, forKey: .domino)
            case .acknowledgeHandSummary:
                try c.encode("acknowledgeHandSummary", forKey: .type)
            }
        }
    }
}

enum SeatCodable: String, Codable, CaseIterable, Hashable {
    case north, east, south, west

    var seat: Seat {
        switch self {
        case .north: .north
        case .east: .east
        case .south: .south
        case .west: .west
        }
    }
}

struct DominoCodable: Codable, Equatable, Hashable {
    var a: Int
    var b: Int

    init(_ a: Int, _ b: Int) { self.a = a; self.b = b }

    init(from decoder: any Decoder) throws {
        let s = try decoder.singleValueContainer().decode(String.self)
        let parts = s.split(separator: "-")
        guard parts.count == 2, let a = Int(parts[0]), let b = Int(parts[1]) else {
            throw DecodingError.dataCorruptedError(in: try decoder.singleValueContainer(), debugDescription: "Invalid domino: \(s)")
        }
        self.a = a
        self.b = b
    }

    func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode("\(a)-\(b)")
    }

    var domino: Domino { Domino(a, b).normalized }
}

