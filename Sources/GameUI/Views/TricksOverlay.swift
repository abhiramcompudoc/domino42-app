import SwiftUI
import GameCore

public struct TricksOverlay: View {
    @ObservedObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss

    public init(store: GameStore) {
        self.store = store
    }

    public var body: some View {
        let hc = store.settings.highContrastEnabled
        let usTricks = store.state.tricksWon[.us, default: []]
        let themTricks = store.state.tricksWon[.them, default: []]

        let usTiles = usTricks.flatMap { $0 }
        let themTiles = themTricks.flatMap { $0 }

        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()

            DesignTheme.card(highContrast: hc) {
                VStack(spacing: 12) {
                    header

                    if usTiles.isEmpty && themTiles.isEmpty {
                        emptyState
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                tricksSection(title: "Us", tiles: usTiles)

                                Divider()
                                    .overlay(DesignTheme.surfaceStroke(highContrast: hc))

                                tricksSection(title: "Them", tiles: themTiles)
                            }
                            .padding(10)
                        }
                        .frame(maxHeight: 420)
                        .background(Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(DesignTheme.surfaceStroke(highContrast: hc), lineWidth: 1)
                        )
                    }
                }
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 14)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Text("Tricks")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)

            Spacer(minLength: 0)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Close")
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Text("No tricks yet")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.primary)
            Text("Tricks you win will appear here.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    private func tricksSection(title: String, tiles: [Domino]) -> some View {
        let columns = [
            GridItem(.adaptive(minimum: 72, maximum: 92), spacing: 8, alignment: .center),
        ]

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("\(tiles.count) tiles")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }

            if tiles.isEmpty {
                Text("None yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(tiles, id: \.self) { d in
                        DominoTileView(domino: d, pipStyle: .black, showsTrumpMarker: false)
                            .frame(width: 72, height: 36)
                    }
                }
            }
        }
    }
}

