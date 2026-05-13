import SwiftUI
import GameCore

public struct BidPickerSheet: View {
    @ObservedObject private var store: GameStore
    private let seat: Seat
    @State private var pendingMarks: Int?
    @State private var showAdvanced = false

    public init(store: GameStore, seat: Seat) {
        self.store = store
        self.seat = seat
    }

    private var legal: [Contract] {
        store.engine.legalBids(state: store.state, seat: seat, hideRareBids: store.settings.hideRareBids)
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                List {
                    Section {
                        Text(highBidSummary)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Section("Raise / Open") {
                        ForEach(primaryBids, id: \.self) { c in
                            Button(label(for: c)) { selectBid(c) }
                        }
                    }

                    Section {
                        if passBid != nil {
                            Button("Pass") { selectBid(.pass) }
                                .foregroundStyle(.red.opacity(0.9))
                        }
                    }

                    if !advancedBids.isEmpty {
                        Section {
                            Button {
                                withAnimation(.easeInOut(duration: 0.15)) { showAdvanced.toggle() }
                            } label: {
                                HStack {
                                    Text(showAdvanced ? "Hide advanced" : "Show advanced")
                                    Spacer()
                                    Image(systemName: showAdvanced ? "chevron.up" : "chevron.down")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        if showAdvanced {
                            Section("Advanced") {
                                ForEach(advancedBids, id: \.self) { c in
                                    Button(label(for: c)) { selectBid(c) }
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Select Bid")

                if let m = pendingMarks {
                    Color.black.opacity(0.45).ignoresSafeArea()
                    VStack(spacing: 12) {
                        Text("Select Bid Type")
                            .font(.headline)
                        ForEach(store.engine.legalMarkBidTypes(state: store.state, seat: seat, marks: m), id: \.self) { t in
                            Button(t.displayName) {
                                pick(.marks(m, t))
                                pendingMarks = nil
                            }
                        }
                        Button("Cancel", role: .cancel) { pendingMarks = nil }
                    }
                    .padding(20)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(white: 0.22)))
                    .padding(24)
                }
            }
        }
    }

    private var highBidSummary: String {
        guard case .bidding(_, let highest) = store.state.phase else { return "—" }
        if let c = highest.contract, let who = highest.bidder {
            return "High bid: \(c.displayName) by \(seatLabel(who))"
        }
        return "Nobody has a high bid yet."
    }

    private func seatLabel(_ seat: Seat) -> String {
        if seat == store.humanSeat { return "You" }
        if seat == store.humanSeat.partner { return "Partner" }
        if seat == .west { return "Opponent Left" }
        return "Opponent Right"
    }

    private var passBid: Contract? { legal.first(where: { $0 == .pass }) }

    private var primaryBids: [Contract] {
        // Numeric bids and the next marks rung are the main flow.
        legal.filter { c in
            switch c {
            case .pass: return false
            case .points: return true
            case .marks: return true
            default:
                return false
            }
        }
    }

    private var advancedBids: [Contract] {
        legal.filter { c in
            switch c {
            case .pass, .points, .marks:
                return false
            default:
                return true
            }
        }
    }

    private func selectBid(_ c: Contract) {
        switch c {
        case .marks(let m, _):
            pendingMarks = m
        default:
            pick(c)
        }
    }

    private func label(for c: Contract) -> String {
        switch c {
        case .marks(let m, _):
            return "\(m) Mark" + (m == 1 ? "" : "s") + " (H, L, 7s)"
        default:
            return c.displayName
        }
    }

    private func pick(_ c: Contract) {
        store.send(.bid(seat: seat, contract: c))
    }
}
