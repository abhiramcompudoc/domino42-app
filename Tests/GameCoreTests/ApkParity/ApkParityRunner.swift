import Foundation
import XCTest
@testable import GameCore

enum ApkParityRunner {
    struct Failure: Error, CustomStringConvertible {
        var message: String
        var description: String { message }
    }

    static func run(logData: Data, engine: GameEngine = .init(), fileLabel: String = "<memory>") throws {
        let log = try JSONDecoder().decode(ApkRunLog.self, from: logData)

        // Initialize state
        let rules = log.game.rules ?? Ruleset()
        let seed = log.game.seed ?? 0
        let dealer = log.game.dealer?.seat ?? .north
        var state = GameState(rules: rules, seed: seed, dealer: dealer)

        if let hands = log.game.initialHands {
            state.hands = Dictionary(uniqueKeysWithValues: hands.map { ($0.key.seat, $0.value.map { $0.domino }) })
        }

        let steps: [(idx: Int, action: ApkRunLog.ApkAction, expect: ApkRunLog.Expectation?)] = {
            if let s = log.steps { return s.map { ($0.idx, $0.action, $0.expect) } }
            if let a = log.actions { return a.enumerated().map { ($0.offset, $0.element, nil) } }
            return []
        }()

        if steps.isEmpty {
            throw Failure(message: "APK log contained no steps/actions: \(fileLabel)")
        }

        for (i, step) in steps.enumerated() {
            let action = try toGameAction(step.action)
            do {
                try engine.reduce(state: &state, action: action)
            } catch {
                throw Failure(message: "Reduce failed at step \(i) idx=\(step.idx) action=\(action): \(error) file=\(fileLabel)")
            }

            if let exp = step.expect {
                try assertExpectation(exp, state: state, engine: engine, stepIdx: i, fileLabel: fileLabel)
            }
        }
    }

    private static func assertExpectation(
        _ exp: ApkRunLog.Expectation,
        state: GameState,
        engine: GameEngine,
        stepIdx: Int,
        fileLabel: String
    ) throws {
        if let phase = exp.phase {
            let got = phaseName(state.phase)
            if got != phase {
                throw Failure(message: "Phase mismatch at step \(stepIdx): expected \(phase) got \(got) file=\(fileLabel)")
            }
        }

        if let current = exp.currentSeat {
            let got: Seat? = switch state.phase {
            case .bidding(let cur, _): cur
            case .selectingMarkBidType(let by, _): by
            case .selectingTrump(let by, _): by
            case .selectingDoubles(let by, _): by
            case .playing(_, let cur, _, _, _): cur
            default: nil
            }
            if got != current.seat {
                throw Failure(message: "Current seat mismatch at step \(stepIdx): expected \(current.rawValue) got \(String(describing: got)) file=\(fileLabel)")
            }
        }

        if let expectedLegal = exp.legalPlays {
            guard case .playing(_, let current, _, _, _) = state.phase else {
                throw Failure(message: "Expected legalPlays provided but phase is not playing at step \(stepIdx) file=\(fileLabel)")
            }
            let got = Set(engine.legalPlays(state: state, seat: current))
            let want = Set(expectedLegal.map { $0.domino })
            if got != want {
                let missing = want.subtracting(got).map { "\($0.a)-\($0.b)" }.sorted()
                let extra = got.subtracting(want).map { "\($0.a)-\($0.b)" }.sorted()
                throw Failure(message: "legalPlays mismatch at step \(stepIdx) missing=\(missing) extra=\(extra) file=\(fileLabel)")
            }
        }
    }

    private static func phaseName(_ p: Phase) -> String {
        switch p {
        case .bidding: "bidding"
        case .selectingMarkBidType: "selectingMarkBidType"
        case .selectingTrump: "selectingTrump"
        case .selectingDoubles: "selectingDoubles"
        case .selectingNelloDoubles: "selectingNelloDoubles"
        case .playing: "playing"
        case .handSummary: "handSummary"
        case .gameOver: "gameOver"
        }
    }

    private static func toGameAction(_ a: ApkRunLog.ApkAction) throws -> GameAction {
        switch a {
        case .newHand:
            return .newHand
        case .acknowledgeHandSummary:
            return .acknowledgeHandSummary
        case .bid(let seat, let contract):
            return .bid(seat: seat.seat, contract: try parseContract(contract))
        case .selectMarkBidType(let seat, let type):
            return .selectMarkBidType(seat: seat.seat, type: try parseMarkType(type))
        case .selectTrump(let seat, let trump):
            return .selectTrump(seat: seat.seat, trump: try parseTrump(trump))
        case .selectDoubles(let seat, let handle):
            return .selectDoubles(seat: seat.seat, handle: try parseDoublesHandle(handle))
        case .play(let seat, let domino):
            return .play(seat: seat.seat, domino: domino.domino)
        }
    }

    private static func parseContract(_ s: String) throws -> Contract {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if t == "pass" { return .pass }
        if t == "low" { return .low }
        if t == "sevens" { return .sevens }
        if t == "notrump" || t == "no_trump" || t == "no trump" { return .noTrump }
        if t == "plunge" { return .plunge }
        if t.hasPrefix("splash") {
            // splash:1 .. splash:5
            if let colon = t.firstIndex(of: ":"), let n = Int(t[t.index(after: colon)...]) {
                return .splash(n)
            }
            return .splash(1)
        }
        if t.hasSuffix("m") || t.contains("mark") {
            // "3m:high" or "3 marks high"
            let digits = t.split(whereSeparator: { !$0.isNumber }).first.flatMap { Int($0) }
            let marks = digits ?? 1
            let type: MarkBidType
            if t.contains("low") { type = .low }
            else if t.contains("7") || t.contains("seven") { type = .sevens }
            else { type = .high }
            return .marks(marks, type)
        }
        if let n = Int(t) { return .points(n) }
        throw Failure(message: "Cannot parse contract '\(s)'")
    }

    private static func parseMarkType(_ s: String) throws -> MarkBidType {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch t {
        case "high": return .high
        case "low": return .low
        case "sevens", "7", "7s": return .sevens
        default:
            throw Failure(message: "Cannot parse mark bid type '\(s)'")
        }
    }

    private static func parseTrump(_ s: String) throws -> Trump {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if t == "none" || t == "no" || t == "notrump" || t == "no_trump" || t == "no trump" { return .none }
        if t.hasPrefix("doubles") { return .doubles(.ownSuit) }
        if let suit = Suit.allCases.first(where: { $0.trumpLabel.lowercased() == t }) {
            return .suit(suit)
        }
        // also accept pip number
        if let pip = Int(t), let suit = Suit(pip: pip) { return .suit(suit) }
        throw Failure(message: "Cannot parse trump '\(s)'")
    }

    private static func parseDoublesHandle(_ s: String) throws -> DoublesHandle {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch t {
        case "ownsuit", "own_suit", "own suit": return .ownSuit
        case "high": return .high
        case "low": return .low
        default:
            throw Failure(message: "Cannot parse doubles handle '\(s)'")
        }
    }
}

