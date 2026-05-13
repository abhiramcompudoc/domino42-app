import SwiftUI
import GameCore

public struct TrumpPickerSheet: View {
    @ObservedObject private var store: GameStore
    private let seat: Seat

    public init(store: GameStore, seat: Seat) {
        self.store = store
        self.seat = seat
    }

    public var body: some View {
        let legal = store.engine.legalTrumpChoices(state: store.state, seat: seat)
        let hasExplicitDoublesTrump = legal.contains(where: { if case .doubles = $0 { return true }; return false })
        NavigationStack {
            List {
                Section {
                    ForEach(
                        legal.compactMap { t -> Trump? in
                            guard case .suit(let s) = t else { return nil }
                            if s == .double, hasExplicitDoublesTrump { return nil }
                            return t
                        },
                        id: \.self
                    ) { t in
                        if case .suit(let s) = t {
                            Button(s.trumpLabel) {
                                pick(t)
                            }
                        }
                    }
                }

                Section {
                    if let d = legal.first(where: { if case .doubles = $0 { return true }; return false }) {
                        Button("Doubles") { pick(d) }
                    }
                    if legal.contains(.none) {
                        Button("No Trump (Follow me)") { pick(.none) }
                    }
                }
            }
            .navigationTitle("Select Trump")
        }
    }

    private func pick(_ t: Trump) {
        store.send(.selectTrump(seat: seat, trump: t))
    }
}

