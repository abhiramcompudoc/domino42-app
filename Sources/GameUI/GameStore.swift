import Foundation
import GameCore
import GameAI
import SwiftUI

@MainActor
public final class GameStore: ObservableObject {
    @Published public private(set) var state: GameState
    public let humanSeat: Seat

    public let engine: GameEngine
    public let ai: GameAI
    @Published public var settings: AppSettings = .init() {
        didSet {
            guard !suppressSettingsAutosave else { return }
            saveSettingsToDisk()
        }
    }
    @Published public private(set) var stats: GameStats = .init()
    @Published public private(set) var adaptiveAIStore: AdaptiveAIStoreSnapshot = .freshDefault()
    private var suppressAdaptiveAutosave = false
    private var sessionStartedAt: Date? = nil

    public func setAdaptiveAIStore(_ newValue: AdaptiveAIStoreSnapshot) {
        suppressAdaptiveAutosave = true
        adaptiveAIStore = newValue
        suppressAdaptiveAutosave = false
        saveAdaptiveAIStore()
    }

    public func noteAppBecameActive() {
        if sessionStartedAt == nil {
            sessionStartedAt = Date()
        }
    }

    public func noteAppBackgrounded() {
        guard let started = sessionStartedAt else { return }
        let seconds = max(0, Date().timeIntervalSince(started))
        sessionStartedAt = nil

        let abandonedMidHand: Bool = {
            switch state.phase {
            case .bidding, .playing: return true
            default: return false
            }
        }()

        mutateAdaptiveStatsForActiveProfile { stats in
            AdaptiveAIStatsMutator.apply(.sessionEnded(seconds: seconds, abandonedMidHand: abandonedMidHand), to: &stats)
        }
    }
    /// Full trick just completed (4 plays), held on-screen briefly so the last tile is readable before the next lead.
    @Published public private(set) var completedTrickLinger: (trick: Trick, trump: Trump)?
    /// Latest AI seat explanation (public facts only); cleared when the human acts.
    @Published public private(set) var lastAIRationale: String?
    private var isRunningAI = false
    private var lastAISignature: String?
    private var suppressSettingsAutosave = false
    private var lingerClearTask: Task<Void, Never>?
    private var lingerGeneration: Int = 0
    private var aiTask: Task<Void, Never>?

    private struct HistoryEntry: Sendable {
        let state: GameState
        let action: GameAction
    }
    private var history: [HistoryEntry] = []

    // Debug trace: record the exact actions applied since the last reset/load.
    private var traceInitialSnapshot: GameSnapshot
    private var traceActions: [GameAction] = []

    private var autosaveTask: Task<Void, Never>?

    public init(state: GameState, humanSeat: Seat = .south, engine: GameEngine = .init(), ai: GameAI = .init()) {
        self.state = state
        self.humanSeat = humanSeat
        self.engine = engine
        self.ai = ai
        self.traceInitialSnapshot = GameSnapshot(state: state)
    }

    public func send(_ action: GameAction) {
        lastAIRationale = nil
        do {
            // Record human actions for undo.
            history.append(.init(state: state, action: action))
            let phaseBefore = state.phase
            recordAdaptiveEventsBeforeHumanAction(state: state, action: action)
            var s = state
            try engine.reduce(state: &s, action: action)
            state = s
            traceActions.append(action)
            processTrickLingerTransition(action: action, phaseBefore: phaseBefore)
            scheduleAutosave()
            autoSkipIfHumanAlreadyPassedOut()
            if case .handSummary = state.phase {
                recordLastHandStatsIfAvailable()
                recordAdaptiveHandOutcomeIfAvailable()
            }
            runAIIfNeeded()
        } catch {
            // For MVP we ignore and rely on UI disabling illegal actions.
            // If it failed, don't keep a broken undo entry.
            _ = history.popLast()
        }
    }

