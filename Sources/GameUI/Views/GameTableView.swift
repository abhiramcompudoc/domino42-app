import SwiftUI
import GameCore
#if os(iOS)
import UIKit
#endif

public struct GameTableView: View {
    @ObservedObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingTricks = false
    @State private var showingBidDialog = false
    @State private var showingTrumpDialog = false
    @State private var showingDoublesDialog = false
    @State private var showingNelloDoublesDialog = false
    @State private var showingHandSummary = false
    @State private var showIllegalPlayAlert = false
    @State private var illegalPlayMessage = "You can’t play that tile."
    @State private var showingMarkBidTypeDialog = false
    @State private var showHudDetails = false
    @State private var showingHudDetailsSheet = false
    /// Defers `HandSummaryDialog` until the last trick linger clears and a minimum pause has elapsed (see `scheduleDeferredHandSummarySheet()`).
    @State private var handSummaryPresentationTask: Task<Void, Never>?
    @State private var trickTablePulseScale: CGFloat = 1.0
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    private var humanSeat: Seat { store.humanSeat }

    public init(store: GameStore) {
        self.store = store
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            ZStack {
                DesignTheme.background(highContrast: store.settings.highContrastEnabled)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    hudRow
                        .padding(.horizontal, 10)
                        .padding(.top, 2)

                    Spacer(minLength: 0)

                    promptRow
                        .padding(.vertical, 4)

                    tableArea
                        .padding(.horizontal, 10)

                    Spacer(minLength: 0)
                }
            }

