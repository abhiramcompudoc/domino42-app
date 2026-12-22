# Purpose

## What this repository is

`domino42-app` is a clean-room Swift implementation of **42 Dominoes**, a four-player partnership trick-taking game played with a double-six set. The human plays one seat. Three computer seats fill the table.

The root `README.md` describes the workspace as a Swift/SwiftUI implementation designed to mirror the workflow and UI of a provided Android APK **without** copying proprietary code or assets. The iOS app uses new branding and assets. `PRIVACY_POLICY.md` states the app is designed to work offline and does not collect, store, or share personal data.

The GitHub repository description is: “Domino 42 — Swift package, iOS app, GameCore/GameAI, APK parity tooling.”

## Who it is for

- A player on iOS 16 or later, including iPhone and iPad (`TARGETED_DEVICE_FAMILY` is `1,2` in the generated Xcode project). The Info.plist supports portrait and both landscape orientations.
- A developer opening the folder as a Swift package, or opening `Domino42iOS.xcodeproj`.
- Offline tooling that replays recorded hands (`TraceReplay`) or exports bidding features and shallow play annotations.

There is no server, account system, multiplayer network, analytics SDK, or in-app purchase code in the committed sources.

## Game the code implements

The engine always uses a double-six set: 28 dominoes, 7 tiles per seat (`Ruleset` defaults and `DominoFactory.doubleSix()`).

Partners are North+South versus East+West. In the UI the human seat is `.south` (`GameStore` default). Labels are You, Partner, Opponent Left (west), and Opponent Right (east).

A hand proceeds through deal, auction, optional trump or doubles choice, seven tricks, and a hand summary. Match goals are:

- Points to a target (default preset target 250).
- Marks to a target (default preference target 7).

The app default ruleset is `Ruleset.texas42IntersectionDefault`: partnership 42, numeric bids 30...41, forced last bidder, doubles trump allowed, and Low / Sevens / Splash off. Variants exist in the engine and can be represented on a saved `Ruleset`, but `RootView` constructs new games from that intersection preset and then `GameStore.startNewGame` overwrites only `rules.goal` from the match-goal preference.

## What the project also contains

Besides the playable app, the repository holds:

- Heuristic opponents in `GameAI`, including optional adaptive tuning from on-device aggregates.
- Coaching tips, practice goals, and an opening-bid drill.
- Deterministic traces so a hand can be replayed exactly.
- Parity notes and a JSON run-log format for comparing behavior with a reference Android build the developer supplies locally.
- Snapshot tests for tile rendering.
- A draft privacy policy and release checklist.

## What this documentation does not do

It does not restate the reference APK’s proprietary implementation. Parity documents already in the repo point at local decode paths. It does not include secret values. The Xcode project’s `DEVELOPMENT_TEAM` is an empty string; no signing secrets are stored in the repository.
