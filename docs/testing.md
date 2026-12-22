# Testing

## Targets

`swift test` runs three test targets from `Package.swift`.

### GameCoreTests

Depends on `GameCore` and `GameAI`. Covers the engine, scoring, traces, adaptive persistence, soaks, and parity.

Notable handwritten suites:

| Suite | Focus |
|---|---|
| `GameEngineTests` | Bid ladder, follow suit, trump, scoring, quit-early, splash partner lead |
| `PlayLegalityInvariantTests` | Legal plays stay consistent through a hand |
| `NelloContractTests` | Nel-O sit-out and scoring |
| `GameTraceTests` | Trace replay |
| `GameplayTraceExportTests` | Envelope encode/decode |
| `RulesetIntersectionPresetTests` | Default preset flags |
| `TrumpHudDisplayNameTests` | HUD trump labels |
| `AdaptiveAIStatsMutatorTests` | Event application |
| `AdaptiveAIPersistenceTests` | Adaptive snapshot coding |
| `EngineSoakTests` / `RandomSoak1000HandsTests` / `AdaptiveAISoakTests` | Long random play without illegal states |
| `ApkGoldenTraceSuiteTests` | Replay JSON logs in `ApkParityTraces` |

Generated suites add large matrices: seeded properties, unit edge cases (four files), golden-trace scale cases, and regression-trace cases. Those files are committed under `Tests/GameCoreTests/Generated/`.

Excluded from the `GameCoreTests` resource bundle: the parity and regression README files and `selfcheck_minimal.json`. The self-check JSON remains in the tree for humans and for runners that read from disk.

### GameAITests

Depends on `GameAI` and `GameCore`. Covers bid caps, trump classification, adaptive policy, defender events, partner ladder bidding, mark-bid types, no-trump play, fourth chair, pattern counter, table inference, rollout teacher, strategy bandit, feature export, and ML policy stub plumbing.

`GameAILegalityTests` is the main guard that opponents never propose an illegal action across many games, including forced last bidder with never-bids.

### GameUISnapshotTests

Depends on `GameUI`.

- `DominoTileSnapshots` — 6-4 black, 6-4 colored with trump marker, and colored accessibility size.
- `ChoiceDialogSnapshots` — dialog snapshot, including accessibility size.
- `NoApkVisualsGuardTests` — production sources must not reference APK visual types.

Goldens: `ui_refs/golden/iphone_15_pro_max/`. Failure artifacts: `ui_refs/artifacts/iphone_15_pro_max/`.

The committed `settings_a11y3.png` golden is a blank light canvas in this checkout. The snapshot test that records it is `test_settings_largeType_reduceMotion` in `ChoiceDialogSnapshots.swift`. Re-record on an Apple platform if that golden is stale. Tile goldens used in these docs show the 6-4 tile.

## How snapshot recording works

Environment key `SNAPSHOT_RECORD`:

- `1` writes the rendered PNG to the golden path and returns.
- otherwise compare bytes to the golden. Missing golden → skip. Mismatch → write rendered, golden copy, and diff, then fail.

Canvas: 430×932 points, scale 3, black background behind the view.

## Parity runner

`ApkParityRunner` and `ApkRunLog` decode the JSON format in `APK_RUN_LOG_FORMAT.md` and replay it against `GameEngine`. Optional `expect` fields assert phase, seat, contract, trump, trick, and legal plays.

## TraceReplay as a manual test

After exporting a hand from a DEBUG build:

```bash
swift run TraceReplay exported.json
swift run TraceReplay exported.json --features --annotate-plays
```

`replay_ok` means every recorded action was still legal under the current engine. A rules change that rejects an old action will fail replay; that is the signal to update fixtures deliberately.

## What is not covered by automated UI tests

There is no XCUITest target. Menu navigation, dialog z-order, and resume are manual checks. The release checklist lists the path New Game → Bid → Trump → Play → Display Tricks → Stats.

Instruments checks are manual and described in `INSTRUMENTS_RUNBOOK.md`.

## Linux note

Snapshot rendering uses `ImageRenderer` and UIKit or AppKit. Full snapshot tests need an Apple platform. Engine and AI tests are the portable core. This documentation task did not require changing or running the app UI.
