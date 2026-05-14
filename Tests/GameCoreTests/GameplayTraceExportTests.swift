import XCTest
@testable import GameCore

final class GameplayTraceExportTests: XCTestCase {
    func testEnvelope_RoundTripsThroughJSONAndReplayMatches() throws {
        let trace = DrillLibrary.openingBidFirstSpeakerTrace()
        let fp = GameplayTraceEnvelope.fingerprint(for: trace.initial.state)
        let envelope = GameplayTraceEnvelope(
            trace: trace,
            rulesFingerprint: fp,
            appVersion: "unit-test",
            humanSeatRaw: Seat.south.rawValue
        )
        let data = try envelope.jsonData()
        let decoded = try GameplayTraceEnvelope.decode(from: data)
        XCTAssertEqual(decoded.rulesFingerprint, fp)
        XCTAssertEqual(decoded.humanSeatRaw, Seat.south.rawValue)
        XCTAssertEqual(decoded.trace.actions, trace.actions)

        let engine = GameEngine()
        let a = try trace.replay(using: engine)
        let b = try decoded.trace.replay(using: engine)
        XCTAssertEqual(a, b)
    }
}
