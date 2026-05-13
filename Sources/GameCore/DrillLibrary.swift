import Foundation

/// Scripted practice scenarios built on `GameTrace` replay.
public enum DrillLibrary {
    /// Dealer seat so that `dealer.next` is `.south` (default human seat) — first to speak in the auction.
    public static let openingBidDrillDealerSeat: Seat = .east

    /// Fresh deal; human (south) is first to bid. Replay applies `.newHand` only.
    public static func openingBidFirstSpeakerTrace(
        rules: Ruleset = .texas42IntersectionDefault,
        seed: UInt64 = 0xD11D_D111
    ) -> GameTrace {
        let state = GameState(rules: rules, seed: seed, dealer: openingBidDrillDealerSeat)
        let initial = GameSnapshot(state: state)
        return GameTrace(initial: initial, actions: [.newHand])
    }
}