            tableDialogsLayer
                .zIndex(dialogLayerZIndex)

        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                playingContractTrumpStrip
                handRow
                bottomBar
                    .padding(.horizontal, 10)
            }
            .padding(.bottom, 6)
            .padding(.top, 4)
            .padding(.horizontal, 4)
            .background(playerHandChromeBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.black.opacity(0.10), lineWidth: 1)
            )
            .padding(.horizontal, 10)
        }
        .navigationBarBackButtonHidden(true)
        #if os(iOS)
        .toolbar(.hidden, for: .navigationBar)
        #endif
        .onAppear {
            if case .bidding = store.state.phase, (store.state.hands[humanSeat]?.isEmpty ?? true) {
                store.send(.newHand)
            }
            syncSheetsToPhase()
        }
        .sheet(isPresented: $showingTricks) {
            TricksOverlay(store: store)
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showingHudDetailsSheet) {
            HudDetailsSheet(store: store, seatName: seatName, seatAbbrev: seatAbbrev)
                .presentationDetents([.medium, .large])
        }
        .alert("Illegal play", isPresented: $showIllegalPlayAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(illegalPlayMessage)
        }
        .onChange(of: store.state.phase) { _ in
            syncSheetsToPhase()
        }
        .onChange(of: store.completedTrickLinger != nil) { hasLinger in
            guard hasLinger else {
                trickTablePulseScale = 1.0
                return
            }
            PlayTableHaptics.trickSettled()
            guard !accessibilityReduceMotion else { return }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.52)) {
                trickTablePulseScale = 1.012
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                    trickTablePulseScale = 1.0
                }
            }
        }
        .onDisappear {
            cancelHandSummaryPresentationTask()
            showingHandSummary = false
        }
    }

    /// Space reservation is handled by `safeAreaInset` to maximize the table area.

    private var playerHandChromeBackground: Color {
        Color(red: 0.06, green: 0.06, blue: 0.07).opacity(0.94)
    }

    /// Hand floats above the table so tiles stay visible; choice dialogs must sit **above** the hand or taps (e.g. “30”) hit the hand strip instead.
    private var handStripZIndex: Double { showingHandSummary ? 8 : 48 }
    private var sheetChoiceModalActive: Bool {
        showingBidDialog || showingTrumpDialog || showingDoublesDialog || showingNelloDoublesDialog || showingMarkBidTypeDialog
    }
    private var dialogLayerZIndex: Double {
        if showingHandSummary { return 55 }
        if sheetChoiceModalActive { return 60 }
        return 28
    }

    @ViewBuilder
    private var tableDialogsLayer: some View {
        if showingBidDialog {
            ApkBidDialog(store: store, seat: humanSeat) {
                showingBidDialog = false
            }
        }
        if showingTrumpDialog, case .selectingTrump(let trumpSeat, _) = store.state.phase {
            ApkTrumpDialog(store: store, seat: trumpSeat) {
                showingTrumpDialog = false
            }
        }
        if showingDoublesDialog, case .selectingDoubles(let doublesSeat, _) = store.state.phase {
            ApkDoublesDialog(store: store, seat: doublesSeat) {
                showingDoublesDialog = false
            }
        }
        if showingNelloDoublesDialog, case .selectingNelloDoubles(let by) = store.state.phase {
            ApkNelloDoublesDialog(store: store, seat: by) {
                showingNelloDoublesDialog = false
            }
        }
        if showingHandSummary {
            HandSummaryDialog(store: store) {
                showingHandSummary = false
            }
        }
        if showingMarkBidTypeDialog, case .selectingMarkBidType(let by, _) = store.state.phase {
            ApkMarkBidTypeDialog(store: store, seat: by) {
                showingMarkBidTypeDialog = false
            }
        }
    }

    private func cancelHandSummaryPresentationTask() {
        handSummaryPresentationTask?.cancel()
        handSummaryPresentationTask = nil
    }

    /// After the last play, `GameStore` keeps the finished trick in `completedTrickLinger` briefly; showing the hand summary immediately stacks above it. Wait for linger to end, then enforce a short minimum pause before the sheet.
    private func scheduleDeferredHandSummarySheet() {
        cancelHandSummaryPresentationTask()
        showingHandSummary = false
        showingBidDialog = false
        showingTrumpDialog = false
        showingDoublesDialog = false
        showingNelloDoublesDialog = false
        showingMarkBidTypeDialog = false

        let entered = Date()
        let minimumHandSummaryPauseSeconds: TimeInterval = max(0, min(2.5, store.settings.handSummaryPauseSeconds))

        handSummaryPresentationTask = Task { @MainActor in
            var spins = 0
            while store.completedTrickLinger != nil, spins < 240 {
                spins += 1
                try? await Task.sleep(nanoseconds: 50_000_000)
                if Task.isCancelled { return }
            }
            let elapsed = Date().timeIntervalSince(entered)
            let remaining = minimumHandSummaryPauseSeconds - elapsed
            if remaining > 0 {
                try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            }
            guard !Task.isCancelled else { return }
            guard case .handSummary = store.state.phase else { return }
            showingHandSummary = true
        }
    }

    private func syncSheetsToPhase() {
        if case .handSummary = store.state.phase {
            scheduleDeferredHandSummarySheet()
        } else {
            cancelHandSummaryPresentationTask()
            showingHandSummary = false
        }

        switch store.state.phase {
        case .handSummary:
            break
        case .bidding(let current, let highest):
            if current == humanSeat {
                // Auto-open the bid menu only when this is your *last chance* to act in the current auction
                // (APK-style UX: avoid repeatedly popping the bid dialog after you've already passed once).
                let humanAlreadyOpened: Bool = store.state.biddingLog.contains { $0.seat == humanSeat && $0.contract != .pass }
                let lastChanceToBidAgain: Bool = {
                    if highest.contract == nil {
                        // No opening bid yet: only auto-open if we're forcing the last bidder to open.
                        return store.state.rules.forceLastBidder &&
                            highest.passedOut.count == 3 &&
                            current == store.state.dealer
                    }
                    // There is a high bid: the auction closes after 3 consecutive passes.
                    // With pass-out auctions, we never auto-open here.
                    return false
                }()
                // If we've already opened with a real bid, don't prompt again in this auction.
                showingBidDialog = lastChanceToBidAgain && !humanAlreadyOpened
            } else {
                showingBidDialog = false
            }
            showingTrumpDialog = false
            showingDoublesDialog = false
            showingNelloDoublesDialog = false
            showingMarkBidTypeDialog = false
        case .selectingMarkBidType(let by, _):
            showingMarkBidTypeDialog = (by == humanSeat)
            showingBidDialog = false
            showingTrumpDialog = false
            showingDoublesDialog = false
            showingNelloDoublesDialog = false
        case .selectingTrump(let by, _):
            showingTrumpDialog = (by == humanSeat)
            showingBidDialog = false
            showingDoublesDialog = false
            showingNelloDoublesDialog = false
            showingMarkBidTypeDialog = false
        case .selectingDoubles(let by, _):
            showingDoublesDialog = (by == humanSeat)
            showingBidDialog = false
            showingTrumpDialog = false
            showingNelloDoublesDialog = false
            showingMarkBidTypeDialog = false
        case .selectingNelloDoubles(let by):
            showingNelloDoublesDialog = (by == humanSeat)
            showingBidDialog = false
            showingTrumpDialog = false
            showingDoublesDialog = false
            showingMarkBidTypeDialog = false
        default:
            showingBidDialog = false
            showingTrumpDialog = false
            showingDoublesDialog = false
            showingNelloDoublesDialog = false
            showingMarkBidTypeDialog = false
        }
    }

    private var hudRow: some View {
        ZStack(alignment: .topLeading) {
            DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        phasePill
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Turn: \(turnSeatLabel)")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                                .minimumScaleFactor(0.75)
                                .fixedSize(horizontal: false, vertical: true)
                            if case .playing = store.state.phase {
                                EmptyView()
                            } else {
                                Text("Trump: \(hudTrumpInline)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.primary.opacity(0.88))
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.75)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Button {
                            showingHudDetailsSheet = true
                        } label: {
                            Text("Details")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.primary.opacity(0.92))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.black.opacity(0.06)))
                                .overlay(Capsule().stroke(Color.black.opacity(0.12), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 10) {
                        Text(hudLine2Summary)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(.primary.opacity(0.86))
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Text(hudScoreSummary)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.primary.opacity(0.90))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .monospacedDigit()
                    }

                    if store.settings.explainAIChoicesEnabled, let line = store.lastAIRationale, !line.isEmpty {
                        Text(line)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                // Leave room for back button so it never overlaps the text.
                .padding(.leading, 44)
            }

            backButton
                .offset(x: 6, y: 6)
        }
    }

    private var backButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary.opacity(0.92))
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.black.opacity(0.06)))
                .overlay(Circle().stroke(Color.black.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Back")
    }

    private var hudStatusSummary: String {
        switch store.state.phase {
        case .bidding(_, let highest):
            if let c = highest.contract, let who = highest.bidder {
                return "High bid \(c.displayName) by \(seatName(who))"
            }
            return "Nobody has a high bid yet"
        case .selectingTrump(let by, let contract):
            return "\(seatName(by)) selecting trump · \(contract.displayName)"
        case .selectingDoubles(let by, let contract):
            return "\(seatName(by)) selecting doubles · \(contract.displayName)"
        case .selectingNelloDoubles(let by):
            return "\(seatName(by)) selecting Nel-O doubles"
        case .selectingMarkBidType(let by, let marks):
            return "\(seatName(by)) selecting bid type · \(marks) Marks"
        case .playing(let bidder, _, let contract, let trump, _):
            return "\(seatName(bidder)) · \(contract.displayName) · \(trump.hudDisplayName)"
        case .handSummary:
            return "Hand complete"
        case .gameOver(let winner):
            return "Game over · \(winner == .us ? "Us" : "Them")"
        }
    }

    private var hudScoreSummary: String {
        switch store.state.rules.goal {
        case .points:
            // Keep the HUD tight: show live match points (includes current hand while playing).
            let us = displayedMatchPoints(us: true)
            let them = displayedMatchPoints(us: false)
            return "Us \(us) · Them \(them)"
        case .marks(let target):
            let s = store.state.scoreboard
            return "Us \(s.marksUs)/\(target) · Them \(s.marksThem)/\(target)"
        }
    }

    private var hudLine2Summary: String {
        switch store.state.phase {
        case .bidding(let current, _):
            return "\(hudStatusSummary) — Turn: \(current == humanSeat ? "You" : seatName(current))"
        case .playing(_, let current, _, _, _):
            return current == humanSeat ? "Your turn" : "\(seatName(current)) is playing…"
        case .selectingTrump(let by, let contract):
            return "\(seatName(by)) choosing trump — \(contract.displayName)"
        case .selectingDoubles(let by, let contract):
            return "\(seatName(by)) choosing doubles — \(contract.displayName)"
        case .selectingNelloDoubles(let by):
            return "\(seatName(by)) choosing Nel-O doubles"
        case .selectingMarkBidType(let by, let marks):
            return "\(seatName(by)) choosing bid type — \(marks) Marks"
        default:
            return ""
        }
    }

    private var phasePill: some View {
        let label: String = switch store.state.phase {
        case .bidding: "Bidding"
        case .selectingTrump: "Trump"
        case .selectingDoubles: "Doubles"
        case .selectingNelloDoubles: "Nel-O"
        case .selectingMarkBidType: "Bid type"
        case .playing: "Playing"
        case .handSummary: "Summary"
        case .gameOver: "Game over"
        }
        return Text(label)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.primary.opacity(0.92))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.black.opacity(0.06)))
            .overlay(Capsule().stroke(Color.black.opacity(0.10), lineWidth: 1))
    }

    private var turnSeatLabel: String {
        switch store.state.phase {
        case .bidding(let current, _): return current == humanSeat ? "You" : seatName(current)
        case .playing(_, let current, _, _, _): return current == humanSeat ? "You" : seatName(current)
        case .selectingTrump(let by, _): return by == humanSeat ? "You" : seatName(by)
        case .selectingDoubles(let by, _): return by == humanSeat ? "You" : seatName(by)
        case .selectingNelloDoubles(let by): return by == humanSeat ? "You" : seatName(by)
        case .selectingMarkBidType(let by, _): return by == humanSeat ? "You" : seatName(by)
        default: return "—"
        }
    }

    private var hudTrumpInline: String {
        switch store.state.phase {
        case .playing(_, _, _, let trump, _):
            return trump.hudDisplayName
        case .selectingTrump:
            return "Choosing…"
        case .selectingDoubles:
            return "Doubles (handle…)"
        case .selectingNelloDoubles:
            return "Nel-O (doubles…)"
        case .bidding, .selectingMarkBidType, .handSummary, .gameOver:
            return "—"
        }
    }

    private var bidderBox: some View {
        let (bidder, bid, trump) = currentHudValues()
        return DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Status")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.72))
                    Spacer(minLength: 0)
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) { showHudDetails.toggle() }
                    } label: {
                        Text(showHudDetails ? "Hide" : "Details")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary.opacity(0.82))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.white.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                }
                if case .bidding(let current, let highest) = store.state.phase {
                    // During the auction, "Bidder" reads like whose turn it is; separate high bid vs turn.
                    hudLine(title: "High bid", value: highest.contract?.displayName ?? "—")
                    hudLine(title: "By", value: highest.bidder.map { seatName($0) } ?? "—")
                    hudLine(title: "Turn", value: current == humanSeat ? "You" : seatName(current))
                } else {
                    hudLine(title: "Bidder", value: bidder)
                    hudLine(title: "Bid", value: bid)
                    hudLine(title: "Trump", value: trump)
                }
                if showHudDetails, let auction = auctionSummaryText() {
                    Divider().overlay(Color.white.opacity(0.20))
                    Text("Bidding")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.72))
                    Text(auction)
                        .font(.system(size: 10, weight: .regular, design: .monospaced))
                        .foregroundStyle(.primary.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                        .lineLimit(3)
                }
                if showHudDetails,
                   case .playing(_, _, _, let trump, let trick) = store.state.phase,
                   let led = store.engine.ledSuit(trick: trick, trump: trump),
                   let ledDomino = trick.plays.first?.domino {
                    Divider().overlay(Color.white.opacity(0.20))
                    Text("Trick")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.72))
                    hudLine(title: "Led suit", value: led.trumpLabel)
                    hudLine(title: "Led tile", value: "\(ledDomino.a)-\(ledDomino.b)")
                }
            }
        }
    }

    private func auctionSummaryText() -> String? {
        let log = store.state.biddingLog
        guard !log.isEmpty else { return nil }
        return log.suffix(12).map { "\(seatAbbrev($0.seat)):\($0.contract.displayName)" }.joined(separator: " · ")
    }

    private var scoreboardBox: some View {
        let s = store.state.scoreboard
        let colLabel: CGFloat = 42
        let colNum: CGFloat = 44
        return DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Score")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary.opacity(0.72))

                HStack(spacing: 6) {
                    Text(" ")
                        .frame(width: colLabel, alignment: .leading)
                    Text("Pts")
                        .frame(width: colNum, alignment: .center)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("Mk")
                        .frame(width: colNum, alignment: .center)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("Gm")
                        .frame(width: colNum, alignment: .center)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.88))

                HStack(spacing: 6) {
                    Text("Us")
                        .foregroundStyle(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                        .frame(width: colLabel, alignment: .leading)
                    scoreboardPtsCell(us: true, width: colNum)
                    scoreboardValue("\(s.marksUs)", width: colNum)
                    scoreboardValue("\(s.gamesUs)", width: colNum)
                }
                HStack(spacing: 6) {
                    Text("Them")
                        .foregroundStyle(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                        .frame(width: colLabel, alignment: .leading)
                    scoreboardPtsCell(us: false, width: colNum)
                    scoreboardValue("\(s.marksThem)", width: colNum)
                    scoreboardValue("\(s.gamesThem)", width: colNum)
                }

                if case .playing = store.state.phase, bidderContractIsDead() {
                    Text("Set: bid cannot be made.")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Color.red.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                }

                if case .playing = store.state.phase, let q = store.state.quitEarlySuggestion {
                    HStack(spacing: 6) {
                        let isCheck = q.winnerFlag
                        Image(systemName: isCheck ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(isCheck ? DesignTheme.accent(highContrast: store.settings.highContrastEnabled).opacity(0.92) : Color.red.opacity(0.90))
                        Text(isCheck ? "Quit early: likely make" : "Quit early: likely set")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.primary.opacity(0.80))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                    )
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.10), lineWidth: 1)
                    )
                }

                if showHudDetails {
                    if case .handSummary = store.state.phase, let last = store.state.lastHand, !last.made {
                        Text("× marks the side that was set.")
                            .font(.system(size: 9, weight: .regular))
                            .foregroundStyle(Color.red.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    } else if case .playing = store.state.phase {
                        Text("Pts includes tricks this hand. Marks/games post at hand end.")
                            .font(.system(size: 9, weight: .regular))
                            .foregroundStyle(.white.opacity(0.62))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let hand = handInProgressSummary() {
                        Divider().overlay(Color.white.opacity(0.22))
                        Text(hand.title)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.72))
                        Text(hand.detail)
                            .font(.system(size: 10, weight: .regular, design: .monospaced))
                            .foregroundStyle(DesignTheme.accent(highContrast: store.settings.highContrastEnabled).opacity(0.92))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .font(.system(size: 12, weight: .regular))
        }
    }

    private func scoreboardValue(_ v: String, width: CGFloat) -> some View {
        Text(v)
            .foregroundStyle(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
            .frame(width: width, alignment: .center)
            .monospacedDigit()
    }

    /// APK-style “×” beside the team that was set (failed their bid) once the hand is scored.
    private func scoreboardPtsCell(us: Bool, width: CGFloat) -> some View {
        let pts = "\(displayedMatchPoints(us: us))"
        let showSet: Bool = {
            guard case .handSummary = store.state.phase, let last = store.state.lastHand, !last.made else { return false }
            let bidderIsUs = (last.bidderTeam == .us)
            return bidderIsUs == us
        }()
        return HStack(spacing: 3) {
            Text(pts)
                .foregroundStyle(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                .monospacedDigit()
            if showSet {
                Text("×")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.red.opacity(0.95))
            }
        }
        .frame(width: width, alignment: .center)
    }

    /// Upper bound on the bidding team’s final hand points if they won every remaining trick and all count still not in a finished trick.
    private func maxPossibleBidderHandPoints(bidder: Seat) -> Int {
        let bt = bidder.rulesetTeam
        let bidderNow = handTrickPoints(team: bt)
        let u = store.state.tricksWon[.us]?.count ?? 0
        let t = store.state.tricksWon[.them]?.count ?? 0
        let remainingTricks = 7 - (u + t)
        var countStillOut = store.state.hands.values.flatMap { $0 }.reduce(0) { $0 + $1.countPoints }
        if case .playing(_, _, _, _, let trick) = store.state.phase {
            countStillOut += trick.plays.reduce(0) { $0 + $1.domino.countPoints }
        }
        return bidderNow + remainingTricks + countStillOut
    }

    private func bidderContractIsDead() -> Bool {
        guard case .playing(let bidder, _, let contract, _, _) = store.state.phase else { return false }
        let bidderNow = handTrickPoints(team: bidder.rulesetTeam)
        switch contract {
        case .low:
            return bidderNow >= 21
        case .sevens, .splash, .plunge:
            return maxPossibleBidderHandPoints(bidder: bidder) < 42
        case .points(let target):
            return maxPossibleBidderHandPoints(bidder: bidder) < target
        case .marks, .noTrump:
            return maxPossibleBidderHandPoints(bidder: bidder) < 30
        default:
            return false
        }
    }

    private func handInProgressSummary() -> (title: String, detail: String)? {
        guard case .playing = store.state.phase else { return nil }
        let uTricks = store.state.tricksWon[.us]?.count ?? 0
        let tTricks = store.state.tricksWon[.them]?.count ?? 0
        let uPts = handTrickPoints(team: .us)
        let tPts = handTrickPoints(team: .them)
        let title = "This hand (tricks + count dominoes)"
        let detail = "Tricks \(uTricks)–\(tTricks) · count pts \(uPts)–\(tPts) (top Pts column already adds trick points)"
        return (title, detail)
    }

    private func handTrickPoints(team: Ruleset.Team) -> Int {
        let tricks = store.state.tricksWon[team] ?? []
        return tricks.count + tricks.flatMap { $0 }.reduce(0) { $0 + $1.countPoints }
    }

    /// Match points plus trick points won so far this hand (only while `.playing`).
    private func displayedMatchPoints(us: Bool) -> Int {
        let s = store.state.scoreboard
        let base = us ? s.pointsUs : s.pointsThem
        guard case .playing = store.state.phase else { return base }
        let hand = handTrickPoints(team: us ? .us : .them)
        return base + hand
    }

    /// Active trick, or the just-finished trick held for reading (partner’s 4th play).
    private func resolveTrickTableContext() -> (plays: [Trick.Play], trump: Trump, isLinger: Bool)? {
        if case .playing(_, _, _, let trump, let trick) = store.state.phase {
            if !trick.plays.isEmpty {
                return (trick.plays, trump, false)
            }
            if let l = store.completedTrickLinger {
                return (l.trick.plays, l.trump, true)
            }
            return nil
        }
        if let l = store.completedTrickLinger {
            return (l.trick.plays, l.trump, true)
        }
        return nil
    }

    private var tableArea: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let tileW = max(96, min(160, size * 0.38))
            let tileH = tileW * (164.0 / 324.0)
            // Increase separation between played tiles (especially top/bottom) without shrinking tiles.
            let offset = max(size * 0.24, tileH * 0.72)

            DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
                ZStack {
                    if let ctx = resolveTrickTableContext() {
                        ForEach(Array(ctx.plays.enumerated()), id: \.offset) { _, play in
                            DominoTileView(
                                domino: play.domino,
                                pipStyle: .black,
                                showsTrumpMarker: isTrumpDomino(domino: play.domino, trump: ctx.trump)
                            )
                            .frame(width: tileW, height: tileH)
                            .position(position(for: play.seat, size: size, offset: offset))
                        }
                    }
                }
            }
            .scaleEffect(trickTablePulseScale)
            .frame(width: size, height: size)
        }
        .aspectRatio(1.0, contentMode: .fit)
    }

    private func position(for seat: Seat, size: CGFloat, offset: CGFloat) -> CGPoint {
        let w = size
        let h = size
        let center = CGPoint(x: w * 0.5, y: h * 0.5)
        switch seat {
        case .north: return CGPoint(x: center.x, y: center.y - offset)
        case .east:  return CGPoint(x: center.x + offset, y: center.y)
        case .south: return CGPoint(x: center.x, y: center.y + offset)
        case .west:  return CGPoint(x: center.x - offset, y: center.y)
        }
    }

    private var playingContractTrumpStrip: some View {
        Group {
            if case .playing(_, _, let contract, let trump, let trick) = store.state.phase {
                HStack(alignment: .center, spacing: 8) {
                    Text(contract.displayName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary.opacity(0.95))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .layoutPriority(0)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text(trump.hudDisplayName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                        .layoutPriority(1)
                    if !trick.plays.isEmpty, let led = store.engine.ledSuit(trick: trick, trump: trump) {
                        Text("· Led \(led.trumpLabel)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.primary.opacity(0.82))
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.10))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                )
            }
        }
    }

    private var handRow: some View {
        let hand = store.state.hands[humanSeat] ?? []
        return GeometryReader { geo in
            let available = geo.size.width - 28
            let spacing: CGFloat = 2
            let tileW = floor((available - spacing * 3) / 4)
            let tileH = tileW * (164.0 / 324.0)

            let topRow = Array(hand.prefix(4))
            let bottomRow = Array(hand.dropFirst(4).prefix(3))

            VStack(spacing: 8) {
                HStack(spacing: spacing) {
                    ForEach(topRow, id: \.self) { d in
                        handTile(d, tileW: tileW, tileH: tileH)
                    }
                }
                HStack(spacing: spacing) {
                    Spacer(minLength: 0)
                    ForEach(bottomRow, id: \.self) { d in
                        handTile(d, tileW: tileW, tileH: tileH)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        .frame(height: 110)
    }

    private func handTile(_ d: Domino, tileW: CGFloat, tileH: CGFloat) -> some View {
        return Button {
            guard case .playing(_, let current, _, _, _) = store.state.phase, current == humanSeat else { return }
            let legal = store.engine.legalPlays(state: store.state, seat: humanSeat)
            guard legal.contains(d) else {
                store.recordHumanIllegalAttempt()
                illegalPlayMessage = "You can’t play that tile. You must follow suit if you can."
                showIllegalPlayAlert = true
                return
            }
            store.send(.play(seat: humanSeat, domino: d))
            PlayTableHaptics.humanTileCommitted()
        } label: {
            DominoTileView(domino: d, pipStyle: .black, showsTrumpMarker: false)
                .frame(width: tileW, height: tileH)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }
    // Intentionally no “legal highlighting”: we show all tiles equally and reject illegal taps with an alert.

    private var phasePrompt: String {
        switch store.state.phase {
        case .bidding(let current, let highest):
            if current == humanSeat {
                return highest.contract != nil ? "Tap Bid (below) to pass or raise." : "Select Bid"
            }
            return "Waiting for bid…"
        case .selectingMarkBidType:
            return "Select bid type…"
        case .selectingTrump(let by, _):
            return by == humanSeat ? "Select Trump" : "Waiting for trump…"
        case .playing(_, let current, _, _, let trick):
            if current == humanSeat {
                return trick.plays.isEmpty ? "You lead this trick" : "Your turn to follow"
            }
            return "Waiting for \(seatName(current))"
        case .handSummary:
            return "Hand complete"
        default:
            return "…"
        }
    }

    private var promptRow: some View {
        Group {
            if case .bidding(let current, let highest) = store.state.phase, current == humanSeat {
                let msg: String = {
                    if let c = highest.contract, let who = highest.bidder {
                        return "Your turn — high bid \(c.displayName) by \(seatName(who)). Pass or raise."
                    }
                    return "Your bid — open the bidding."
                }()
                promptBox(text: msg)
            } else if case .bidding(let current, _) = store.state.phase, current != humanSeat {
                promptBox(text: "Waiting for bid…")
            } else if case .selectingTrump(let by, _) = store.state.phase, by != humanSeat {
                promptBox(text: "Waiting for trump…")
            } else if case .selectingDoubles(let by, _) = store.state.phase, by != humanSeat {
                promptBox(text: "Waiting for doubles…")
            } else if case .selectingMarkBidType(let by, _) = store.state.phase, by == humanSeat {
                promptBox(text: "Select bid type (High / Low / Sevens)…")
            } else if case .selectingMarkBidType(let by, _) = store.state.phase, by != humanSeat {
                promptBox(text: "Waiting for bid type…")
            } else if case .playing(_, let current, _, _, let trick) = store.state.phase, current == humanSeat {
                let msg: String = {
                    if trick.plays.isEmpty { return "You lead — tap a tile to start the trick." }
                    if let led = trick.plays.first {
                        if case .playing(_, _, let contract, _, _) = store.state.phase,
                           (contract == .sevens || contract.isMarksSevens) {
                            return "Following \(seatAbbrev(led.seat)) (lead) — Sevens (no suit). Play your closest-to-7 tile."
                        }
                        if case .playing(_, _, _, let trump, _) = store.state.phase,
                           let suit = store.engine.ledSuit(trick: trick, trump: trump) {
                            return "Following \(seatAbbrev(led.seat)) (lead) — must follow \(suit.trumpLabel)."
                        }
                        return "Following \(seatAbbrev(led.seat)) (lead) — tap a legal tile."
                    }
                    return "Your play."
                }()
                promptBox(text: msg)
            } else if case .playing(_, let current, _, _, _) = store.state.phase, current != humanSeat {
                promptBox(text: "\(seatName(current)) is playing…")
            } else if case .handSummary = store.state.phase {
                promptBox(text: "Hand complete")
            } else {
                EmptyView()
            }
        }
    }

    private func promptBox(text: String) -> some View {
        DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
            Text(text)
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
        }
    }

    private var bottomBar: some View {
        HStack {
            Button {
                showingTricks = true
            } label: {
                Label("Tricks", systemImage: "rectangle.grid.2x2")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: 52, height: 52)
            }
            .buttonStyle(.plain)

            Spacer()

            if case .bidding(let current, _) = store.state.phase, current == humanSeat, !showingBidDialog {
                Button {
                    showingBidDialog = true
                } label: {
                    Text("Bid")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color(red: 0.22, green: 0.45, blue: 0.32)))
                }
                .buttonStyle(.plain)
            }

            Spacer()

            if showsUndoInToolbar {
                Button {
                    store.undoLast()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 22, weight: .semibold))
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(.plain)
                .disabled(!store.canUndo)
                .opacity(store.canUndo ? 1.0 : 0.4)
            }
        }
    }

    /// Undo only applies to bidding / trump setup; hide once trick play starts.
    private var showsUndoInToolbar: Bool {
        switch store.state.phase {
        case .bidding, .selectingMarkBidType, .selectingTrump, .selectingDoubles, .selectingNelloDoubles:
            return true
        case .playing, .handSummary, .gameOver:
            return false
        }
    }

    private func currentHudValues() -> (String, String, String) {
        switch store.state.phase {
        case .bidding(_, let highest):
            let bidder = highest.bidder.map { seatName($0) } ?? "-"
            let bid = highest.contract?.displayName ?? "-"
            return (bidder, bid, "-")
        case .selectingMarkBidType(let by, let marks):
            return (seatName(by), "\(marks) Marks", "-")
        case .selectingTrump(let by, let contract):
            return (seatName(by), contract.displayName, "Choosing…")
        case .selectingDoubles(let by, let contract):
            return (seatName(by), contract.displayName, "Doubles (handle)")
        case .selectingNelloDoubles(let by):
            return (seatName(by), "Nel-O", "Choosing…")
        case .playing(let bidder, _, let contract, let trump, _):
            return (seatName(bidder), contract.displayName, trump.hudDisplayName)
        default:
            return ("-", "-", "-")
        }
    }

    private func seatName(_ seat: Seat) -> String {
        if seat == humanSeat { return "You" }
        if seat == humanSeat.partner { return "Partner" }
        // “Left/Right” are screen-relative (West/East), not rotation-relative.
        if seat == .west { return "Opponent Left" }
        return "Opponent Right"
    }

    private func seatAbbrev(_ seat: Seat) -> String {
        if seat == humanSeat { return "You" }
        if seat == humanSeat.partner { return "P" }
        // “L/R” are screen-relative (West/East), not rotation-relative.
        if seat == .west { return "L" }
        return "R"
    }

    private func hudLine(title: String, value: String) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .frame(width: 54, alignment: .trailing)
                .foregroundStyle(.primary.opacity(0.85))
            Text(value)
                .foregroundStyle(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
        }
        .font(.system(size: 13, weight: .regular))
    }

    private func isTrumpDomino(domino: Domino, trump: Trump) -> Bool {
        store.engine.isDominoTrump(domino, trump: trump)
    }
}

