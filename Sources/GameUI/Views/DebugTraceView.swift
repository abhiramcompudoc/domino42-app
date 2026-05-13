import SwiftUI
import GameCore

struct DebugTraceView: View {
    @ObservedObject var store: GameStore
    @Environment(\.dismiss) private var dismiss

    @State private var text: String = ""
    @State private var status: String? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                DesignTheme.background(highContrast: store.settings.highContrastEnabled).ignoresSafeArea()
                VStack(alignment: .leading, spacing: 12) {
#if DEBUG
                    Text("Paste a debug trace JSON to replay the exact game actions deterministically.")
                        .font(.callout)
                        .foregroundStyle(.primary.opacity(0.85))

                    TextEditor(text: $text)
                        .font(.system(.body, design: .monospaced))
                        .frame(minHeight: 220)
                        .scrollContentBackground(.hidden)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color.black.opacity(0.35))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.white.opacity(0.12), lineWidth: 1)
                        )

                    if let status {
                        Text(status)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.primary.opacity(0.88))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 10) {
                        Button("Load Trace") { loadTrace() }
                            .buttonStyle(.borderedProminent)
                        Button("Cancel") { dismiss() }
                            .buttonStyle(.bordered)
                    }
#else
                    Text("Debug trace replay is disabled in release builds.")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.9))
#endif
                }
                .padding(14)
            }
            .navigationTitle("Replay Debug Trace")
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onAppear {
#if DEBUG
            // Convenience: if the user opens this screen, prefill with the current trace
            // so it can be copied/edited quickly.
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if let json = store.makeDebugTrace().toPrettyJSONString() {
                    text = json
                }
            }
#endif
        }
    }

    private func loadTrace() {
        do {
            let data = Data(text.utf8)
            let trace = try JSONDecoder().decode(GameTrace.self, from: data)
            try store.loadFromDebugTrace(trace)
            status = "Loaded trace successfully."
            dismiss()
        } catch {
            status = "Failed to load: \(error)"
        }
    }
}

private extension Encodable {
    func toPrettyJSONString() -> String? {
        do {
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try enc.encode(self)
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }
}

