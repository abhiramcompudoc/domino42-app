# APK Parity Audit (WIP)

This document is the **authoritative checklist** for matching the reference Android APK’s rules/behavior.
Each section is assessed against decoded smali (`decoded_apk/smali/com/gmail/droid42app/...`) and our Swift engine/UI.

Legend:
- **MATCH**: implemented to the APK algorithm and covered by tests
- **MISMATCH**: known discrepancy vs APK (must fix)
- **UNKNOWN / NOT YET AUDITED**: not fully extracted/verified yet
- **NOT MODELED**: APK behavior exists but we have no equivalent concept yet

## 1) Auction / bidding

- **Bid ordering ladder & “specials interleave”**: **MATCH**
  - Swift: `Sources/GameCore/Contract.swift` (`apkBidKey`)
  - Swift: `Sources/GameCore/GameEngine.swift` (`legalBids`, `applyBid`)
  - Tests: `Tests/GameCoreTests/GameEngineTests.swift` (bid ladder tests)

- **Bid menu construction (APK `PlayActivity.uiHumanBid`)**: **MATCH**
  - Includes: normalize high bid by `% 42`, hide-rare behavior, mark “next rung only”

- **Opening cap (cannot open > 2 marks)**: **MATCH**

- **No decreasing numeric bids (e.g. after 31, 30 not offered)**: **MATCH**
  - Enforced by `contractBeats` ordering

- **Forced last bidder (remove Pass if 3 passes, no opener, force enabled)**: **MATCH**

- **Splash/Plunge availability depends on doubles count + allowSplash**: **MATCH**

- **Splash/Plunge “bidder shifts to partner (+2) and that seat leads & chooses trump”**: **MATCH (fixed)**
  - APK: `Game.completeBidding` shifts `bidder_m = (bidder_m + 2) % 4` for `%42 == 2 || 3`
  - Swift: `Sources/GameCore/GameEngine.swift` (bidding completion + trump selection + playing seat assignment)

- **`Hand.setLeadSplash()` behavior**: **NOT MODELED (likely impacts play/lead rules)**
  - APK: `Hand.setLeadSplash()` toggles `leadSplash_m` and sets `bid_m = 42` depending on conditions.
  - We currently do **not** model `leadSplash_m` or this bid rewrite.
  - Update: **PARTIAL (flag modeled, downstream effects UNKNOWN)**
    - APK:
      - `decoded_apk/smali/com/gmail/droid42app/Game.smali` (bidding completion calls `Hand.setLeadSplash()`; see the `invoke-virtual ... setLeadSplash()` site)
      - `decoded_apk/smali/com/gmail/droid42app/Hand.smali::setLeadSplash`
    - Swift:
      - `Sources/GameCore/GameState.swift` (`leadSplash`)
      - `Sources/GameCore/GameEngine.swift` (sets `state.leadSplash = true` when Splash/Plunge completes bidding)
    - Tests:
      - `Tests/GameCoreTests/GameEngineTests.swift::testSplashTrumpChosenByBidderPartner`

## 2) Trump + doubles selection

- **Trump selection seat**: **MATCH** (including Splash/Plunge chooser = partner)
- **Doubles trump option gated by rules**: **MATCH**
- **Doubles handle menu gating by rules**: **MATCH**
- **When doubles-handle prompt appears (APK vs our flow)**: **UNKNOWN**
  - APK appears to prompt doubles handle in specific flows; we currently only require it for low-marks choosing doubles.

## 3) Follow-suit legality (critical)

- **APK-style led suit computation (`Domino.getSuit`)**: **MATCH (core), plus HUD surfaced**
  - Swift helper: `GameEngine.ledSuit(trick:trump:)` used in UI Details.

- **Doubles behavior in suit-trump hands (e.g. `2-2` follows twos)**: **MATCH (fixed)**
  - Previously a bug: doubles were treated as “doubles suit” in non-doubles-trump hands.
  - Test: `testFollowSuit_SuitTrumpLeadTwo_AllowsDoubleTwo`

- **Doubles-trump follow rules (ownSuit/high/low variants)**: **MATCH** (covered by tests)

## 4) Trick winner / ranking

- **APK value comparison (`Domino.getValue(trump, leadSuit)` + `Trick.calcHighValue`)**: **MATCH**
- **Doubles-trump winner ordering nuances**: **MATCH** (covered by tests)

## 5) Contracts & win conditions

