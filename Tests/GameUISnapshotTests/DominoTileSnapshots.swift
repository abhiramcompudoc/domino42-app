import XCTest
import SwiftUI
import GameUI
import GameCore

@MainActor
final class DominoTileSnapshots: SnapshotHarness {
    func test_dominoTile_colored_6_4() async throws {
        let v = DominoTileView(domino: Domino(6, 4), pipStyle: .colored, showsTrumpMarker: true)
            .frame(width: 324, height: 164)
            .padding(40)
            .background(Color(red: 0.90, green: 0.92, blue: 0.95))

        try await assertSnapshot(name: "domino_6_4_colored", view: v)
    }

    func test_dominoTile_black_6_4() async throws {
        let v = DominoTileView(domino: Domino(6, 4), pipStyle: .black, showsTrumpMarker: false)
            .frame(width: 324, height: 164)
            .padding(40)
            .background(Color(red: 0.90, green: 0.92, blue: 0.95))

        try await assertSnapshot(name: "domino_6_4_black", view: v)
    }

    func test_dominoTile_colored_6_4_accessibilityXXXL() async throws {
        let v = DominoTileView(domino: Domino(6, 4), pipStyle: .colored, showsTrumpMarker: true)
            .frame(width: 324, height: 164)
            .padding(40)
            .background(Color(red: 0.90, green: 0.92, blue: 0.95))
            .environment(\.dynamicTypeSize, .accessibility3)

        try await assertSnapshot(name: "domino_6_4_colored_a11y3", view: v)
    }
}

