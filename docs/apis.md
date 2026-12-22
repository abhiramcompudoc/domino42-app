# APIs

This project has no HTTP API. The “API” is the Swift surface used by the UI, tests, and the `TraceReplay` executable.

## GameEngine

`public struct GameEngine`

| Method | Role |
|---|---|
| `reduce(state:action:)` | Apply one `GameAction` or throw `GameError` |
| `legalBids(state:seat:hideRareBids:)` | Auction menu for that seat |
| `legalMarkBidTypes(state:seat:marks:)` | High / Low / Sevens / Nel-O as allowed |
| `legalTrumpChoices(state:seat:)` | Trump menu |
| `legalDoublesHandles(state:seat:)` | Doubles handle menu |
| `legalPlays(state:seat:)` | Legal tiles for the current seat |
| `winningSeat(for:trump:contract:)` | Trick winner |
| `ledSuit(trick:trump:)` | Led suit under current trump |
| `dominoPlaySuit(domino:trump:)` | Suit used for follow |
| `isDominoTrump(_:_:)` | Trump tile test |
| `didPlayerFollowSuit(trick:seat:trump:)` | Whether that seat’s played tile is in the led suit |
| `didPrevOpponentPlayTrump` / `didNextOpponentPlayTrump` | Public trick facts for AI |

Internal scoring and APK ranking helpers are used by tests in the same module. Callers outside tests should treat `reduce` and the legal-* methods as the contract.

### reduce contract

`reduce` is synchronous and mutates the passed `GameState`. It does not persist, animate, or run AI. Invalid actions throw and leave the caller responsible for not publishing a partial state. `GameStore` reduces a copy and publishes only on success.

## GameStore

`GameStore` is the app-facing session API (`@MainActor`, `ObservableObject`).

| Member | Role |
|---|---|
| `state`, `settings`, `stats`, `adaptiveAIStore` | Published session data |
| `humanSeat` | Default `.south` |
| `send(_:)` | Human action, undo record, stats, autosave, AI |
| `undoLast()` / `canUndo` | Restore previous human decision when settings allow |
| `startNewGame(seed:)` | New match and first deal |
| `loadIfPresent()` | Load the four Documents files |
| `hasSavedGame` | Snapshot file existence |
| `flushAutosaveNow()` | Cancel debounce and write snapshot |
| `clearStatistics()` | Reset `GameStats` and save |
| `startOpeningBidDrill()` | Load the drill trace |
| `makeDebugTrace()` | Current `GameTrace` |
| `makeGameplayTraceEnvelope(appVersion:)` | Envelope with rules fingerprint |
| `makeGameplayTraceExportData(appVersion:)` | Envelope JSON |
| `loadFromDebugTrace(_:)` | Replay a trace into the live store |
| `recordHumanIllegalAttempt()` | Adaptive illegal-attempt sample |
| `noteAppBecameActive()` / `noteAppBackgrounded()` | Session accounting |
| `setAdaptiveAIStore(_:)` | Replace profiles/stats and save |

Views should send actions rather than mutate `state` directly. `state` is `private(set)`.

## GameAI

| Method | Returns |
|---|---|
| `chooseBid(state:seat:config:)` | `Contract` |
| `chooseMarkBidType(state:seat:marks:config:)` | `MarkBidType` |
| `chooseTrump(state:seat:contract:config:)` | `Trump` |
| `chooseDoublesHandle(state:seat:config:)` | `DoublesHandle` |
| `chooseNelloDoublesMode(state:seat:config:)` | `NelloDoublesMode` |
| `choosePlay(state:seat:config:)` | `Domino?` |

`EndgameLookahead.pickIfEndgame` may override the play on fourth chair when two or fewer tiles remain and at least two plays are legal.

`GameStore` still checks the chosen action against the engine menu and falls back to a legal choice if the AI proposal is illegal.

## Trace format

A raw trace JSON contains `initial` (`GameSnapshot`) and `actions`.

An envelope additionally contains `schemaVersion`, `exportedAt`, `appVersion`, `rulesFingerprint`, `humanSeatRaw`, and `trace`. Envelope dates are ISO-8601.

Parity logs described in `APK_RUN_LOG_FORMAT.md` are a separate JSON shape (`version`, `game`, `steps` or `actions`). `ApkParityRunner` translates those logs for tests. They are not the live save format.

Minimal parity self-check fixture:

```json
{
  "version": 1,
  "game": { "seed": 1, "dealer": "north" },
  "actions": [ { "type": "newHand" } ]
}
```

## TraceReplay CLI

```text
TraceReplay <file.json> [--features] [--annotate-plays]
```

Behavior:

1. Read the file.
2. Decode as `GameplayTraceEnvelope` if possible; otherwise decode raw `GameTrace`.
3. Replay with `GameEngine`.
4. Print `replay_ok` and the final phase label.
5. `--features`: export bidding feature rows via `TraceFeatureExporter` and print up to 20 JSON rows.
6. `--annotate-plays`: run `ShallowRolloutTeacher.annotatePlayActions` with 6 samples per decision and print up to 40 lines.

Exit codes: 64 usage, 1 error, 0 success.

This CLI is offline. It reads a local JSON file path supplied by the caller.

## Persistence “API”

There is no repository or database. `GameStore` encodes Codable values with `JSONEncoder` and writes atomically. Consumers of the files should use the same Codable types and tolerate decode defaults documented in [Data model](data-model.md).

## What is not an API

- No REST, GraphQL, or websocket endpoints.
- No authentication API.
- No StoreKit surface in the sources.
- `GameplayPolicyScoring` is an in-process hook for a future model; the app constructs `GameAI` with the default nil overlay.
