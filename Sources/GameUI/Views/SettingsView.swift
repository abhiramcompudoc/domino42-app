import SwiftUI
import GameAI
import GameCore

public struct SettingsView: View {
    @ObservedObject private var store: GameStore
    @State private var confirmClearStats = false
    @State private var confirmClearSave = false
    @State private var showTraceReplay = false
    @State private var creatingProfile = false
    @State private var newProfileName: String = ""
    @State private var showAdvanced = false
    @State private var showAdvancedAI = false
    @State private var showAdvancedGameplay = false
    @State private var showAdvancedMaintenance = false

    public init(store: GameStore) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            DesignTheme.background(highContrast: store.settings.highContrastEnabled).ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    aiBasicsCard

                    coachingCard

                    DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Gameplay")
                                .foregroundStyle(.primary)
                                .font(.headline)

                            Picker("Match goal", selection: $store.settings.matchGoal) {
                                ForEach(AppSettings.MatchGoal.allCases, id: \.self) { g in
                                    Text(g.displayName).tag(g)
                                }
                            }
                            .pickerStyle(.segmented)

                            Toggle("Hide rare bids", isOn: $store.settings.hideRareBids)
                                .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Hand summary delay: \(handSummaryPauseLabel)")
                                    .font(.subheadline)
                                Slider(
                                    value: handSummaryPauseBinding,
                                    in: 0...2.5,
                                    step: 0.25
                                )
                                .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                                Text("Time after the last trick before the summary sheet appears.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .foregroundStyle(.primary)
                        .font(.body)
                    }

                    DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Appearance")
                                .foregroundStyle(.primary)
                                .font(.headline)
                            Picker("Theme", selection: $store.settings.themePreference) {
                                ForEach(AppSettings.ThemePreference.allCases, id: \.self) { p in
                                    Text(p.displayName).tag(p)
                                }
                            }
                            .pickerStyle(.segmented)

                            Toggle("High contrast", isOn: $store.settings.highContrastEnabled)
                                .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                        }
                    }

                    DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
                        VStack(alignment: .leading, spacing: 10) {
                            DisclosureGroup("Advanced", isExpanded: $showAdvanced) {
                                VStack(alignment: .leading, spacing: 12) {
                                    DisclosureGroup("AI options", isExpanded: $showAdvancedAI) {
                                        VStack(alignment: .leading, spacing: 10) {
                                            Picker("Play style", selection: $store.settings.aiAggression) {
                                                Text("Conservative").tag(AIConfig.Aggression.normal)
                                                Text("Aggressive").tag(AIConfig.Aggression.aggressive)
                                                Text("Very aggressive").tag(AIConfig.Aggression.veryAggressive)
                                            }
                                            .pickerStyle(.segmented)

                                            Toggle("Play with 42 strategy (recommended)", isOn: $store.settings.aiUseTipsHeuristics)
                                                .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))

                                            Toggle("Never bids (testing only)", isOn: $store.settings.neverBids)
                                                .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))

                                            Toggle("Conservative AI bidding", isOn: $store.settings.aiConservativeBidding)
                                                .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                                        }
                                    }

                                    DisclosureGroup("Undo options", isExpanded: $showAdvancedGameplay) {
                                        VStack(alignment: .leading, spacing: 10) {
                                            Toggle("Allow bid undo", isOn: $store.settings.allowBidUndo)
                                                .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                                            Toggle("Allow trump undo", isOn: $store.settings.allowTrumpUndo)
                                                .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                                        }
                                    }

                                    DisclosureGroup("Debug & maintenance", isExpanded: $showAdvancedMaintenance) {
                                        VStack(alignment: .leading, spacing: 10) {
                                            Button("Reset current game") { confirmClearSave = true }
                                            Button("Clear statistics") { confirmClearStats = true }

#if DEBUG
                                            Divider().overlay(Color.white.opacity(0.18))
                                            Button("Copy debug trace") {
                                                guard let json = store.makeDebugTrace().toPrettyJSONString() else { return }
                                                Pasteboard.copy(json)
                                            }
                                            Button("Replay debug trace") { showTraceReplay = true }
#endif
                                        }
                                    }
                                }
                                .padding(.top, 6)
                            }
                        }
                        .foregroundStyle(.primary)
                        .font(.body)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle("Preferences")
        .preferredColorScheme(preferredScheme(from: store.settings.themePreference))
        .alert("Clear Statistics", isPresented: $confirmClearStats) {
            Button("Cancel", role: .cancel) {}
            Button("Erase", role: .destructive) { store.clearStatistics() }
        } message: {
            Text("Permanently erase all statistics?")
        }
        .alert("Clear Saved Game", isPresented: $confirmClearSave) {
            Button("Cancel", role: .cancel) {}
            Button("New Game", role: .destructive) { store.startNewGame() }
        } message: {
            Text("This replaces your in-progress saved table with a fresh deal.")
        }
        .sheet(isPresented: $showTraceReplay) {
            DebugTraceView(store: store)
        }
        .alert("New profile", isPresented: $creatingProfile) {
            TextField("Name", text: $newProfileName)
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                let name = newProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                var snap = store.adaptiveAIStore
                let p = PlayerProfile(name: name)
                snap.profiles.append(p)
                snap.statsByProfileID[p.id] = AdaptiveAIStats()
                snap.activeProfileID = p.id
                store.setAdaptiveAIStore(snap)
            }
        } message: {
            Text("Create a separate learning profile for another player.")
        }
    }
}

