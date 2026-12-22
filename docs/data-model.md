# Data model

All gameplay types below are in `GameCore` unless noted. They are `Codable` where persistence or traces need them.

## Domino and suit

`Domino` stores ends `a` and `b`. Equality for play uses the value in hand; `normalized` orders ends so `a <= b`.

| Property | Meaning |
|---|---|
| `isDouble` | both ends equal |
| `pipsTotal` | `a + b` |
| `countPoints` | 10 for 6-4 and 5-5; 5 for 5-0, 4-1, and 3-2; otherwise 0 |

`DominoFactory.doubleSix()` returns the 28 unique tiles from 0-0 through 6-6.

`Suit` cases: `blank`, `one`, `two`, `three`, `four`, `five`, `six`, `double`. Pip values are 0...7. `trumpLabel` is the HUD name (`Blanks` … `Sixes`, `Doubles`).

Count points in a full set total 35. Each of the seven tricks is worth 1, so a hand totals 42. `GameEngine.handTrickPoints` implements tricks + count.

## Seats and teams

`Seat`: north 0, east 1, south 2, west 3.

- `next` rotates clockwise in that numbering.
- `partner` is the opposite seat.
- `rulesetTeam`: north and south are `us`; east and west are `them`.

`PlayerID` is a small integer wrapper and is not the adaptive profile id. Adaptive profiles use `UUID`.

## Ruleset and scoreboard

`Ruleset.DominoSet` currently has only `doubleSix`.

`Ruleset.GameGoal`:

- `points(target:)`
- `marks(target:)`

`Ruleset.Scoreboard` fields: `pointsUs`, `pointsThem`, `marksUs`, `marksThem`, `gamesUs`, `gamesThem`.

During play the HUD may add the current hand’s trick points on top of stored match points. Marks and games post at hand end. See [Screens](screens.md).

## Contracts

`Contract`:

| Case | Display | Notes |
|---|---|---|
| `pass` | Pass | Auction action |
| `points(Int)` | the number | Numeric bid |
| `marks(Int, MarkBidType)` | “N Mark(s)” | Type is high, low, sevens, or nello |
| `low` | Low | Standalone case; menu construction treats Low as a mark type, not a standalone menu bid |
| `sevens` | Sevens | Same: standalone case exists; marks-sevens is `marks(_, .sevens)` |
| `splash(Int)` | Splash | Tier clamped to 1...5 in ranking |
| `plunge` | Plunge | |
| `noTrump` | No Trump | Follow-me |

`bidStatsKey` collapses mark type so statistics group by mark count.

`bidRank` and `beats` use APK-style stored integers: points 30–41, marks `42 * m`, splash from 128 stepping by 42, plunge 171, no-trump 297. Secondary order inside a marks band is low, sevens, high, nello.

`MarkBidType`: `high`, `low`, `sevens`, `nello` (display “Nel-O”).

## Trump

`Trump`:

- `suit(Suit)`
- `doubles(DoublesHandle)` — handle `ownSuit`, `high`, or `low`
- `nello(NelloDoublesMode)` — `ownSuitHigh`, `ownSuitLow`, `doublesSuit`
- `none`

`hudDisplayName` includes doubles handle and Nel-O mode.

## Actions and errors

`GameAction`:

- `newHand`
- `bid(seat, contract)`
- `selectMarkBidType(seat, type)`
- `selectTrump(seat, trump)`
- `selectDoubles(seat, handle)`
- `selectNelloDoubles(seat, mode)`
- `play(seat, domino)`
- `acknowledgeHandSummary`

`GameError`: `invalidPhase`, `notYourTurn`, `invalidBid`, `invalidTrumpSelection`, `dominoNotInHand`, `illegalPlay`.

## Bid state and phases

`BidState`: current `bidder`, `contract`, `passedOut` seats, `acted` seats. Once a seat passes, it is out for the rest of that auction. One-round bidding: each seat acts at most once.

`Phase` carries the seat whose turn it is and the contract/trump/trick when those exist.