    private func recordAdaptiveEventsBeforeHumanAction(state: GameState, action: GameAction) {
        guard settings.adaptiveAIEnabled else { return }
        guard case .bid(let seat, let contract) = action, seat == humanSeat else { return }

        if case .points = contract {
            if shouldRecordAggressiveAuction(state: state, contract: contract) {
                mutateAdaptiveStatsForActiveProfile { stats in
                    AdaptiveAIStatsMutator.apply(.humanAggressiveAuctionSignal, to: &stats)
                }
            } else {
                mutateAdaptiveStatsForActiveProfile { stats in
                    AdaptiveAIStatsMutator.apply(.humanMildPointsAuction, to: &stats)
                }
            }
        }

        let opened = (contract != .pass)
        let bidValue: Int? = switch contract {
        case .points(let v): v
        case .marks(let m, _): 42 * m
        default: nil
        }
        mutateAdaptiveStatsForActiveProfile { stats in
            AdaptiveAIStatsMutator.apply(.humanBid(opened: opened, bidValue: bidValue), to: &stats)
        }
    }

    private func shouldRecordAggressiveAuction(state: GameState, contract: Contract) -> Bool {
        guard case .points(let v) = contract else { return false }
        guard case .bidding(_, let highest) = state.phase else { return false }
        if highest.contract == nil { return v >= 33 }
        if case .points(let pv) = highest.contract { return v - pv >= 2 }
        return false
    }

    private func recordAdaptiveHandOutcomeIfAvailable() {
        guard settings.adaptiveAIEnabled else { return }
        guard let last = state.lastHand else { return }
        if last.bidder == humanSeat {
            mutateAdaptiveStatsForActiveProfile { stats in
                AdaptiveAIStatsMutator.apply(.humanBidderHandResolved(made: last.made), to: &stats)
            }
            return
        }
        let humanOnBiddingTeam = humanSeat.rulesetTeam == last.bidderTeam
        if !humanOnBiddingTeam {
            mutateAdaptiveStatsForActiveProfile { stats in
                AdaptiveAIStatsMutator.apply(.humanDefenderHandResolved(stoppedContract: !last.made), to: &stats)
            }
        }
    }

    public func recordHumanIllegalAttempt() {
        guard settings.adaptiveAIEnabled else { return }
        mutateAdaptiveStatsForActiveProfile { stats in
            AdaptiveAIStatsMutator.apply(.humanIllegalAttempt, to: &stats)
        }
    }

    private func mutateAdaptiveStatsForActiveProfile(_ mutate: (inout AdaptiveAIStats) -> Void) {
        var store = adaptiveAIStore
        let pid = store.activeProfileID
        // Ensure record exists.
        if store.statsByProfileID[pid] == nil {
            store.statsByProfileID[pid] = AdaptiveAIStats()
        }
        if let idx = store.profiles.firstIndex(where: { $0.id == pid }) {
            store.profiles[idx].lastPlayedAt = Date()
        }
        var stats = store.statsByProfileID[pid] ?? AdaptiveAIStats()
        mutate(&stats)
        store.statsByProfileID[pid] = stats
        adaptiveAIStore = store
        if !suppressAdaptiveAutosave {
            saveAdaptiveAIStore()
        }
    }

    private func recordLastHandStatsIfAvailable() {
        guard let last = state.lastHand else { return }
        stats.handsPlayed += 1
        if last.pointsUs > last.pointsThem {
            stats.usHandsWon += 1
        } else if last.pointsThem > last.pointsUs {
            stats.themHandsWon += 1
        }

        // "My Bids" means hands where the human was the bidder.
        if last.bidder == humanSeat {
            let didWin = last.bidderTeam == .us ? last.made : !last.made
            stats.record(contract: last.contract, didWin: didWin)
            stats.myBidHandHistory.append(.init(key: last.contract.bidStatsKey, won: didWin))
            if stats.myBidHandHistory.count > 200 {
                stats.myBidHandHistory.removeFirst(stats.myBidHandHistory.count - 200)
            }
            if case .points(let v) = last.contract, v >= 33 {
                if last.made {
                    stats.wonAsBidderPoints33Plus += 1
                } else {
                    stats.setAsBidderPoints33Plus += 1
                }
            }
        }
        saveStats()
    }