private extension SettingsView {
    func preferredScheme(from pref: AppSettings.ThemePreference) -> ColorScheme? {
        switch pref {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var profileSelection: Binding<UUID> {
        Binding(
            get: { store.adaptiveAIStore.activeProfileID },
            set: { newID in
                var snap = store.adaptiveAIStore
                snap.activeProfileID = newID
                if snap.statsByProfileID[newID] == nil { snap.statsByProfileID[newID] = AdaptiveAIStats() }
                store.setAdaptiveAIStore(snap)
            }
        )
    }

    var aiBasicsCard: some View {
        DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
            VStack(alignment: .leading, spacing: 10) {
                Text("AI")
                    .foregroundStyle(.primary)
                    .font(.headline)

                Toggle("Adaptive AI", isOn: $store.settings.adaptiveAIEnabled)
                    .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))

                Picker("AI strength", selection: $store.settings.apkDifficulty) {
                    Text("Easy").tag(AppSettings.ApkDifficulty.easier)
                    Text("Normal").tag(AppSettings.ApkDifficulty.easy)
                    Text("Hard").tag(AppSettings.ApkDifficulty.normal)
                }
                .pickerStyle(.segmented)

                Divider().overlay(Color.white.opacity(0.18))

                NavigationLink {
                    PlayerProfileSettingsView(
                        store: store,
                        profileSelection: profileSelection,
                        creatingProfile: $creatingProfile,
                        newProfileName: $newProfileName
                    )
                } label: {
                    HStack {
                        Text("Player profile")
                        Spacer()
                        Text(activeProfileName)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .foregroundStyle(.primary)
            .font(.body)
        }
    }

    var coachingCard: some View {
        DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Coaching & drills")
                    .foregroundStyle(.primary)
                    .font(.headline)

                Toggle("Hand coaching tips", isOn: $store.settings.coachingTipsEnabled)
                    .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                Toggle("Explain AI (after each bot move)", isOn: $store.settings.explainAIChoicesEnabled)
                    .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                Toggle("Practice goals strip", isOn: $store.settings.practiceGoalsEnabled)
                    .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                Toggle("Learner opening caps (AI fresh opens ≤31)", isOn: $store.settings.learnerOpeningCapsEnabled)
                    .tint(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))

                Divider().overlay(Color.white.opacity(0.18))

                NavigationLink {
                    OpeningBidDrillHost(store: store)
                } label: {
                    HStack {
                        Text("Opening bid drill")
                        Spacer()
                        Image(systemName: "rectangle.and.hand.wave.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .foregroundStyle(.primary)
            .font(.body)
        }
    }

    var activeProfileName: String {
        let snap = store.adaptiveAIStore
        return snap.profiles.first(where: { $0.id == snap.activeProfileID })?.name ?? "Default"
    }

    private var handSummaryPauseBinding: Binding<Double> {
        Binding(
            get: { store.settings.handSummaryPauseSeconds },
            set: { v in
                var s = store.settings
                s.handSummaryPauseSeconds = min(2.5, max(0, v))
                store.settings = s
            }
        )
    }

    private var handSummaryPauseLabel: String {
        let v = store.settings.handSummaryPauseSeconds
        if v <= 0.001 { return "None" }
        return String(format: "%.2f s", v)
    }
}

private struct OpeningBidDrillHost: View {
    @ObservedObject var store: GameStore

    var body: some View {
        GameTableView(store: store)
            .onAppear {
                try? store.startOpeningBidDrill()
            }
    }
}

private struct PlayerProfileSettingsView: View {
    @ObservedObject var store: GameStore
    let profileSelection: Binding<UUID>
    @Binding var creatingProfile: Bool
    @Binding var newProfileName: String

    var body: some View {
        ZStack {
            DesignTheme.background(highContrast: store.settings.highContrastEnabled).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Player profile")
                                .foregroundStyle(.primary)
                                .font(.headline)

                            let profiles = store.adaptiveAIStore.profiles
                            Picker("Active profile", selection: profileSelection) {
                                ForEach(profiles) { p in
                                    Text(p.name).tag(p.id)
                                }
                            }

                            HStack(spacing: 10) {
                                Button("New profile") {
                                    newProfileName = ""
                                    creatingProfile = true
                                }
                                Button("Reset learning") {
                                    var snap = store.adaptiveAIStore
                                    let pid = snap.activeProfileID
                                    snap.statsByProfileID[pid] = AdaptiveAIStats()
                                    store.setAdaptiveAIStore(snap)
                                }
                            }

                            if store.settings.adaptiveAIEnabled {
                                Divider().overlay(Color.white.opacity(0.18))
                                Text("Adaptive learning (this profile)")
                                    .font(.subheadline.weight(.semibold))
                                Text("Stored on device only. Opponents use it to tune aggression and defense style.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                let pid = store.adaptiveAIStore.activeProfileID
                                let stats = store.adaptiveAIStore.statsByProfileID[pid] ?? AdaptiveAIStats()
                                let policy = AdaptiveAIPolicy.from(stats: stats)
                                VStack(alignment: .leading, spacing: 6) {
                                    statLine("Hands used for calibration", "\(stats.handsPlayed)")
                                    if stats.contractsMadeRateLong.isInitialized {
                                        statLine("Your contracts made (when you bid)", pct(stats.contractsMadeRateLong.value))
                                    }
                                    if stats.defenderStopRateLong.isInitialized {
                                        statLine("Sets when you defended", pct(stats.defenderStopRateLong.value))
                                    }
                                    statLine("Counter style", policy.counterVariant.rawValue)
                                    statLine("Confidence", pct(policy.confidence))
                                }
                                .font(.footnote)
                                .padding(.top, 4)
                            }
                        }
                        .foregroundStyle(.primary)
                        .font(.body)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle("Player profile")
    }

    private func statLine(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .fontWeight(.semibold)
                .foregroundStyle(.primary)
        }
    }

    private func pct(_ x: Double) -> String {
        let p = Int(round(x * 100))
        return "\(p)%"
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

