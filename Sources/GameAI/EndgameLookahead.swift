import Foundation
import GameCore

/// Very small, bounded lookahead for the final 1–2 tricks.
/// Deterministic and safe: only evaluates legal plays and returns one of them.
public enum EndgameLookahead {
    /// Bounded tie-break for the last one or two tricks. Only runs on **fourth chair** (`trick` already
    /// has three plays) so `winningSeat` sees a complete trick — `choosePlay` handles earlier seats.
    public static func pickIfEndgame(
        state: GameState,
        seat: Seat,
        config: AIConfig,
        engine: GameEngine = .init()
    ) -> Domino? {
        _ = config // reserved for future aggression-aware endgame nudges
        guard case .playing(_, _, _, let trump, let trick) = state.phase else { return nil }
        let hand = state.hands[seat] ?? []
        guard !hand.isEmpty else { return nil }

        // Only consider very late game: <= 2 tiles left in hand.
        guard hand.count <= 2 else { return nil }

        let legal = engine.legalPlays(state: state, seat: seat)
        guard legal.count >= 2 else { return legal.first }

        guard trick.plays.count == 3 else { return nil }

        func winsIfPlayed(_ d: Domino) -> Bool {
            var t = trick
            t.plays.append(.init(seat: seat, domino: d))
            let contract = state.contractInPlay ?? .points(30)
            let winner = engine.winningSeat(for: t, trump: trump, contract: contract)
            return winner == seat
        }

        if let win = legal.first(where: winsIfPlayed) { return win }
        return legal.first
    }
}

private extension GameState {
    var contractInPlay: Contract? {
        if case .playing(_, _, let contract, _, _) = phase { return contract }
        return nil
    }
}

