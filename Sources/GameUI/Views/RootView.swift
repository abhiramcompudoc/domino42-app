import SwiftUI
import GameCore

public struct RootView: View {
    @StateObject private var store: GameStore
    @State private var goPlay = false
    @State private var goResume = false
    @Environment(\.scenePhase) private var scenePhase

    public init() {
        // App default: intersection-only Texas 42 rules.
        let rules = Ruleset.texas42IntersectionDefault
        let state = GameState(rules: rules, seed: UInt64(Date().timeIntervalSince1970))
        _store = StateObject(wrappedValue: GameStore(state: state))
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                DesignTheme.background(highContrast: store.settings.highContrastEnabled)
                    .ignoresSafeArea()

                VStack(spacing: 14) {
                    Button {
                        store.startNewGame()
                        goPlay = true
                    } label: {
                        mainMenuButton("Play")
                    }
                    .buttonStyle(.plain)

                    if store.hasSavedGame {
                        Button {
                            goResume = true
                        } label: {
                            mainMenuButton("Resume")
                        }
                        .buttonStyle(.plain)
                    }

                    NavigationLink {
                        StatsView(store: store)
                    } label: {
                        mainMenuButton("Statistics")
                    }

                    NavigationLink {
                        SettingsView(store: store)
                    } label: {
                        mainMenuButton("Preferences")
                    }

                    NavigationLink {
                        HelpView()
                    } label: {
                        mainMenuButton("Help")
                    }
                }
                .padding(.horizontal, 24)
            }
            .navigationDestination(isPresented: $goPlay) {
                GameTableView(store: store)
            }
            .navigationDestination(isPresented: $goResume) {
                GameTableView(store: store)
            }
        }
        .preferredColorScheme(preferredScheme(from: store.settings.themePreference))
        .onAppear {
            store.loadIfPresent()
        }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .active:
                store.noteAppBecameActive()
            case .background:
                store.noteAppBackgrounded()
                store.flushAutosaveNow()
            case .inactive:
                break
            @unknown default:
                break
            }
        }
    }

    private func preferredScheme(from pref: AppSettings.ThemePreference) -> ColorScheme? {
        switch pref {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    private func mainMenuButton(_ title: String) -> some View {
        Text(title)
            .font(.title2)
            .foregroundStyle(Color.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(DesignTheme.surfaceFill(highContrast: store.settings.highContrastEnabled))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(DesignTheme.surfaceStroke(highContrast: store.settings.highContrastEnabled), lineWidth: store.settings.highContrastEnabled ? 1.5 : 1)
            )
    }
}

private struct HelpView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("How to Play")
                    .font(.system(size: 22, weight: .bold))
                Text("This app mirrors the reference 42 Dominoes APK’s workflow (bidding → trump → play → tricks → stats).")
                    .foregroundStyle(.secondary)

                Text("Bidding")
                    .font(.system(size: 18, weight: .semibold))
                Text("On your turn, choose a bid or Pass. Special modes include High/Low, Sevens, Splash, Plunge, and No Trump (depending on Settings).")

                Text("Trump")
                    .font(.system(size: 18, weight: .semibold))
                Text("After a winning bid, the bidder selects trump (unless the contract is No Trump). The bidder leads the first trick.")

                Text("Tricks")
                    .font(.system(size: 18, weight: .semibold))
                Text("Tap “Display Tricks” to see won tricks for Us/Them.")

                Text("Undo")
                    .font(.system(size: 18, weight: .semibold))
                Text("If enabled in Settings, you may be prompted to undo your last bid or trump selection.")

                Text("Settings options (APK-like)")
                    .font(.system(size: 18, weight: .semibold))
                Text("- Difficulty: Easier / Easy / Normal\n- Hide rare bids\n- Never bids (AI behavior)\n- Allow bid undo / trump undo\n- Theme / Animations / Sound")
                Text("Controls")
                    .font(.system(size: 18, weight: .semibold))
                Text("- Select bids and trump when prompted.\n- Tap a domino in your hand to play it.\n- Tap “Display Tricks” to see won tricks.")
            }
            .padding(16)
        }
        .navigationTitle("Help")
    }
}

