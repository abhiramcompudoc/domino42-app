import Foundation

public enum GameAction: Sendable, Codable, Equatable {
    case newHand
    case bid(seat: Seat, contract: Contract)
    case selectMarkBidType(seat: Seat, type: MarkBidType)
    case selectTrump(seat: Seat, trump: Trump)
    case selectDoubles(seat: Seat, handle: DoublesHandle)
    case selectNelloDoubles(seat: Seat, mode: NelloDoublesMode)
    case play(seat: Seat, domino: Domino)
    case acknowledgeHandSummary
}

public enum GameError: Error, Sendable, Equatable {
    case invalidPhase
    case notYourTurn
    case invalidBid
    case invalidTrumpSelection
    case dominoNotInHand
    case illegalPlay
}

