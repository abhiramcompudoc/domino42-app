import Foundation
import GameCore

/// Bounded, public-information inference from completed tricks (no hidden-card search).
public enum TableInference {
    public static func playsPerTrick(state: GameState) -> Int {
        state.satOutSeat == nil ? 4 : 3
    }

    /// For each seat, led suits where they **played off-suit** (non-trump) on another seat’s lead.
    public static func voidMarksFromPriorTricks(state: GameState, trump: Trump, engine: GameEngine) -> [Seat: Set<Suit>] {
        if trump == .none { return [:] }
        if case .nello = trump { return [:] }
        let ppt = playsPerTrick(state: state)
        let full = state.playHistory.count / ppt
        guard full > 0 else { return [:] }
        var marks: [Seat: Set<Suit>] = [:]
        for t in 0..<full {
            let start = t * ppt
            let chunk = Array(state.playHistory[start..<start + ppt])
            let leader = t == 0 ? chunk[0].seat : state.trickWinners[t - 1]
            guard let first = chunk.first else { continue }
            let leadTrick = Trick(leader: leader, plays: [.init(seat: first.seat, domino: first.domino)])
            guard let led = engine.ledSuit(trick: leadTrick, trump: trump), led != .double else { continue }
            for play in chunk.dropFirst() {
                if engine.isDominoTrump(play.domino, trump: trump) { continue }
                let ps = engine.dominoPlaySuit(domino: play.domino, trump: trump)
                if ps != led {
                    marks[play.seat, default: []].insert(led)
                }
            }
        }
        return marks
    }

    /// Small nudge when defending: trump in after an opponent showed a likely void in the led suit.
    public static func trumpInVoidProbeBonus(
        seat: Seat,
        domino: Domino,
        state: GameState,
        trick: Trick,
        trump: Trump,
        engine: GameEngine,
        ledSuit: Suit?,
        dSuit: Suit,
        isTrumpTile: (Domino) -> Bool,
        couldBeat: Bool
    ) -> Int {
        guard couldBeat, let ledSuit, ledSuit != .double, ledSuit != .blank else { return 0 }
        guard isTrumpTile(domino), dSuit != ledSuit else { return 0 }
        let marks = voidMarksFromPriorTricks(state: state, trump: trump, engine: engine)
        for play in trick.plays {
            if play.seat == seat { continue }
            if play.seat.rulesetTeam == seat.rulesetTeam { continue }
            if marks[play.seat]?.contains(ledSuit) == true { return 4 }
        }
        return 0
    }
}