#if os(iOS)
fileprivate enum PlayTableHaptics {
    static func humanTileCommitted() {
        let g = UIImpactFeedbackGenerator(style: .rigid)
        g.prepare()
        g.impactOccurred(intensity: 0.95)
    }

    /// Full trick just landed on the table (linger begins).
    static func trickSettled() {
        let notify = UINotificationFeedbackGenerator()
        notify.prepare()
        notify.notificationOccurred(.success)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            let tail = UIImpactFeedbackGenerator(style: .light)
            tail.prepare()
            tail.impactOccurred(intensity: 0.55)
        }
    }
}
#else
fileprivate enum PlayTableHaptics {
    static func humanTileCommitted() {}
    static func trickSettled() {}
}
#endif

private struct HudDetailsSheet: View {
    @ObservedObject var store: GameStore
    let seatName: (Seat) -> String
    let seatAbbrev: (Seat) -> String

    var body: some View {
        ZStack {
            DesignTheme.background(highContrast: store.settings.highContrastEnabled).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Bidding log")
                                .font(.headline)
                            let log = store.state.biddingLog
                            if log.isEmpty {
                                Text("—").foregroundStyle(.secondary)
                            } else {
                                Text(log.suffix(30).map { "\(seatAbbrev($0.seat)):\($0.contract.displayName)" }.joined(separator: " · "))
                                    .font(.footnote.monospaced())
                                    .foregroundStyle(.primary.opacity(0.92))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    if case .playing(_, _, _, let trump, let trick) = store.state.phase,
                       let led = store.engine.ledSuit(trick: trick, trump: trump),
                       let ledDomino = trick.plays.first?.domino {
                        DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Trick")
                                    .font(.headline)
                                Text("Led suit: \(led.trumpLabel)")
                                Text("Led tile: \(ledDomino.a)-\(ledDomino.b)")
                            }
                            .font(.body)
                        }
                    }
                }
                .padding(12)
            }
        }
        .presentationDragIndicator(.visible)
    }
}

