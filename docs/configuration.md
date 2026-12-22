# Configuration

This page lists configuration **names** only. It does not record stored values from any device, environment, or settings file.

There is no `.env` file and no remote configuration service. Runtime preferences are the `AppSettings` fields persisted as JSON. Rules that affect legality live on `Ruleset`, which is stored inside the game snapshot.

## AppSettings keys

Defined in `Sources/GameUI/Style/AppSettings.swift`. Saved to `domino42_settings_v1.json`.

| Key | Type in code | Default in `AppSettings.init` | Where it is used |
|---|---|---|---|
| `soundEnabled` | Bool | `true` | Persisted and decoded. No view currently reads it, and no audio playback code references it. |
| `animationSpeed` | `off`, `fast`, `normal` | `normal` | `GameStore` AI step delay and completed-trick linger. Preferences UI does not expose this picker. |
| `themePreference` | `system`, `light`, `dark` | `system` | `RootView` and `SettingsView` preferred color scheme. |
| `highContrastEnabled` | Bool | `false` | Theme strokes, accent, backgrounds. |
| `apkDifficulty` | `easier`, `easy`, `normal` | `normal` | Mapped in `toAIConfig()`: easier and easy → AI `easy`; normal → AI `normal`. Preferences labels are Easy / Normal / Hard. |
| `matchGoal` | `marks7`, `points250` | `marks7` | `startNewGame` sets `rules.goal` to marks target 7 or points target 250. |
| `hideRareBids` | Bool | `false` | Human bid menu and AI bid menu via `legalBids`. |
| `allowBidUndo` | Bool | `true` | Undo of bid and mark-bid-type actions. |
| `allowTrumpUndo` | Bool | `true` | Undo of trump, doubles, and Nel-O doubles actions. |
| `neverBids` | Bool | `false` | AI always passes when Pass is legal. |
| `aiAggression` | `normal`, `aggressive`, `veryAggressive` | `normal` | `AIConfig.aggression`. |
| `aiUseTipsHeuristics` | Bool | `true` | Play heuristics in `GameAI.choosePlay`. |
| `aiConservativeBidding` | Bool | `false` | Tighter AI numeric bidding. |
| `adaptiveAIEnabled` | Bool | `true` | Applies `AdaptiveAIPolicy` to opponent config and records adaptive events. |
| `coachingTipsEnabled` | Bool | `true` | Coaching block on the hand summary. |
| `explainAIChoicesEnabled` | Bool | `true` | HUD rationale line after AI actions. |
| `practiceGoalsEnabled` | Bool | `true` | Practice-goal strip on the hand summary. |
| `learnerOpeningCapsEnabled` | Bool | `false` | `AIConfig.learnerOpeningBidCap31`. |
| `handSummaryPauseSeconds` | Double | `1.0` | Delay before the hand-summary dialog; UI clamps to 0...2.5. |

Legacy decode keys, not written by the current encoder:

| Key | Role |
|---|---|
| `themeMode` | If decoded as `AppTheme.Mode.highContrast`, sets `highContrastEnabled`. |

`AppTheme.Mode` values `standard` and `highContrast` exist only for that backward-compatible decode.

## Preferences screen mapping

`SettingsView` exposes:

- Adaptive AI, AI strength, player profile
- Hand coaching tips, explain AI, practice goals strip, learner opening caps, opening bid drill
- Match goal, hide rare bids, hand summary delay
- Theme, high contrast
- Advanced → AI options: play style, 42 strategy heuristics, never bids, conservative AI bidding
- Advanced → undo options: allow bid undo, allow trump undo
- Advanced → debug and maintenance: reset current game, clear statistics
- DEBUG only: copy debug trace, replay debug trace

Keys stored but not shown on that screen: `soundEnabled`, `animationSpeed`.

## Ruleset keys

