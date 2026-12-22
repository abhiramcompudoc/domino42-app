# Rules engine

`GameEngine` is the authority for legal actions and state transitions. UI and AI must use its menus. This page describes the implemented rules, including places the parity audit still marks partial.

![Hand phase machine](images/hand-phase-machine.png)

## Deal

`newHand`:

1. Shuffle the double-six deck with `SplitMix64(seed)` and store the advanced RNG state back into `seed`.
2. Clear hands results, logs, Nel-O flags, `leadSplash`, and quit-early suggestion.
3. Deal `handSize` tiles (7) in order: dealer’s next opponent, dealer’s previous opponent, dealer’s partner, dealer.
4. Shuffle each hand with the same RNG.
5. Enter bidding with current seat `dealer.next`.

`GameStore.startNewGame` chooses the dealer by draw-for-shake: seats draw tiles, highest pip total wins, ties redraw. The shake uses the game seed.

If every seat passes with no contract, the engine rotates the dealer and deals again.

## Auction

One round: each seat acts once (bid or pass). A pass marks the seat `passedOut` and `acted`.

`legalBids`:

- Empty if it is not that seat’s turn, the seat already passed out, or the seat already acted.
- Pass is included unless this is a forced last-bidder turn.
- Forced last bidder: `forceLastBidder`, no opening bid yet, three seats already passed out, current seat is the dealer. Pass is then illegal.
- Numeric bids in `numericBidRange` that beat the current high bid. With `hideRareBids`, 37...41 are omitted when the normalized high bid is ≤ 35 or ≥ 42.
- Marks: 1 mark if high < 42; 2 marks if high < 84. Marks 3...7 appear only as the next rung when the normalized high bid sits exactly on 84, 126, 168, 210, or 252.
- Splash appears on those rungs if `allowSplash` and the seat holds more than 2 doubles. Plunge appears if `allowSplash` and the seat holds more than 3 doubles.
- No-trump is offered when normalized high bid ≥ 168.
- Opening marks above 2 are rejected.
- From 2 marks upward, a marks raise must be exactly the next mark count.
- Standalone `.low` and `.sevens` are not added by `legalBids`; the human UI picks a mark count, then a `MarkBidType`, and sends `.marks(m, type)`.

High-bid normalization subtracts a remainder of 1...4 from the stored APK-style bid integer so Low/Sevens offsets do not skip the ladder.

### Closing the auction

When all four seats have acted:

- High marks + high → trump selection by the bidder.
- High marks + low or sevens → play immediately, trump `.none`, bidder leads.
- High marks + nello → partner sits out; bidder chooses Nel-O doubles mode.
- Splash or plunge → `leadSplash = true`; the bidder’s partner chooses trump and leads.
- Other contracts that require trump (`requiresTrumpSelection`) → bidder chooses trump.
- `noTrump` skips trump selection.

`selectingMarkBidType` remains for legacy snapshots. Current bid UI sends the mark type on the bid itself.

## Trump, doubles, Nel-O

`legalTrumpChoices`: all suits, `.none` (follow-me), and doubles-own-suit if `allowDoubleTrump`. The trump dialog labels `.none` as “No Trump (Follow me)”. If both `Suit.double` and explicit doubles trump are present, the dialog lists Doubles once.

Choosing doubles trump:

- If the contract is marks-low, phase becomes `selectingDoubles`.
- Otherwise play starts with doubles trump and handle `ownSuit`.

`legalDoublesHandles`: own suit always; high if `allowLowDoublesHigh`; low if `allowLowDoublesLow`.

Nel-O doubles modes are all three `NelloDoublesMode` values. After the choice, play starts with trump `.nello(mode)` and the bidder leads.

## Play legality

A play is illegal if the phase is wrong, it is not that seat’s turn, the seat is sitting out, the tile is not in hand, or the tile is not in `legalPlays`.

Lead: any tile in hand is legal, except Sevens (see below).

Follow:

- Ordinary and no-trump hands: if the seat holds the led suit under APK suit rules, it must play that suit. Otherwise any tile is legal.
- Under suit trump, a tile containing the trump pip is trump and follows trump, not its other end.
- Doubles follow their pip suit in ordinary trump. They are a separate doubles suit only in doubles-trump own-suit mode.
- Nel-O: follow the higher number of the led tile. Doubles belong to that suit unless the mode is `doublesSuit`.
- Sevens / marks-sevens: no suit. The seat may play only tiles whose pip total is closest to 7 among tiles still in hand.

The table does not highlight legal tiles. An illegal tap shows “You can’t play that tile. You must follow suit if you can.”

## Trick winner

`trickWinner` / `winningSeat`:

- Sevens: tile closest to 7; ties keep the earlier play.
- Nel-O: only tiles in the led suit can win; ranking depends on the doubles mode (double high, double low, or doubles not in the numeric suit). Off-suit tiles cannot win. Ties keep the earlier play.
- Otherwise: APK `Domino.getValue(trump, leadSuit)` via `apkDominoValue`. Higher value wins. Trump beats non-trump. In a suit, the double is highest except doubles-trump high/low handles, where doubles are equal-strength trump and the earlier play wins ties.

After the trick, the winner’s team stores the tiles, `trickWinners` appends the seat, and a quit-early suggestion may be computed. After 7 tricks the hand is scored and phase becomes `handSummary`.

Turn order skips `satOutSeat`.

## Scoring

![Scoring paths](images/scoring-paths.png)

Hand points for a team = number of tricks won + count points of tiles in those tricks.

### Marks goal with a numeric points contract

The engine awards exactly one mark: bidder team if bidder-team points ≥ bid, otherwise the defenders. Reaching the marks target adds a game and zeros both mark totals. This path does not use the APK marks port.

### Nel-O (`marks(1, .nello)`)

Made if the bidder is not in `trickWinners`. Under a marks goal, success gives the bidder team one mark and failure gives the defenders one mark, then the same game check. Under a points goal the scoreboard is left unchanged; Nel-O is only offered when `allowNello`, the bid is 1 mark, and the goal is marks.

### All other contracts

Stored bid integer comes from `apkStoredBidValue` (Low 43, Sevens 88, marks with low +1 and sevens +4, and so on). Then:

- Points goal → `apkUpdateScorePoints`
- Marks goal → `apkUpdateScoreMarks`

Points games award a game only when a side reaches `gameSize` **and** is strictly ahead. Marks games award a game when a side reaches `gameSize`, then reset marks.

`didBidderMakeContract`: numeric points bids are made when bidder-team points ≥ bid. Other contracts use the APK win flag from the scoring port.

`specialMarksValue` still exists (low 1, sevens 2, splash 3, plunge 4) but end-of-hand scoring uses the APK ports and the dedicated marks/Nel-O paths above.

## Quit-early suggestion

After each completed trick, `apkQuitEarlySuggestion` may set `quitEarlySuggestion.winnerFlag`. The table shows “Quit early: likely make” or “likely set”. The hand continues. Some APK gates are approximated using remaining trump and high-equivalent tiles; `APK_PARITY_AUDIT.md` tracks remaining gaps, including downstream `leadSplash` effects.

## HUD “set” hint during play

`GameTableView.bidderContractIsDead` shows “Set: bid cannot be made.” using remaining maximum points. For Low it treats bidder points ≥ 21 as dead. This is a UI estimate, not an engine transition.

## Acknowledge summary

`acknowledgeHandSummary` clears `lastHand`, rotates the dealer, and deals the next hand. The match does not enter `gameOver`.