- **Points bids (30–41)**: **MATCH (modeled)**
- **Marks bids**: **MATCH (modeled)**
- **Low / Sevens / Splash / Plunge**: **PARTIAL**
  - Core mechanics exist, but any dependence on `leadSplash_m`, `bidderLedSixFiveFirst_m`, `mustWinRest_m`, etc. is **not yet audited/ported**.

## 6) Scoring (highest risk area)

Status: **MATCH (ported from APK)**

- **Marks + points scoring algorithm**: **MATCH**
  - APK:
    - `decoded_apk/smali/com/gmail/droid42app/Game.smali::updateScoreMarks`
    - `decoded_apk/smali/com/gmail/droid42app/Game.smali::updateScorePoints`
  - Swift:
    - `Sources/GameCore/GameEngine.swift::apkUpdateScoreMarks`
    - `Sources/GameCore/GameEngine.swift::apkUpdateScorePoints`
    - `Sources/GameCore/GameEngine.swift::applyEndOfHandScoring`
  - Tests:
    - `Tests/GameCoreTests/GameEngineTests.swift` (score marks/points unit tests)

Notes:
- APK’s **mid-hand** threshold state (`Hand.okToLosePoints`, `mustWinRest_m`, `countMatters_m`, etc.) still matters for **quit-early** and possibly special-contract semantics, but the **end-of-hand score posting** is now a direct port and covered by tests.

### What the APK actually does (partial extraction so far)

- **The APK maintains per-hand running point totals**:
  - `usPointValue_m`, `themPointValue_m` (incremented each trick via `Game.sumPointValue(winnerSeat, trickPointValue)`)
  - Smali: `Game.sumPointValue` (`decoded_apk/smali/com/gmail/droid42app/Game.smali` around `.method public sumPointValue(II)V`)

- **At trick end, APK runs early-termination / “quit early” logic** driven by:
  - current high bid (normalized by `% 42` in some cases),
  - current `usPointValue_m` / `themPointValue_m`,
  - `gameObjective_m` (different objective modes),
  - special cases like “laydown sevens”
  - Smali: `Game.completePlay` (`decoded_apk/smali/com/gmail/droid42app/Game.smali` starting at `.method public completePlay()V`)

- **The APK pushes “risk thresholds” into each Hand** each trick:
  - `Hand.okToLosePoints(pointsLeftToGet, pointsLeftToLose, gameObjective)`
  - Smali: `Game.completePlay` calls `Hand.okToLosePoints(v7, v9, gameObjective_m)` per seat.

- **Bid setup is objective-dependent** (this influences AI AND likely scoring / set decisions):
  - `Hand.setupBid(...)` writes multiple bid constraint fields:
    - `bid30Min_m`, `bid31Min_m`, `bid34Min_m`, `bidSplashMaxMarksAhead_m`, `bidLowMax_m`
  - These values change based on the `p9` parameter (objective/difficulty mode) and on `handNumber_m`.
  - Smali: `Hand.setupBid(ZZZZZZZZIZ)V` (`decoded_apk/smali/com/gmail/droid42app/Hand.smali` at `.method public setupBid(...)V`)

### Why this means our scoring is almost certainly wrong today

Our Swift scoring (`GameEngine.applyEndOfHandScoring`) currently:
- computes total 42 points per hand and applies them at hand-end,
- treats “set” as defenders getting a flat 42 (for non-marks) when bidder fails,
- uses simplified win conditions for specials (e.g. splash/plunge == 42).

But APK clearly uses additional state and early-termination logic throughout the hand, and writes per-seat
“points left to get / lose” constraints into `Hand`, which implies more nuanced “made/set” and/or objective modes
than our current model.

### Stored bid integers (critical to scoring)

- **HighBid stored encoding for Low/Sevens types**: **MATCH**
  - APK:
    - `decoded_apk/smali/com/gmail/droid42app/PlayActivity.smali` initializes `bidValues_ma` including `0x2a` (42) and `0x54` (84)
    - `decoded_apk/smali/com/gmail/droid42app/PlayActivity.smali::humanHighLow` mutates the stored bid:
      - Low: `highBid += 1`
      - Sevens: `highBid += 4`
  - Swift:
    - `Sources/GameCore/GameEngine.swift::apkStoredBidValue(for:)`
  - Tests:
    - `Tests/GameCoreTests/GameEngineTests.swift::testApkStoredBidValue_LowAndSevensMatchApkHighLowOffsets`

### Quit-early suggestion (mid-hand)

