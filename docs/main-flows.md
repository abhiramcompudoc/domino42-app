# Main flows

![Player flow](images/user-play-flow.png)

## Launch and load

```mermaid
flowchart TD
  A[Domino42App shows RootView] --> B[Create GameStore with intersection rules]
  B --> C[onAppear loadIfPresent]
  C --> D{snapshot file exists?}
  D -->|yes| E[Decode GameSnapshot into state]
  D -->|no| F[Keep fresh undealt state]
  C --> G[Load stats, settings, adaptive store]
  G --> H[Show menu]
  E --> H
  F --> H
```

`loadIfPresent` ignores missing or corrupt files. If the adaptive store’s active profile is missing, it resets to `AdaptiveAIStoreSnapshot.freshDefault()`. Resume is shown only when the snapshot file exists (`hasSavedGame`).

Scene phase:

- `active` → `noteAppBecameActive` starts a session clock.
- `background` → `noteAppBackgrounded` records session length and whether the phase was bidding or playing, then `flushAutosaveNow`.

## New game

Play calls `store.startNewGame()` then navigates to `GameTableView`.

`startNewGame`:

1. Cancels AI, linger, and autosave tasks.
2. Clears undo history and AI rationale.
3. Draws a dealer from the new seed (default seed is the current Unix time).
4. Sets `rules.goal` from `settings.matchGoal`.
5. Replaces state with a new `GameState`.
6. Sends `newHand`, which deals and starts the auction. If the first bidder is AI, the AI loop starts.

On table appear, if the phase is bidding and the human hand is empty, the table also sends `newHand`. That covers entering the table with an undealt state.

## Resume

Resume navigates to `GameTableView` without calling `startNewGame`. The loaded snapshot is already in `store.state`. Undo history is empty after load. If it is an AI seat’s turn, `loadIfPresent` calls `runAIIfNeeded`.

## Auction flow

```mermaid
flowchart TD
  A[Bidding turn] --> B{Human seat?}
  B -->|no| C[AI chooseBid from legalBids]
  B -->|yes| D[Player taps Bid]
  D --> E[Select Bid dialog from legalBids]
  E --> F{Marks bid?}
  F -->|yes| G[Select Bid Type]
  F -->|no| H[send bid]
  G --> H
  C --> H
  H --> I{All seats acted?}
  I -->|no| A
  I -->|yes, no contract| J[Rotate dealer and redeal]
  I -->|yes, contract| K[Trump / doubles / Nel-O / play]
```

The bid dialog auto-opens only on a forced last-chance open: no high bid, `forceLastBidder`, three passes, current seat is dealer, and the human has not already opened. Otherwise the human taps Bid. After the human has opened with a real bid, the dialog does not auto-open again in that auction.

If a loaded snapshot ever gives the human the turn after they already passed out, `autoSkipIfHumanAlreadyPassedOut` applies pass when the legal menu is empty.

Undo, when `allowBidUndo` is on, restores the state before the last human bid or mark-type action. The undo button is shown only in bidding and selection phases. Play undo is not available (`canUndo` is false for `.play`).

## Trump and special setup

When the human must choose, `GameTableView` shows the matching dialog:

- Select Trump
- Select Doubles
- Nel-O Doubles
- Select Bid Type (legacy phase only)

AI seats choose automatically. Splash and plunge: the partner is the chooser and the opening leader.

Trump undo, when `allowTrumpUndo` is on, restores the state before the last human trump, doubles, or Nel-O doubles action.

## Trick play

```mermaid
sequenceDiagram
  participant Human
  participant Table as GameTableView
  participant Store as GameStore
  participant Engine as GameEngine
  participant AI as GameAI

  Human->>Table: tap tile
  Table->>Engine: legalPlays
  alt illegal
    Table->>Store: recordHumanIllegalAttempt
    Table-->>Human: alert
  else legal
    Table->>Store: send play
    Store->>Engine: reduce play
    Store->>Store: linger if trick just finished
    Store->>AI: delayed AI plays
  end
```

A finished trick stays visible for the linger duration (650 ms / 900 ms / 1400 ms for animation off / fast / normal). iOS plays haptics on a committed human tile and when the trick settles. Reduce Motion skips the table pulse.

After seven tricks the engine scores the hand. The summary dialog waits until linger clears, then waits the remaining `handSummaryPauseSeconds` (clamped 0...2.5).

## Hand summary and next hand

The summary shows made or set, contract, bidder, hand points, optional marks change, optional coaching, and the first four practice-goal rows. Next hand sends `acknowledgeHandSummary`, which deals again and rotates the dealer. Match games may already have incremented on the scoreboard.

## Statistics and preferences

Statistics reads `store.stats` and the current scoreboard game counts. Filters: all hands, last 5, last 10, last 25. Clearing statistics is confirmed in Preferences.

Preferences mutate `store.settings`. The `didSet` on settings writes `domino42_settings_v1.json` immediately, except while loading.

Reset current game starts a new game after confirmation. It does not delete the snapshot file by name; the new state is autosaved over the previous snapshot.

## Opening bid drill

Preferences → Opening bid drill navigates to the table and calls `startOpeningBidDrill()`, which loads `DrillLibrary.openingBidFirstSpeakerTrace()`. That trace is a fresh intersection-rules state with dealer east, so south (the human) speaks first, plus a single `newHand` action. Seed is `0xD11DD111`.

## Debug trace

DEBUG builds only, from Preferences:

- Copy debug trace writes pretty `GameTrace` JSON to the pasteboard.
- Replay debug trace opens `DebugTraceView`, which accepts a `GameplayTraceEnvelope` or raw `GameTrace`, then `loadFromDebugTrace`.

Release builds show that replay is disabled. Pasteboard copy is a no-op outside DEBUG.

## Save pipeline

![Data flow](images/data-flow.png)

Every successful reduce schedules snapshot autosave, debounced 450 ms, unless the caller asked for an immediate save (trace load). Stats save when a hand summary is recorded. Adaptive stats save when mutated.

The snapshot encodes the full `GameState`, including all four hands. It is local application data, not a network secret, but it is complete hidden information and stays in the app sandbox.
