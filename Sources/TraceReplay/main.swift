import Foundation
import GameCore
import GameAI

@main
struct TraceReplay {
    static func main() {
        do {
            try run()
        } catch {
            fputs("error: \(error)\n", stderr)
            exit(1)
        }
    }

    private static func run() throws {
        let args = CommandLine.arguments.dropFirst()
        guard let path = args.first else {
            fputs("usage: TraceReplay <file.json> [--features] [--annotate-plays]\n", stderr)
            fputs("  Accepts GameplayTraceEnvelope or raw GameTrace JSON.\n", stderr)
            exit(64)
        }
        let url = URL(fileURLWithPath: path)
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let trace: GameTrace
        if let envelope = try? GameplayTraceEnvelope.decode(from: data, decoder: decoder) {
            trace = envelope.trace
            print("kind=envelope schema=\(envelope.schemaVersion) rules_fp=\(envelope.rulesFingerprint) actions=\(trace.actions.count)")
        } else {
            let rawDecoder: JSONDecoder = {
                let d = JSONDecoder()
                d.dateDecodingStrategy = .deferredToDate
                return d
            }()
            trace = try rawDecoder.decode(GameTrace.self, from: data)
            print("kind=raw_trace actions=\(trace.actions.count)")
        }

        let engine = GameEngine()
        let finalState = try trace.replay(using: engine)
        print("replay_ok final_phase=\(phaseLabel(finalState.phase))")

        let flags = Set(args.dropFirst())
        if flags.contains("--features") {
            let rows = try TraceFeatureExporter.biddingRows(from: trace, engine: engine)
            print("feature_rows=\(rows.count)")
            let enc = JSONEncoder()
            enc.outputFormatting = [.sortedKeys]
            for r in rows.prefix(20) {
                print(try String(data: enc.encode(r), encoding: .utf8) ?? "")
            }
        }

        if flags.contains("--annotate-plays") {
            let ann = try ShallowRolloutTeacher.annotatePlayActions(from: trace, samplesPerDecision: 6, engine: engine)
            print("annotated_play_steps=\(ann.count)")
            for line in ann.prefix(40) {
                print(line)
            }
        }
    }

    private static func phaseLabel(_ p: Phase) -> String {
        switch p {
        case .bidding: return "bidding"
        case .playing: return "playing"
        case .handSummary: return "handSummary"
        case .gameOver: return "gameOver"
        case .selectingTrump: return "selectingTrump"
        case .selectingMarkBidType: return "selectingMarkBidType"
        case .selectingDoubles: return "selectingDoubles"
        case .selectingNelloDoubles: return "selectingNelloDoubles"
        }
    }
}