/// Shown only for legacy snapshots stuck in `selectingMarkBidType` (new games encode mark type on the bid).
private struct ApkMarkBidTypeDialog: View {
    @ObservedObject var store: GameStore
    let seat: Seat
    let onDismiss: () -> Void

    var body: some View {
        let marks: Int = {
            guard case .selectingMarkBidType(_, let m) = store.state.phase else { return 1 }
            return m
        }()
        let types = store.engine.legalMarkBidTypes(state: store.state, seat: seat, marks: marks)
        ChoiceDialog(
            title: "Select Bid Type",
            rows: types.map { .init(label: $0.displayName, value: $0) },
            onSelect: { t in
                store.send(.selectMarkBidType(seat: seat, type: t))
                onDismiss()
            },
            undimmedBottomHeight: 170
        )
    }
}

private struct ApkBidDialog: View {
    @ObservedObject var store: GameStore
    let seat: Seat
    let onDismiss: () -> Void
    @State private var pendingMarks: Int?

    var body: some View {
        ZStack {
            ChoiceDialog(
                title: "Select Bid",
                rows: bidRows(),
                onSelect: { c in
                    switch c {
                    case .marks(let m, _):
                        pendingMarks = m
                    default:
                        store.send(.bid(seat: seat, contract: c))
                        onDismiss()
                    }
                },
                undimmedBottomHeight: 170
            )

            if let m = pendingMarks {
                let types = store.engine.legalMarkBidTypes(state: store.state, seat: seat, marks: m)
                ChoiceDialog(
                    title: "Select Bid Type",
                    rows: types.map { .init(label: $0.displayName, value: $0) },
                    onSelect: { t in
                        store.send(.bid(seat: seat, contract: .marks(m, t)))
                        pendingMarks = nil
                        onDismiss()
                    },
                    undimmedBottomHeight: 170
                )
            }
        }
    }

