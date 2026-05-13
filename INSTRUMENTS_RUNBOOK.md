## Instruments runbook (Domino42)

Offline-only SwiftUI app. Primary risks are **main-thread work**, **excessive disk I/O**, and **long-lived Tasks**.

### 1) Time Profiler
- **Goal**: confirm AI + engine steps don’t spike CPU or block the main thread.
- **How**
  - Run a full game with AI enabled.
  - Record during: bidding loops, trick resolution, end-of-hand scoring.
- **Hotspots to inspect**
  - `GameAI.choosePlay(...)` and helpers in `Sources/GameAI/GameAI.swift`
  - `GameEngine.reduce(...)` / `applyPlay(...)` in `Sources/GameCore/GameEngine.swift`
  - SwiftUI layout during active play (HUD + `DominoTileView`)

### 2) Allocations + Leaks
- **Goal**: confirm no retained growth per hand / per trick.
- **How**
  - Start Allocations.
  - Play 20–30 hands.
  - Look for monotonic growth in persistent allocations.
- **Things to watch**
  - `GameStore` tasks: `aiTask`, `autosaveTask`, `lingerClearTask` in `Sources/GameUI/GameStore.swift`
  - Any arrays that grow without bounds (e.g., traces/logs)

### 3) Main Thread Checker
- **Goal**: ensure I/O and heavy work aren’t on the main thread.
- **Checks**
  - Persistence writes in `GameStore` (snapshot/stats/settings)
  - Any future image rendering / expensive drawing changes in `DominoTileView`

### 4) Energy Log
- **Goal**: confirm no wakeups/CPU churn when idle.
- **How**
  - Leave app idle on table screen and on main menu.
  - Observe if tasks continue running.
- **Common causes**
  - runaway async loops (`runAIIfNeeded` safety loops)
  - frequent autosave scheduling

### 5) Core Animation / SwiftUI
- **Goal**: 60fps on typical devices; no pathological overdraw.
- **How**
  - Turn on Color Blended Layers / Overdraw (Xcode Debug).
  - Watch `DominoTileView` shadows and overlays.

### Pass criteria (practical)
- No leaks across 30+ hands.
- No sustained >20% CPU when idle.
- No UI hitching during AI turns with normal animation speed.

