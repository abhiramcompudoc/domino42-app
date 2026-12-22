# Maintenance

## Everyday development loop

1. Change rules in `GameCore` first. UI and AI should keep calling `legal*` and `reduce`.
2. Add or adjust a unit test in `GameCoreTests` or `GameAITests`.
3. If a bug depends on a specific deal and action sequence, save a `GameTrace` JSON under `Tests/GameCoreTests/RegressionTraces/` using the `reg_0001.json` naming described in that folder’s README. The generated regression suite expects those fixtures.
4. Run `swift test`.
5. If tiles or dialogs changed visually, run snapshot tests on Apple platforms. Set `SNAPSHOT_RECORD=1` only when intentionally replacing goldens.
6. Play a hand on device or simulator: bid, trump, follow suit, tricks, summary, resume after backgrounding.

Do not change application behavior in a documentation-only change. This docs set describes the current code.

## Where to edit

| Change | Primary files |
|---|---|
| Deal, bid ladder, legality, scoring | `Sources/GameCore/GameEngine.swift` and the `GameEngine+*.swift` extensions |
| Contract ranking | `Sources/GameCore/Contract.swift` |
| Rules flags | `Sources/GameCore/Ruleset.swift` |
| Opponent strength | `Sources/GameAI/GameAI.swift`, `BidEvaluator.swift`, `AdaptiveAI.swift` |
| Session, save, AI pacing | `Sources/GameUI/GameStore.swift` |
| Table UX | `Sources/GameUI/Views/GameTableView.swift` |
| Preferences keys | `Sources/GameUI/Style/AppSettings.swift` and `SettingsView.swift` |
| New source files in Xcode | Regenerate with `tools/generate_ios_xcodeproj.rb` or add them to the project |

`Package.swift` picks up sources by target directory. The Xcode project lists files explicitly, so a new Swift file can build under SPM and still be missing from `Domino42iOS` until the project is updated.

## Persistence compatibility

When adding a field:

- Prefer `decodeIfPresent` with a default, matching existing `GameState`, `Ruleset`, `AppSettings`, and `GameStats` decoders.
- Keep old keys readable if snapshots in the wild may contain them (`themeMode`, `passed`, marks without type, splash without tier).
- Bump `GameSnapshot.version` only when a migration story exists. Current writes use version 2.
- Envelope `schemaVersion` is 1. Bump it when the export shape or field meaning changes.

Corrupt files are ignored at launch. A bad snapshot means Resume may be offered (`hasSavedGame` only checks existence) and then load fails silently, leaving the fresh in-memory state. If that happens, Preferences → Reset current game writes a new snapshot.

## Traces

`GameStore` records every applied action, human and AI, from the snapshot taken at new game, load, or trace load. DEBUG Preferences can copy or replay that trace.

`TraceReplay` is the offline checker. Use `--features` and `--annotate-plays` when building datasets. Those flags do not change live play.

Parity JSON logs belong in `Tests/GameCoreTests/ApkParity/ApkParityTraces/`. The golden suite loads every `.json` there. The committed self-check file only applies `newHand`.

## Parity work

`APK_SPEC.md` and `APK_PARITY_AUDIT.md` are the specialist checklists. The audit marks scoring ports as matched to the reference update functions, and still lists partial items, including downstream `leadSplash` behavior and some quit-early gates.

When fixing parity:

1. Decode the reference APK locally if you have rights to inspect it.
2. Add a failing test or trace.
3. Port the rule in `GameEngine`.
4. Update the audit status only after the test exists.

Do not copy reference assets into the shipping UI. `NoApkVisualsGuardTests` enforces that production Swift files do not mention `ApkTheme` or `ApkAssets`.

## Performance

Follow `INSTRUMENTS_RUNBOOK.md`:

- Time Profiler around `choosePlay` and `reduce`.
- Allocations across 20–30 hands; watch unbounded traces.
- Main Thread Checker on persistence writes.
- Energy Log while idle on the menu and table.
- No leaks across 30+ hands; no sustained idle CPU above the runbook’s practical bar; no hitching at normal animation speed.

AI pacing sleeps on the main actor. Changing delays belongs in `GameStore` (`animationSpeed`, linger hold, hand-summary pause).

## Settings that are stored but not fully wired

Maintainers should know:

- `soundEnabled` is persisted and never read by playback or the preferences UI.
- `animationSpeed` affects pacing but has no preferences control.
- `Phase.gameOver` is displayed if present, but the engine never sets it.
- `BidPickerSheet` and `TrumpPickerSheet` are unused by the table.
- `StrategyBandit` is tested but not used by `GameStore`.
- `leadSplash` is stored; the audit says downstream lead effects are not fully modeled.

Treat those as known gaps, not as hidden configuration values.

## Tests to run after rules changes

- `GameEngineTests` for the specific rule.
- `PlayLegalityInvariantTests`.
- `RandomSoak1000HandsTests` or `EngineSoakTests` for crashes and stuck phases.
- `GameAILegalityTests` if menus changed, because AI must still find a legal action.
- Scoring tests if bid integers or goals changed.
- `NelloContractTests` if Nel-O follow or scoring changed.

Generated suites (`SeededPropertyTests_Generated`, unit edge matrices, golden trace scale, regression traces) are large. They are part of `GameCoreTests`.

## Documentation maintenance

If behavior changes, update the matching page under `docs/` and the index in `docs/README.md`. Keep configuration docs to key names. Do not paste device save files into the repository.
