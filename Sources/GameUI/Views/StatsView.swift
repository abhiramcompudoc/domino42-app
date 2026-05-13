import SwiftUI
import GameCore

public struct StatsView: View {
    @ObservedObject private var store: GameStore
    @State private var filter: HandFilter = .all

    private enum HandFilter: String, CaseIterable {
        case all = "All Hands"
        case last5 = "Last 5 Hands"
        case last10 = "Last 10 Hands"
        case last25 = "Last 25 Hands"
    }

    public init(store: GameStore) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            DesignTheme.background(highContrast: store.settings.highContrastEnabled)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                header

                HStack {
                    Menu {
                        ForEach(HandFilter.allCases, id: \.self) { f in
                            Button(f.rawValue) { filter = f }
                        }
                    } label: {
                        HStack {
                            Text(filter.rawValue)
                            Spacer()
                            Image(systemName: "chevron.down")
                        }
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(width: 220)
                        .background(DesignTheme.surfaceFill(highContrast: store.settings.highContrastEnabled))
                    }
                    Spacer()
                }
                .padding(.horizontal, 12)

                let myBid = myBidsSummary()
                HStack(spacing: 14) {
                    statCard(
                        title: "Games",
                        value: "\(store.state.scoreboard.gamesUs + store.state.scoreboard.gamesThem)",
                        sub: "\(store.state.scoreboard.gamesUs) - \(store.state.scoreboard.gamesThem)"
                    )
                    statCard(
                        title: "Hands",
                        value: "\(store.stats.handsPlayed)",
                        sub: "\(store.stats.usHandsWon) - \(store.stats.themHandsWon)"
                    )
                    statCard(
                        title: "My Bids",
                        value: "\(myBid.total)",
                        sub: "\(myBid.wins) - \(myBid.total - myBid.wins)"
                    )
                }
                .padding(.horizontal, 12)

                Text("My Bids")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 12)

                VStack(spacing: 12) {
                    ForEach(myBidsRows(), id: \.bid) { row in
                        bidBar(bid: row.bid, percent: row.percent, record: row.record)
                    }
                }
                .padding(.horizontal, 12)

                Spacer()
            }
        }
        .navigationTitle("")
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("42 Dominoes")
                .foregroundStyle(.primary)
                .font(.title3.weight(.semibold))
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    private func statCard(title: String, value: String, sub: String) -> some View {
        DesignTheme.card(highContrast: store.settings.highContrastEnabled) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(value)
                    .font(.system(.largeTitle, design: .rounded).weight(.semibold))
                    .foregroundStyle(DesignTheme.accent(highContrast: store.settings.highContrastEnabled))
                Text(sub)
                    .font(.body)
                    .foregroundStyle(.primary.opacity(0.82))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func bidBar(bid: String, percent: CGFloat, record: String) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text(bid)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary.opacity(0.85))
                .frame(width: 30, alignment: .leading)

            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Color.black.opacity(0.25)
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    DesignTheme.accent(highContrast: store.settings.highContrastEnabled).opacity(0.55),
                                    DesignTheme.accent(highContrast: store.settings.highContrastEnabled),
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(6, w * percent))
                    Text("\(Int(percent * 100))% \(record)")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(.leading, 10)
                }
            }
            .frame(height: 26)
        }
    }

    private struct Row {
        let bid: String
        let percent: CGFloat
        let record: String
    }

    private func filteredHistorySlice() -> [MyBidHandRecord] {
        let h = store.stats.myBidHandHistory
        switch filter {
        case .all: return h
        case .last5: return Array(h.suffix(5))
        case .last10: return Array(h.suffix(10))
        case .last25: return Array(h.suffix(25))
        }
    }

    private func myBidsSummary() -> (total: Int, wins: Int) {
        if filter == .all {
            let total = store.stats.numeric.values.map(\.games).reduce(0, +)
                + store.stats.marks.values.map(\.games).reduce(0, +)
                + store.stats.low.games + store.stats.sevens.games + store.stats.splash.games + store.stats.plunge.games + store.stats.noTrump.games
            let wins = store.stats.numeric.values.map(\.wins).reduce(0, +)
                + store.stats.marks.values.map(\.wins).reduce(0, +)
                + store.stats.low.wins + store.stats.sevens.wins + store.stats.splash.wins + store.stats.plunge.wins + store.stats.noTrump.wins
            return (total, wins)
        }
        let slice = filteredHistorySlice()
        let wins = slice.filter(\.won).count
        return (slice.count, wins)
    }

    private func myBidsRows() -> [Row] {
        if filter == .all {
            return myBidsRowsAllTime()
        }
        let slice = filteredHistorySlice()
        guard !slice.isEmpty else {
            return [Row(bid: "—", percent: 0, record: "(0-0)")]
        }
        var tallies: [String: (w: Int, l: Int)] = [:]
        for r in slice {
            var t = tallies[r.key, default: (0, 0)]
            if r.won { t.w += 1 } else { t.l += 1 }
            tallies[r.key] = t
        }
        let keys = tallies.keys.sorted(by: bidKeySort)
        return keys.map { k in
            let t = tallies[k]!
            let g = t.w + t.l
            let pct: CGFloat = g == 0 ? 0 : CGFloat(t.w) / CGFloat(g)
            return Row(bid: k, percent: pct, record: "(\(t.w)-\(t.l))")
        }
    }

    private func myBidsRowsAllTime() -> [Row] {
        var rows: [Row] = []
        for k in store.stats.numeric.keys.sorted() {
            guard let s = store.stats.numeric[k], s.games > 0 else { continue }
            rows.append(Row(bid: "\(k)", percent: CGFloat(s.winRate), record: "(\(s.wins)-\(s.losses))"))
        }
        for m in store.stats.marks.keys.sorted() {
            guard let s = store.stats.marks[m], s.games > 0 else { continue }
            let label = "\(m) Mark" + (m == 1 ? "" : "s")
            rows.append(Row(bid: label, percent: CGFloat(s.winRate), record: "(\(s.wins)-\(s.losses))"))
        }
        func appendSpecial(_ title: String, _ s: ContractStats) {
            guard s.games > 0 else { return }
            rows.append(Row(bid: title, percent: CGFloat(s.winRate), record: "(\(s.wins)-\(s.losses))"))
        }
        appendSpecial("Low", store.stats.low)
        appendSpecial("Sevens", store.stats.sevens)
        appendSpecial("Splash", store.stats.splash)
        appendSpecial("Plunge", store.stats.plunge)
        appendSpecial("No Trump", store.stats.noTrump)
        rows.sort { bidKeySort($0.bid, $1.bid) }
        return rows.isEmpty ? [Row(bid: "—", percent: 0, record: "(0-0)")] : Array(rows.prefix(24))
    }

    private func bidKeySort(_ a: String, _ b: String) -> Bool {
        func weight(_ s: String) -> (Int, Int, String) {
            if let v = Int(s) { return (0, v, s) }
            if let idx = s.firstIndex(of: " ") {
                let prefix = String(s[..<idx])
                if let m = Int(prefix) { return (1, m, s) }
            }
            return (2, 0, s)
        }
        let wa = weight(a)
        let wb = weight(b)
        if wa.0 != wb.0 { return wa.0 < wb.0 }
        if wa.1 != wb.1 { return wa.1 < wb.1 }
        return wa.2.localizedStandardCompare(wb.2) == .orderedAscending
    }
}
