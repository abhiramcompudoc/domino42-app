import XCTest
@testable import GameCore

final class AdaptiveAIPersistenceTests: XCTestCase {
    func testAdaptiveAIStoreSnapshot_CodableRoundTrip() throws {
        var snap = AdaptiveAIStoreSnapshot.freshDefault()
        XCTAssertFalse(snap.profiles.isEmpty)
        snap.profiles[0].lastPlayedAt = Date(timeIntervalSince1970: 123)
        snap.statsByProfileID[snap.activeProfileID]?.handsPlayed = 42

        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(AdaptiveAIStoreSnapshot.self, from: data)
        XCTAssertEqual(decoded, snap)
    }
}