    private func bidRows() -> [ChoiceDialog<Contract>.Row] {
        let legal = store.engine.legalBids(state: store.state, seat: seat, hideRareBids: store.settings.hideRareBids)
        return legal.map { c in
            switch c {
            case .marks(let m, _):
                return .init(label: "\(m) Mark" + (m == 1 ? "" : "s") + " (H, L, 7s)", value: c)
            default:
                return .init(label: c.displayName, value: c)
            }
        }
    }
}

private struct ApkTrumpDialog: View {
    @ObservedObject var store: GameStore
    let seat: Seat
    let onDismiss: () -> Void

    var body: some View {
        let legal = store.engine.legalTrumpChoices(state: store.state, seat: seat)
        let hasExplicitDoublesTrump = legal.contains(where: { if case .doubles = $0 { return true }; return false })
        var rows: [ChoiceDialog<Trump>.Row] = []
        for t in legal {
            switch t {
            case .suit(let s):
                // `Trump.suit(.double)` and `Trump.doubles(.ownSuit)` are both "doubles trump"; list once.
                if s == .double, hasExplicitDoublesTrump { continue }
                rows.append(.init(label: s.trumpLabel, value: t))
            case .doubles:
                rows.append(.init(label: "Doubles", value: t))
            case .nello:
                // Not offered here; Nel-O doubles mode is chosen in its own dialog.
                rows.append(.init(label: t.displayName, value: t))
            case .none:
                rows.append(.init(label: "No Trump (Follow me)", value: t))
            }
        }

        return ChoiceDialog(
            title: "Select Trump",
            rows: rows,
            onSelect: { t in
                store.send(.selectTrump(seat: seat, trump: t))
                onDismiss()
            },
            undimmedBottomHeight: 170
        )
    }
}