`Trick` is a leader plus plays. `isComplete` is true at 4 plays. Nel-O tricks complete at 3 plays because the partner sits out; completeness for ending a trick is decided in `applyPlay` using `satOutSeat`, not only `Trick.isComplete`.

## GameState

| Field | Role |
|---|---|
| `rules` | Ruleset for this game |
| `seed` | SplitMix64 state; advanced by each deal |
| `scoreboard` | Match score |
| `hands` | Remaining tiles per seat |
| `tricksWon` | Won tricks per team, each trick a list of dominoes |
| `satOutSeat` | Nel-O partner who does not play |
| `nelloDoublesMode` | Chosen Nel-O doubles behavior |
| `leadSplash` | Set when Splash or Plunge wins the auction |
| `quitEarlySuggestion` | Optional check/X hint; play is not auto-stopped |
| `dealer` | Current dealer / shaker |
| `phase` | Current phase |
| `lastHand` | `HandResult` while summary is showing |
| `biddingLog` | Auction history for the hand |
| `playHistory` | Every play this hand |
| `trickWinners` | Winner seat of each completed trick |
| `playedDominos` | Set of tiles already played |

`HandResult`: bidder, contract, bidder team, `made`, hand points for us and them, marks deltas.

Initial phase is bidding by `dealer.next` with an empty `BidState`. A freshly constructed `GameState` does not deal until `newHand`.

## Snapshots and traces

`GameSnapshot`: `state`, `savedAt`, `version` (default 2).

`GameTrace`: `initial` snapshot, `actions`, `createdAt`, `version` (default 1). `replay(using:)` applies actions in order.

`GameplayTraceEnvelope`:

- `schemaVersion` (1)
- `exportedAt`
- `appVersion` optional
- `rulesFingerprint` — hex SHA-256 of sorted-key JSON of the ruleset
- `humanSeatRaw` optional
- `trace`

Dates in the envelope use ISO-8601. Raw `GameTrace` decode in the debug UI uses the default date strategy.

## Statistics

`GameStats`:

- `handsPlayed`, `usHandsWon`, `themHandsWon`
- `numeric` map  and `marks` map of `ContractStats` (`wins`, `losses`, derived `games` and `winRate`)
- `low`, `sevens`, `splash`, `plunge`, `noTrump`
- `myBidHandHistory` of `{key, won}`, capped at 200 entries by `GameStore`
- `wonAsBidderPoints33Plus`, `setAsBidderPoints33Plus`

“My bids” records only hands where the human was the bidder. A win for that record means the human’s side succeeded: if the human’s team was the bidder team, `made`; otherwise the contract was set.

## Adaptive learning model

`PlayerProfile`: `id`, `name`, `createdAt`, `lastPlayedAt`.

`AdaptiveAIStats` stores exponential moving averages with short and long alphas:

- open rate, average open bid, jump-bid rate
- illegal attempt rate
- contracts-made rate, defender-stop rate
- abandon-mid-hand rate, average session seconds
- `handsPlayed`

`AdaptiveAIStoreSnapshot`: `version`, `activeProfileID`, `profiles`, `statsByProfileID`.

`AdaptiveAIEvent` cases applied by `AdaptiveAIStatsMutator`: human bid, aggressive auction signal, mild points auction, illegal attempt, human bidder hand resolved, human defender hand resolved, session ended.

## UI-only published state

`GameStore` also publishes:

- `settings`
- `stats`
- `adaptiveAIStore`
- `completedTrickLinger` — finished trick held briefly
- `lastAIRationale` — public-facts explanation string

Undo history and the in-memory trace (`traceInitialSnapshot`, `traceActions`) are not written as separate files. The snapshot file stores `GameState` only. After load, undo history is cleared and the trace restarts from the loaded snapshot.

## BidState Codable compatibility

Older snapshots may have `passed` or `passesSinceLastBid` instead of `passedOut`. Decode maps those into `passedOut` so old files still load. New encodes write `passedOut` and `acted`.

Marks contracts without a type decode as high. Splash without a tier decodes as tier 1.
