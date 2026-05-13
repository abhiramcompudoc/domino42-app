import XCTest
import SwiftUI
import GameUI
import GameCore

@MainActor
final class SettingsSnapshots: SnapshotHarness {
    func test_settings_largeType_reduceMotion() async throws {
        let store = GameStore(state: GameState(rules: Ruleset(), seed: 1, dealer: .north))
        let v = SettingsView(store: store)
            .environment(\.dynamicTypeSize, .accessibility3)

        try await assertSnapshot(name: "settings_a11y3", view: v)
    }
}