    public var canUndo: Bool {
        guard let last = history.last else { return false }
        switch last.action {
        case .bid:
            return settings.allowBidUndo
        case .selectTrump, .selectDoubles, .selectNelloDoubles:
            return settings.allowTrumpUndo
        case .play:
            return false
        case .selectMarkBidType:
            return settings.allowBidUndo
        case .newHand, .acknowledgeHandSummary:
            return false
        }
    }

    public func undoLast() {
        guard canUndo, let last = history.popLast() else { return }
        cancelBackgroundTasks()
        clearCompletedTrickLinger()
        lastAIRationale = nil
        state = last.state
        scheduleAutosave()
        runAIIfNeeded()
    }

    public func makeDebugTrace() -> GameTrace {
        GameTrace(initial: traceInitialSnapshot, actions: traceActions)
    }

    /// Export trace plus rules fingerprint and optional human seat for offline tooling / fixtures.
    public func makeGameplayTraceEnvelope(appVersion: String? = nil) -> GameplayTraceEnvelope {
        let trace = makeDebugTrace()
        let fp = GameplayTraceEnvelope.fingerprint(for: trace.initial.state)
        let ver = appVersion ?? (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
        return GameplayTraceEnvelope(
            trace: trace,
            rulesFingerprint: fp,
            appVersion: ver,
            humanSeatRaw: humanSeat.rawValue
        )
    }

    public func makeGameplayTraceExportData(appVersion: String? = nil) throws -> Data {
        try makeGameplayTraceEnvelope(appVersion: appVersion).jsonData()
    }

    public func loadFromDebugTrace(_ trace: GameTrace) throws {
        cancelBackgroundTasks()
        clearCompletedTrickLinger()
        lastAIRationale = nil
        history.removeAll(keepingCapacity: true)
        let replayed = try trace.replay(using: engine)
        state = replayed
        // Reset trace to the newly loaded state, so future copies are incremental.
        traceInitialSnapshot = GameSnapshot(state: state)
        traceActions.removeAll(keepingCapacity: true)
        scheduleAutosave(immediate: true)
        runAIIfNeeded()
    }

    public func startNewGame(seed: UInt64 = UInt64(Date().timeIntervalSince1970)) {
        cancelBackgroundTasks()
        clearCompletedTrickLinger()
        lastAIRationale = nil
        history.removeAll(keepingCapacity: true)
        let dealer = drawForShakeDealer(seed: seed)
        var rules = state.rules
        rules.goal = (settings.matchGoal == .marks7) ? .marks(target: 7) : .points(target: 250)
        state = GameState(rules: rules, seed: seed, dealer: dealer)
        traceInitialSnapshot = GameSnapshot(state: state)
        traceActions.removeAll(keepingCapacity: true)
        send(.newHand)
    }

    /// Guided drill: fresh deal with you first to speak in the auction (see `DrillLibrary`).
    public func startOpeningBidDrill() throws {
        try loadFromDebugTrace(DrillLibrary.openingBidFirstSpeakerTrace())
    }

    private func drawForShakeDealer(seed: UInt64) -> Seat {
        // Draw-for-shake: each seat draws one domino; highest pip total is the shaker/dealer.
        // Ties are broken by re-drawing among tied seats.
        var rng = SeededRNG(seed)
        var candidates = Seat.allCases
        while candidates.count > 1 {
            // Draw one for each candidate from a fresh shuffled deck.
            let deck = DominoFactory.doubleSix().shuffled(using: &rng)
            var bestTotal = Int.min
            var best: [Seat] = []
            for (i, seat) in candidates.enumerated() {
                let d = deck[i]
                let total = d.pipsTotal
                if total > bestTotal {
                    bestTotal = total
                    best = [seat]
                } else if total == bestTotal {
                    best.append(seat)
                }
            }
            candidates = best
        }
        return candidates.first ?? .north
    }

    // MARK: - Persistence

    private var saveURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("domino42_snapshot_v2.json")
    }
    private var statsURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("domino42_stats_v1.json")
    }
    private var settingsURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("domino42_settings_v1.json")
    }
    private var adaptiveAIURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("domino42_adaptive_ai_v1.json")
    }

    public var hasSavedGame: Bool {
        FileManager.default.fileExists(atPath: saveURL.path)
    }

    public func loadIfPresent() {
        cancelBackgroundTasks()
        do {
            let data = try Data(contentsOf: saveURL)
            let snap = try JSONDecoder().decode(GameSnapshot.self, from: data)
            clearCompletedTrickLinger()
            lastAIRationale = nil
            state = snap.state
            history.removeAll(keepingCapacity: true)
            traceInitialSnapshot = snap
            traceActions.removeAll(keepingCapacity: true)
            runAIIfNeeded()
        } catch {
            // ignore missing/corrupt
        }

        do {
            let data = try Data(contentsOf: statsURL)
            stats = try JSONDecoder().decode(GameStats.self, from: data)
        } catch {
            // ignore
        }

        do {
            let data = try Data(contentsOf: settingsURL)
            suppressSettingsAutosave = true
            defer { suppressSettingsAutosave = false }
            let loaded = try JSONDecoder().decode(AppSettings.self, from: data)
            settings = loaded
        } catch {
            // ignore missing/corrupt; defaults remain
        }

        do {
            let data = try Data(contentsOf: adaptiveAIURL)
            adaptiveAIStore = try JSONDecoder().decode(AdaptiveAIStoreSnapshot.self, from: data)
        } catch {
            // ignore missing/corrupt; defaults remain
        }

        // Ensure we always have a valid active profile + stats entry.
        if !adaptiveAIStore.profiles.contains(where: { $0.id == adaptiveAIStore.activeProfileID }) {
            adaptiveAIStore = .freshDefault()
            saveAdaptiveAIStore()
        } else if adaptiveAIStore.statsByProfileID[adaptiveAIStore.activeProfileID] == nil {
            adaptiveAIStore.statsByProfileID[adaptiveAIStore.activeProfileID] = AdaptiveAIStats()
            saveAdaptiveAIStore()
        }
    }

    public func flushAutosaveNow() {
        autosaveTask?.cancel()
        autosaveTask = nil
        autosave()
    }

    private func scheduleAutosave(immediate: Bool = false) {
        autosaveTask?.cancel()
        if immediate {
            autosave()
            return
        }
        // Debounce frequent state changes (AI can generate many actions quickly).
        autosaveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled else { return }
            self.autosave()
        }
    }

    private func autosave() {
        let snap = GameSnapshot(state: state)
        do {
            let data = try JSONEncoder().encode(snap)
            try data.write(to: saveURL, options: [.atomic])
#if canImport(UIKit)
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: saveURL.path)
#endif
        } catch {
            // ignore
        }
    }

    private func saveStats() {
        do {
            let data = try JSONEncoder().encode(stats)
            try data.write(to: statsURL, options: [.atomic])
#if canImport(UIKit)
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: statsURL.path)
#endif
        } catch {
            // ignore
        }
    }

    private func saveSettingsToDisk() {
        do {
            let data = try JSONEncoder().encode(settings)
            try data.write(to: settingsURL, options: [.atomic])
#if canImport(UIKit)
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: settingsURL.path)
#endif
        } catch {
            // ignore
        }
    }

    private func saveAdaptiveAIStore() {
        do {
            let data = try JSONEncoder().encode(adaptiveAIStore)
            try data.write(to: adaptiveAIURL, options: [.atomic])
#if canImport(UIKit)
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: adaptiveAIURL.path)
#endif
        } catch {
            // ignore
        }
    }

    public func clearStatistics() {
        stats.clearAll()
        saveStats()
    }

    /// Runs AI automatically any time it's an AI seat's turn.
    private func runAIIfNeeded() {
        guard !isRunningAI else { return }

        let needsAI: Bool
        switch state.phase {
        case .bidding(let current, _): needsAI = (current != humanSeat)
        case .selectingMarkBidType(let by, _): needsAI = (by != humanSeat)
        case .selectingTrump(let by, _): needsAI = (by != humanSeat)
        case .selectingDoubles(let by, _): needsAI = (by != humanSeat)
        case .selectingNelloDoubles(let by): needsAI = (by != humanSeat)
        case .playing(_, let current, _, _, _): needsAI = (current != humanSeat)
        default: needsAI = false
        }

        guard needsAI else { return }
        isRunningAI = true

        aiTask?.cancel()
        aiTask = Task { @MainActor in
            defer { self.isRunningAI = false }
            var safety = 0
            while safety < 2000 {
                safety += 1
                if !self.isAITurnNow() { break }
                // Wait until the “completed trick” overlay clears so the 4th tile (often partner) stays visible.
                var waitSpins = 0
                while self.completedTrickLinger != nil, waitSpins < 240 {
                    waitSpins += 1
                    try? await Task.sleep(nanoseconds: 50_000_000)
                }
                // Pause *before* each AI step so the first opponent after a human play isn’t instant.
                let preDelay = self.aiPreStepDelayNanoseconds(phase: self.state.phase)
                if preDelay > 0 {
                    try? await Task.sleep(nanoseconds: preDelay)
                }
                let before = self.aiSignature()
                guard self.stepAIOnce() else { break }
                let after = self.aiSignature()
                if before == after { break }
                if !self.isAITurnNow() { break }
            }
        }
    }

    private func cancelBackgroundTasks() {
        aiTask?.cancel()
        aiTask = nil
        lingerClearTask?.cancel()
        lingerClearTask = nil
        autosaveTask?.cancel()
        autosaveTask = nil
    }

    private func autoSkipIfHumanAlreadyPassedOut() {
        // Prevent “I passed, and it still came back to me” loops.
        // If a snapshot or edge case ever produces a bidding state where it's the human's turn
        // but they've already passed out, advance immediately by applying another `.pass`
        // (which is a no-op on `passedOut` but advances `current`).
        var safety = 0
        while safety < 4 {
            safety += 1
            guard case .bidding(let current, let highest) = state.phase else { return }
            guard current == humanSeat else { return }
            guard highest.passedOut.contains(humanSeat) else { return }
            // Don't auto-pass if rules say this seat is forced to open.
            let legal = engine.legalBids(state: state, seat: humanSeat, hideRareBids: settings.toAIConfig().hideRareBids)
            if !legal.isEmpty { return }
            _ = applyWithoutTrigger(.bid(seat: humanSeat, contract: .pass))
        }
    }

    private func aiStepDelayNanoseconds() -> UInt64 {
        switch settings.animationSpeed {
        case .off: return 0
        case .fast: return 320_000_000
        case .normal: return 720_000_000
        }
    }

    /// Delay before each AI action. Uses animation pacing; during play, if animations are “off”,
    /// still use a short pause so the next seat doesn’t snap instantly after the human.
    private func aiPreStepDelayNanoseconds(phase: Phase) -> UInt64 {
        let base = aiStepDelayNanoseconds()
        if base > 0 { return base }
        if case .playing = phase { return 480_000_000 }
        return 0
    }

    /// How long the finished trick stays visible after the 4th domino is played.
    private func trickLingerHoldNanoseconds() -> UInt64 {
        switch settings.animationSpeed {
        case .off: return 650_000_000
        case .fast: return 900_000_000
        case .normal: return 1_400_000_000
        }
    }

    private func clearCompletedTrickLinger() {
        lingerClearTask?.cancel()
        lingerClearTask = nil
        completedTrickLinger = nil
    }

    private func processTrickLingerTransition(action: GameAction, phaseBefore: Phase) {
        switch action {
        case .newHand, .acknowledgeHandSummary:
            clearCompletedTrickLinger()
            return
        default:
            break
        }

        guard case .play(let seat, let domino) = action else { return }

        if case .playing(_, _, _, _, let trickBefore) = phaseBefore, trickBefore.plays.isEmpty {
            clearCompletedTrickLinger()
            return
        }

        guard case .playing(_, _, _, let trumpBefore, let trickBefore) = phaseBefore,
              trickBefore.plays.count == 3
        else {
            return
        }

        var finished = trickBefore
        finished.plays.append(Trick.Play(seat: seat, domino: domino))
        lingerClearTask?.cancel()
        lingerGeneration += 1
        let gen = lingerGeneration
        completedTrickLinger = (finished, trumpBefore)
        let hold = trickLingerHoldNanoseconds()
        lingerClearTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: hold)
            guard !Task.isCancelled, self.lingerGeneration == gen else { return }
            self.completedTrickLinger = nil
        }
    }

    private func stepAIOnce() -> Bool {
        switch state.phase {
        case .bidding(let current, let highest):
            guard current != humanSeat else { return false }
            let config = aiConfigForOpponents()
            let legal = engine.legalBids(state: state, seat: current, hideRareBids: config.hideRareBids)
            guard !legal.isEmpty else { return false }
            let proposed = ai.chooseBid(state: state, seat: current, config: config)
#if DEBUG
            assert(legal.contains(proposed), "AI proposed illegal bid \(proposed.displayName)")
#endif
            let bid = legal.contains(proposed) ? proposed : (legal.contains(.pass) ? .pass : legal[0])
            if settings.explainAIChoicesEnabled {
                lastAIRationale = AIRationale.afterBid(seat: current, contract: bid, bidState: highest)
            }
            _ = applyWithoutTrigger(.bid(seat: current, contract: bid))
            return true

        case .selectingMarkBidType(let by, let marks):
            guard by != humanSeat else { return false }
            let config = aiConfigForOpponents()
            let legal = engine.legalMarkBidTypes(state: state, seat: by, marks: marks)
            guard !legal.isEmpty else { return false }
            let proposed = ai.chooseMarkBidType(state: state, seat: by, marks: marks, config: config)
            let chosen = legal.contains(proposed) ? proposed : (legal.contains(.high) ? .high : legal[0])
            if settings.explainAIChoicesEnabled {
                lastAIRationale = AIRationale.afterMarkBidType(chosen)
            }
            _ = applyWithoutTrigger(.selectMarkBidType(seat: by, type: chosen))
            return true

        case .selectingTrump(let by, let contract):
            guard by != humanSeat else { return false }
            let config = aiConfigForOpponents()
            let legal = engine.legalTrumpChoices(state: state, seat: by)
            guard !legal.isEmpty else { return false }
            let proposed = ai.chooseTrump(state: state, seat: by, contract: contract, config: config)
#if DEBUG
            assert(legal.contains(proposed), "AI proposed illegal trump \(proposed.displayName)")
#endif
            let trump = legal.contains(proposed) ? proposed : legal[0]
            if settings.explainAIChoicesEnabled {
                lastAIRationale = AIRationale.afterTrumpChoice(contract: contract, trump: trump)
            }
            _ = applyWithoutTrigger(.selectTrump(seat: by, trump: trump))
            return true

        case .selectingDoubles(let by, _):
            guard by != humanSeat else { return false }
            let legal = engine.legalDoublesHandles(state: state, seat: by)
            guard !legal.isEmpty else { return false }
            let proposed = ai.chooseDoublesHandle(state: state, seat: by, config: aiConfigForOpponents())
#if DEBUG
            assert(legal.contains(proposed), "AI proposed illegal doubles handle \(proposed.displayName)")
#endif
            let handle = legal.contains(proposed) ? proposed : legal[0]
            if settings.explainAIChoicesEnabled {
                lastAIRationale = AIRationale.afterDoublesHandle(handle)
            }
            _ = applyWithoutTrigger(.selectDoubles(seat: by, handle: handle))
            return true

        case .selectingNelloDoubles(let by):
            guard by != humanSeat else { return false }
            let proposed = ai.chooseNelloDoublesMode(state: state, seat: by, config: aiConfigForOpponents())
            if settings.explainAIChoicesEnabled {
                lastAIRationale = AIRationale.afterNelloDoublesMode(proposed)
            }
            _ = applyWithoutTrigger(.selectNelloDoubles(seat: by, mode: proposed))
            return true

        case .playing(_, let current, let contract, let trump, let trickBefore):
            guard current != humanSeat else { return false }
            let legal = engine.legalPlays(state: state, seat: current)
            guard !legal.isEmpty else { return false }
            let cfg = aiConfigForOpponents()
            let candidate = EndgameLookahead.pickIfEndgame(state: state, seat: current, config: cfg, engine: engine)
                ?? ai.choosePlay(state: state, seat: current, config: cfg)
            let play = (candidate != nil && legal.contains(candidate!)) ? candidate! : legal[0]
#if DEBUG
            assert(legal.contains(play), "AI attempted illegal play \(play)")
#endif
            var trickForLine = trickBefore
            trickForLine.plays.append(Trick.Play(seat: current, domino: play))
            if settings.explainAIChoicesEnabled {
                lastAIRationale = AIRationale.afterPlay(
                    seat: current,
                    domino: play,
                    contract: contract,
                    trump: trump,
                    trick: trickForLine
                )
            }
            if applyWithoutTrigger(.play(seat: current, domino: play)) {
                return true
            }
            return false

        default:
            return false
        }
    }

    private func aiConfigForOpponents() -> AIConfig {
        var cfg = settings.toAIConfig()
        guard settings.adaptiveAIEnabled else { return cfg }
        let pid = adaptiveAIStore.activeProfileID
        let stats = adaptiveAIStore.statsByProfileID[pid] ?? AdaptiveAIStats()
        let policy = AdaptiveAIPolicy.from(stats: stats)
        cfg = policy.apply(to: cfg)
        return cfg
    }

    @discardableResult
    private func applyWithoutTrigger(_ action: GameAction) -> Bool {
        do {
            let phaseBefore = state.phase
            var s = state
            try engine.reduce(state: &s, action: action)
            state = s
            // Record AI/internal actions too so exported traces are fully replayable.
            traceActions.append(action)
            processTrickLingerTransition(action: action, phaseBefore: phaseBefore)
            scheduleAutosave()
            return true
        } catch {
            // ignore
            return false
        }
    }

    private func isAITurnNow() -> Bool {
        switch state.phase {
        case .bidding(let current, _): return current != humanSeat
        case .selectingMarkBidType(let by, _): return by != humanSeat
        case .selectingTrump(let by, _): return by != humanSeat
        case .selectingDoubles(let by, _): return by != humanSeat
        case .selectingNelloDoubles(let by): return by != humanSeat
        case .playing(_, let current, _, _, _): return current != humanSeat
        default: return false
        }
    }

    private func aiSignature() -> String {
        // Used only to detect “no progress” loops.
        let phase: String
        switch state.phase {
        case .bidding(let current, let highest):
            phase = "bidding:\(current.rawValue):\(highest.bidder?.rawValue ?? -1):\(highest.contract?.displayName ?? "-"):passedOut\(highest.passedOut.count)"
        case .selectingMarkBidType(let by, let marks):
            phase = "markType:\(by.rawValue):\(marks)"
        case .selectingTrump(let by, let contract):
            phase = "trump:\(by.rawValue):\(contract.displayName)"
        case .selectingDoubles(let by, let contract):
            phase = "doubles:\(by.rawValue):\(contract.displayName)"
        case .selectingNelloDoubles(let by):
            phase = "nelloDoubles:\(by.rawValue)"
        case .playing(let bidder, let current, let contract, let trump, let trick):
            phase = "play:\(bidder.rawValue):\(current.rawValue):\(contract.displayName):\(trump.displayName):\(trick.plays.count)"
        case .handSummary:
            phase = "summary"
        case .gameOver(let w):
            phase = "over:\(w.rawValue)"
        }
        let handsCount = state.hands.values.map { $0.count }.reduce(0, +)
        let tricksCount = (state.tricksWon[.us]?.count ?? 0) + (state.tricksWon[.them]?.count ?? 0)
        let sig = "\(phase)|hands:\(handsCount)|tricks:\(tricksCount)"
        lastAISignature = sig
        return sig
    }
}

/// Deterministic RNG for UI-side “draw for shake”.
private struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(_ seed: UInt64) { self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