- **Quit-early check/✕ suggestion logic (core conditions)**: **PARTIAL**
  - APK:
    - `decoded_apk/smali/com/gmail/droid42app/Game.smali::completePlay` computes the suggestion each trick
    - `decoded_apk/smali/com/gmail/droid42app/Game.smali::quitEarly` sets `quitEarly_m` + `quitEarlyWinner_m`
    - `decoded_apk/smali/com/gmail/droid42app/Game.smali::uiDisplayQuitEarly` displays check vs X based on `quitEarlyWinner_m`
    - `decoded_apk/smali/com/gmail/droid42app/Hand.smali::okToLosePoints` updates per-hand thresholds each trick
  - Swift:
    - `Sources/GameCore/GameState.swift` (`quitEarlySuggestion`)
    - `Sources/GameCore/GameEngine.swift` (`apkQuitEarlySuggestion`, applied after each trick)
    - `Sources/GameUI/Views/GameTableView.swift` (HUD displays check/✕ suggestion during play)
  - Tests:
    - `Tests/GameCoreTests/GameEngineTests.swift::testApkQuitEarlySuggestion_BidderUs_CheckWhenRemIsOneAndOppHasPoints`
    - `Tests/GameCoreTests/GameEngineTests.swift::testApkQuitEarlySuggestion_BidderThem_XWhenRemIsOneAndOppHasPoints`
  - Not yet modeled:
    - Full `Hand.haveRemainingTricksForQuitEarly()` parity (requires complete remaining-domino table + high-equivalent nuances)
  - Update:
    - We now track played tiles (`GameState.playedDominos`) and port a first pass of `Hand.isDominoHighEquivalent(...)` gating.
    - We now gate “remaining tricks” using an APK-equivalent check that the bidder still holds **all unplayed trump tiles**
      (engine-friendly substitute for APK `numOfTrump == numOfTrumpLeft`).
    - Added targeted unit tests around the ported high-equivalent semantics.

### Next extraction targets (to move from UNKNOWN → MATCH/MISMATCH with certainty)

1. `Game.completePlay` full path to hand end (where it commits to `*_HandOver_m` fields and/or updates marks/games).
2. `Game.uiDisplayScore` and `Game.uiDisplayScoreHandOver` (to see exactly what is added to marks/games/points).
3. `Hand.win`, `Hand.winFollowSuit`, `Hand.winTrump`, `Hand.winWithoutTrumping*` (for special-bid success semantics).
4. `Hand.setMustWinRest`, `setCountMatters`, `setCountMattersBid` call sites (to see which contracts/conditions flip them).

## 7) Undo / UI prompts / phase timing

- **Undo legality & which phases allow undo**: **UNKNOWN**
- **Prompt timing & sheet auto-open behavior**: **UNKNOWN**
  - We’ve already fixed one UI regression where a global tap handler was closing the bid dialog.

## 8) AI legality + APK menu alignment

- **AI bids/trump/doubles/plays are selected only from engine-legal menus**: **MATCH**
  - APK source-of-truth menu logic reference: `decoded_apk/smali/com/gmail/droid42app/PlayActivity.smali::uiHumanBid`
  - Swift:
    - `Sources/GameAI/GameAI.swift` (`chooseBid`, `chooseTrump`, `chooseDoublesHandle`, `choosePlay`)
    - `Sources/GameCore/GameEngine.swift` (`legalBids`, `legalTrumpChoices`, `legalDoublesHandles`, `legalPlays`)
    - `Sources/GameUI/GameStore.swift` (`stepAIOnce` pre-validates proposed AI actions against legal menus)
  - Tests:
    - `Tests/GameAITests/GameAILegalityTests.swift::testNeverBidsHonorsForcedLastBidderLegality`
    - `Tests/GameAITests/GameAILegalityTests.swift::testAIActionsAlwaysStayLegalAcrossManyGames`

## 9) Known non-rule log spam (not parity)

- `Failed to send CA Event ...` (Apple telemetry): **Not a rules bug**
- `UIColor ... out of range`: **BUG** but UI/color pipeline, not engine rules (needs targeted fix)

---

## Immediate next parity tasks (engine)

1. Port/Model `leadSplash_m` and any downstream effects (lead selection, forced leads, “six-five first” flags).
2. Full scoring audit by extracting:
   - `Game.completePlay`
   - `Hand.setupBid`
   - `Hand.win`, `winFollowSuit`, `winTrump*`, `winWithoutTrumping*`
3. Add a “match-length” soak test (many hands + many games) with invariants beyond “no crash”.