private struct ApkDoublesDialog: View {
    @ObservedObject var store: GameStore
    let seat: Seat
    let onDismiss: () -> Void

    var body: some View {
        let legal = store.engine.legalDoublesHandles(state: store.state, seat: seat)
        let rows: [ChoiceDialog<DoublesHandle>.Row] = legal.map { h in
            .init(label: h.displayName, value: h)
        }
        return ChoiceDialog(
            title: "Select Doubles",
            rows: rows,
            onSelect: { h in
                store.send(.selectDoubles(seat: seat, handle: h))
                onDismiss()
            },
            undimmedBottomHeight: 170
        )
    }
}

private struct ApkNelloDoublesDialog: View {
    @ObservedObject var store: GameStore
    let seat: Seat
    let onDismiss: () -> Void

    var body: some View {
        let rows: [ChoiceDialog<NelloDoublesMode>.Row] = NelloDoublesMode.allCases.map { m in
            .init(label: m.displayName, value: m)
        }
        return ChoiceDialog(
            title: "Nel-O Doubles",
            rows: rows,
            onSelect: { m in
                store.send(.selectNelloDoubles(seat: seat, mode: m))
                onDismiss()
            },
            undimmedBottomHeight: 170
        )
    }
}

private struct HandSummaryDialog: View {
    @ObservedObject var store: GameStore
    let onDismiss: () -> Void

