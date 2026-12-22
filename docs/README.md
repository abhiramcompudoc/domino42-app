# Domino42 documentation

This folder is the project documentation for the `domino42-app` repository. Every claim is taken from the source in this checkout. Secrets, passwords, API keys, tokens, private keys, and login credentials are not documented. Where a configuration key exists, only the key name is listed.

The app is an offline Swift / SwiftUI implementation of four-handed partnership **42 Dominoes**. The package products are `GameCore`, `GameAI`, `GameUI`, `Domino42App`, and `TraceReplay`.

## How to read these docs

| Document | What it covers |
|---|---|
| [Purpose](purpose.md) | What the app is for, what it is not, and the clean-room scope |
| [Architecture](architecture.md) | Modules, layers, runtime ownership, and diagrams |
| [Setup](setup.md) | Tooling, opening the project, tests, and local APK decode |
| [Configuration](configuration.md) | Setting keys, ruleset flags, file names, and build setting names |
| [Data model](data-model.md) | Dominoes, seats, contracts, phases, snapshots, stats, traces |
| [Rules engine](rules.md) | Bidding, trump, legality, trick ranking, and scoring as implemented |
| [Main flows](main-flows.md) | Launch, new game, auction, play, resume, save, undo, drills, traces |
| [Screens](screens.md) | Menu, table, dialogs, statistics, preferences, help, debug replay |
| [APIs](apis.md) | In-process Swift APIs and the `TraceReplay` command line |
| [AI](ai.md) | Opponent decisions, adaptive learning, coaching, and tooling hooks |
| [Deployment](deployment.md) | iOS project, version fields, App Store notes, what this repo does not ship |
| [Maintenance](maintenance.md) | Tests, traces, persistence migrations, parity notes, performance |
| [Testing](testing.md) | Test targets, fixtures, snapshot goldens, and generated suites |

## Illustrations

Diagrams and reference images live in [`images/`](images/).

| Image | Role |
|---|---|
| [architecture-overview.png](images/architecture-overview.png) | Layered runtime architecture |
| [module-dependencies.png](images/module-dependencies.png) | Swift package module graph |
| [data-flow.png](images/data-flow.png) | Action → engine → UI → autosave |
| [persistence-flow.png](images/persistence-flow.png) | Documents JSON files |
| [hand-phase-machine.png](images/hand-phase-machine.png) | Hand phases driven by `GameEngine.reduce` |
| [user-play-flow.png](images/user-play-flow.png) | Player path from menu through a hand |
| [table-layout.png](images/table-layout.png) | Current SwiftUI table structure |
| [scoring-paths.png](images/scoring-paths.png) | End-of-hand scoring branches |
| [tile-6-4-black.png](images/tile-6-4-black.png) | Snapshot golden of a 6-4 tile with black pips |
| [tile-6-4-colored.png](images/tile-6-4-colored.png) | Snapshot golden of a 6-4 tile with colored pips and trump marker |
| [apk-ref-table.png](images/apk-ref-table.png) | Layout reference screenshot from `ui_refs/` (reference APK table) |
| [apk-ref-bid-menu.png](images/apk-ref-bid-menu.png) | Layout reference screenshot of a bid menu |
| [apk-ref-play.png](images/apk-ref-play.png) | Layout reference screenshot of trick play |
| [apk-ref-tricks.png](images/apk-ref-tricks.png) | Layout reference screenshot of the tricks overlay |
| [apk-ref-stats.png](images/apk-ref-stats.png) | Layout reference screenshot of statistics |

The five `apk-ref-*.png` files are copies of the layout references already stored in `ui_refs/`. They show the reference Android workflow the iOS app was written to mirror. They are not screenshots of the current SwiftUI skin. Current tiles are drawn in code by `DominoTileView`. Production UI uses `DesignTheme`, not the reference APK palette.

## Related files already in the repository

These files are outside `docs/` and remain the specialist notes:

- `README.md` — workspace overview and Xcode open steps
- `APK_SPEC.md` — observed reference-APK screens and option names
- `APK_PARITY_AUDIT.md` — parity checklist against the decoded reference
- `APK_RUN_LOG_FORMAT.md` — JSON log schema for parity replay
- `INSTRUMENTS_RUNBOOK.md` — performance checklist
- `PRIVACY_POLICY.md` — draft privacy text
- `RELEASE_CHECKLIST.md` — lightweight submission checklist

## Scope of this documentation set

This documentation describes the code that is committed. The reference Android package and an apktool decode tree are gitignored (`42_6.5_APKPure.apk`, `decoded_apk/`) and are not part of a clone. Nothing in the shipped app reads those files at runtime.
