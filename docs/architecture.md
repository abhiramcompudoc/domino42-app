# Architecture

## Overview

The app is a local Swift package. The UI never talks to a network service. `GameStore` owns mutable game state on the main actor. `GameEngine` is a pure reducer: callers pass a `GameState` and a `GameAction`, and the engine either mutates the state or throws a `GameError`.

![Layered architecture](images/architecture-overview.png)

```mermaid
flowchart TB
  App["Domino42App / Domino42iOS\nRootView"]
  UI["GameUI\nSwiftUI + GameStore"]
  AI["GameAI\nheuristics + adaptive policy"]
  Core["GameCore\nGameEngine + GameState"]
  Disk["Documents JSON\nsnapshot, stats, settings, adaptive AI"]
  CLI["TraceReplay CLI"]

  App --> UI
  UI --> AI
  UI --> Core
  AI --> Core
  UI --> Disk
  CLI --> Core
  CLI --> AI
```

## Package products

`Package.swift` (swift-tools-version 5.9) declares platforms iOS 16 and macOS 13.

| Product | Kind | Depends on |
|---|---|---|
| `GameCore` | library | none |
| `GameAI` | library | `GameCore` |
| `GameUI` | library | `GameCore`, `GameAI`; processes `Sources/GameUI/Resources` |
| `Domino42App` | executable | `GameUI`; processes `Sources/Domino42App/Resources` |
| `TraceReplay` | executable | `GameCore`, `GameAI` |

Test targets:

| Target | Depends on | Notes |
|---|---|---|
| `GameCoreTests` | `GameCore`, `GameAI` | Excludes parity/regression README and `selfcheck_minimal.json` from the test bundle |
| `GameAITests` | `GameAI`, `GameCore` | AI legality and policy |
| `GameUISnapshotTests` | `GameUI` | Tile and dialog snapshots |

![Module dependencies](images/module-dependencies.png)

```mermaid
flowchart LR
  Domino42App --> GameUI
  GameUI --> GameAI
  GameUI --> GameCore
  GameAI --> GameCore
  TraceReplay --> GameAI
  TraceReplay --> GameCore
```

## Layer responsibilities

### Domino42App

`Sources/Domino42App/Domino42App.swift` is the `@main` SwiftUI app. Its only scene content is `RootView()`. A placeholder text file sits under `Sources/Domino42App/Resources`.

The Xcode app target is named `Domino42iOS` and compiles the same `Domino42App` sources plus framework targets. `Domino42iOS/Info.plist` sets `CFBundleDisplayName` to `Domino42`, `CFBundleShortVersionString` to `1.0`, and `CFBundleVersion` to `1`.

### GameUI

`GameUI` is the presentation and session layer:

- `RootView` — menu, navigation, scene-phase save/load.
- `GameStore` — published `GameState`, settings, stats, adaptive store, undo history, trace recording, AI loop, autosave.
- Views — table, dialogs, tricks, statistics, preferences, help, debug trace replay.
- `AppSettings` — persisted preferences and conversion to `AIConfig`.
- `DesignTheme` — system-adaptive colors, high-contrast strokes, cards.
- `CoachTips` and `PracticeGoals` — post-hand coaching and micro-goals.
- `DominoTileView` — vector-drawn tiles. The table always requests black pips.

`ApkTheme` and `ApkAssets` still exist in the package, including PNG resources under `Sources/GameUI/Resources/ApkAssets`. `NoApkVisualsGuardTests` fails if any other Swift file under `Sources/` mentions `ApkTheme` or `ApkAssets`. Production screens use `DesignTheme` and `DominoTileView`.

### GameAI

`GameAI` chooses bids, mark types, trump, doubles handles, Nel-O doubles modes, and plays. Every choice is filtered against the engine’s legal menus in `GameStore.stepAIOnce`. Optional `GameplayPolicyScoring` can add a small play tie-break; the default overlay is nil, and `NullGameplayPolicy` returns zero.

### GameCore

`GameCore` is the rules authority:

- Tile and suit types.
- `Ruleset` and scoreboard.
- `Contract`, `Trump`, mark bid types, doubles handles, Nel-O doubles modes.
- `GameState` and `Phase`.
- `GameEngine.reduce` plus legality queries.
- APK-aligned suit, trump, and ranking helpers.
- Scoring ports `apkUpdateScorePoints` and `apkUpdateScoreMarks`.
- `GameTrace`, `GameplayTraceEnvelope`, `GameSnapshot`.
- `GameStats`, `PlayerProfile`, `AdaptiveAIStats`.
- Seeded shuffle (`SplitMix64`).

## Runtime ownership

```mermaid
sequenceDiagram
  participant View as SwiftUI view
  participant Store as GameStore
  participant Engine as GameEngine
  participant AI as GameAI
  participant Disk as Documents files

  View->>Store: send(action) for human
  Store->>Engine: reduce(state, action)
  Engine-->>Store: mutated GameState
  Store->>Disk: scheduleAutosave 450ms
  Store->>AI: runAIIfNeeded if not human turn
  AI-->>Store: legal choice
  Store->>Engine: reduce AI action
  Store-->>View: @Published state change
```

![Runtime data flow](images/data-flow.png)

Important store rules:

- Human `send` records undo history. AI and internal actions use `applyWithoutTrigger`, which updates state and the trace but does not add undo entries.
- Failed human actions pop the undo entry. The UI is expected to disable illegal choices; illegal tile taps show an alert and do not call `send`.
- `runAIIfNeeded` loops up to 2000 steps, waits for the completed-trick linger, then applies a pre-step delay from `animationSpeed`.
- A signature string detects “no progress” and stops the AI loop.

## Two build graphs

Developers can use either:

1. Swift Package Manager via `Package.swift`.
2. `Domino42iOS.xcodeproj`, which can be regenerated by `tools/generate_ios_xcodeproj.rb` (requires the `xcodeproj` gem). The generator creates framework targets `GameCore`, `GameAI`, `GameUI` and application target `Domino42iOS`, iOS 16.0, Swift 5.0.

The generator also copies GameUI image resources onto the app target so tiles are present even if framework resource embedding is wrong. Current `DominoTileView` draws pips in code, so play does not depend on those pip sprites.

## Offline boundary

No source file opens a URL session. Persistence is four JSON files in the app Documents directory. `GameplayTraceEnvelope` uses CryptoKit SHA-256 only to fingerprint a `Ruleset` for export metadata. That fingerprint is a rules hash, not a credential.

## Concurrency

`GameStore` is `@MainActor`. AI steps, linger timers, and autosave run as main-actor `Task`s with sleeps. `INSTRUMENTS_RUNBOOK.md` calls out `aiTask`, `autosaveTask`, and `lingerClearTask` as the long-lived tasks to watch.

## Phase model

![Hand phase machine](images/hand-phase-machine.png)

`Phase` cases: `bidding`, `selectingMarkBidType`, `selectingTrump`, `selectingDoubles`, `selectingNelloDoubles`, `playing`, `handSummary`, `gameOver`.

`GameEngine` assigns every case except `gameOver`. The HUD still has a “Game over” label for that case. Scoreboard `gamesUs` / `gamesThem` increment when a match target is reached, then the next hand starts after the player acknowledges the summary.

Full phase behavior is in [Rules engine](rules.md) and [Main flows](main-flows.md).