    var body: some View {
        let last = store.state.lastHand
        let title: String = {
            guard let last, !last.made else { return "Hand Over" }
            return "Hand Over — Set"
        }()
        let hc = store.settings.highContrastEnabled

        return ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()

            DesignTheme.card(highContrast: hc) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Text(title)
                            .font(.title3.weight(.semibold))
                        Spacer()
                        Button {
                            store.send(.acknowledgeHandSummary)
                            onDismiss()
                        } label: {
                            Text("Next hand")
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(DesignTheme.accent(highContrast: hc)))
                        }
                        .buttonStyle(.plain)
                    }

                    if let last {
                        let result = last.made ? "Bid made" : "Set"
                        Text(result)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(last.made ? DesignTheme.accent(highContrast: hc) : DesignTheme.warning(highContrast: hc))

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Contract: \(last.contract.displayName)")
                            Text("Bidder: \(seatLabel(last.bidder))")
                            Text("Bidder team: \(last.bidderTeam == .us ? "Us" : "Them")")
                        }
                        .font(.subheadline)
                        .foregroundStyle(.primary.opacity(0.92))

                        if store.settings.coachingTipsEnabled {
                            let messages = CoachTips.handSummaryMessages(last: last)
                            if !messages.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Coaching")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    ForEach(Array(messages.enumerated()), id: \.offset) { _, m in
                                        Text(m.text)
                                            .font(.footnote)
                                            .foregroundStyle(.primary.opacity(m.spoilerTier == .none ? 0.55 : 0.9))
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                        }

                        if store.settings.practiceGoalsEnabled {
                            let rows = PracticeGoals.rows(stats: store.stats).prefix(4)
                            if !rows.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Practice goals")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    ForEach(Array(rows)) { row in
                                        HStack {
                                            Text(row.definition.title)
                                                .font(.footnote)
                                                .foregroundStyle(.primary.opacity(0.9))
                                            Spacer()
                                            Text("\(row.current)/\(row.target)")
                                                .font(.footnote.monospacedDigit())
                                                .foregroundStyle(row.isComplete ? DesignTheme.accent(highContrast: hc) : .secondary)
                                        }
                                    }
                                }
                            }
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 6) {
                            Text("This hand")
                                .font(.headline)
                            HStack {
                                Text("Us")
                                Spacer()
                                Text("\(last.pointsUs) pts")
                                    .monospacedDigit()
                            }
                            HStack {
                                Text("Them")
                                Spacer()
                                Text("\(last.pointsThem) pts")
                                    .monospacedDigit()
                            }
                        }
                        .font(.subheadline)

                        if last.marksDeltaUs != 0 || last.marksDeltaThem != 0 {
                            Text("Marks change: Us \(last.marksDeltaUs) · Them \(last.marksDeltaThem)")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("—")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 14)
        }
    }

    private func seatLabel(_ seat: Seat) -> String {
        let human = store.humanSeat
        if seat == human { return "You" }
        if seat == human.partner { return "Partner" }
        if seat == .west { return "Opponent Left" }
        return "Opponent Right"
    }
}