`Ruleset` is encoded with these keys: `dominoSet`, `goal`, `playersPerGame`, `handSize`, `numericBidMin`, `numericBidMax`, `maxMarksBid`, `allowLow`, `allowLowForceOnly`, `allowSevens`, `allowSevensForceOnly`, `allowSplash`, `forceLastBidder`, `allowNello`, `allowDoubleTrump`, `allowLowDoublesHigh`, `allowLowDoublesLow`.

`goal` encodes as points or marks with a target.

### Struct initializer defaults

If a `Ruleset` is built with the memberwise defaults in `Ruleset.swift`: points target 250, 4 players, hand size 7, numeric bids 30...41, max marks 7, `allowLow` true, `allowSevens` true, `allowSplash` true, `forceLastBidder` false, `allowNello` false, doubles flags true.

### App preset actually used for new play

`Ruleset.texas42IntersectionDefault`:

- goal points target 250
- numeric bids 30...41
- `allowLow` false, `allowSevens` false, `allowSplash` false
- `forceLastBidder` true
- `allowNello` false
- `allowDoubleTrump` true
- low doubles high/low true

`RootView` starts from this preset. `startNewGame` then replaces `goal` from `matchGoal`. Other preset flags stay as stored on `state.rules`.

Decode fallbacks if a key is absent: `goal` → points 250; `allowLow`/`allowSevens`/`allowSplash` → true; force and Nel-O → false; doubles flags → true. Those fallbacks matter when loading older snapshots, not when constructing the preset in code.

## AIConfig keys

Not persisted on their own. Built from settings by `AppSettings.toAIConfig()`, then optionally adjusted by `AdaptiveAIPolicy`.

Keys: `difficulty`, `hideRareBids`, `neverBids`, `aggression`, `playAggression`, `useTipsHeuristics`, `conservativeBidding`, `learnerOpeningBidCap31`, `adaptiveDefensePlayBonus`.

## Persistence file names

These are file names under the app Documents directory, not secrets:

| File name | Contents type |
|---|---|
| `domino42_snapshot_v2.json` | `GameSnapshot` (`state`, `savedAt`, `version`) |
| `domino42_stats_v1.json` | `GameStats` |
| `domino42_settings_v1.json` | `AppSettings` |
| `domino42_adaptive_ai_v1.json` | `AdaptiveAIStoreSnapshot` |

![Persistence files](images/persistence-flow.png)

On UIKit, writes set file protection attribute `FileProtectionType.complete`. Missing or undecodable files are ignored; defaults remain.

`GameSnapshot.version` default is `2`. `GameTrace.version` default is `1`. `GameplayTraceEnvelope.schemaVersion` is `1`. `AdaptiveAIStoreSnapshot.version` default is `1`.

## Test and tooling names

| Name | Where | Meaning |
|---|---|---|
| `SNAPSHOT_RECORD` | process environment, snapshot harness | `1` records golden PNGs |
| TraceReplay flags `--features` | CLI | Print bidding feature rows |
| TraceReplay flags `--annotate-plays` | CLI | Print shallow rollout annotations |

## Build setting names

From `Domino42iOS.xcodeproj` and the generator script. Names only:

- `PRODUCT_BUNDLE_IDENTIFIER`
- `INFOPLIST_FILE`
- `IPHONEOS_DEPLOYMENT_TARGET`
- `SWIFT_VERSION`
- `CODE_SIGN_STYLE`
- `DEVELOPMENT_TEAM`
- `TARGETED_DEVICE_FAMILY`
- `GENERATE_INFOPLIST_FILE`

Info.plist keys include `CFBundleDisplayName`, `CFBundleIdentifier`, `CFBundleShortVersionString`, `CFBundleVersion`, `LSRequiresIPhoneOS`, `UISupportedInterfaceOrientations`, `UIRequiredDeviceCapabilities`, `UILaunchScreen`, `UIApplicationSceneManifest`.

## Profile names

Adaptive learning stores `PlayerProfile.name`. The fresh default profile name is `Default`. Creating a profile in Preferences stores the name the user types. That name is local display data, not a login credential.