private struct ChoiceDialog<T: Sendable & Hashable>: View {
    struct Row: Hashable {
        let label: String
        let value: T
    }

    let title: String
    let rows: [Row]
    let onSelect: (T) -> Void
    var undimmedBottomHeight: CGFloat = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                Color.black.opacity(0.35)
                if undimmedBottomHeight > 0 {
                    Color.clear
                        .frame(height: undimmedBottomHeight)
                }
            }
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Text(title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(DesignTheme.surfaceFill(highContrast: false).opacity(0.92))
                    .foregroundStyle(.primary)
                    .font(.title3.weight(.semibold))

                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(rows, id: \.self) { row in
                            Button {
                                onSelect(row.value)
                            } label: {
                                HStack {
                                    Text(row.label)
                                        .multilineTextAlignment(.leading)
                                        .font(.title3.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Spacer(minLength: 10)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(DesignTheme.surfaceFill(highContrast: false))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(DesignTheme.surfaceStroke(highContrast: false), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(12)
                }
                .frame(maxHeight: 460)
                .background(DesignTheme.surfaceFill(highContrast: false).opacity(0.18))

                Button {
                    dismiss()
                } label: {
                    Text("Cancel")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .background(DesignTheme.surfaceFill(highContrast: false).opacity(0.85))
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: 420)
            .background(DesignTheme.background(highContrast: false))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
            .padding(.horizontal, 16)
            .transaction { t in
                if reduceMotion { t.animation = nil }
            }
        }
    }
}

