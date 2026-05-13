# APK mirror spec (derived from `42_6.5_APKPure.apk`)

This document is our **single source of truth** for mirroring the Android APK’s workflow/UI/options in the clean-room iOS build.

> Source: read-only inspection of APK `classes.dex` strings + provided screenshots. No proprietary code/assets copied.

## Screens / flows

### Root/Menu
- New Game
- Resume
- Stats / Statistics
- Settings / Options
- Help

### Game table (main play screen)
- HUD left: Bidder / Bid / Trump
- HUD right: Points / Marks / Games with Us/Them rows
- Table surface with:
  - seat labels: Opponent 1 / Opponent 2 / Opponent 3 / You
  - played tiles placed N/E/S/W
- Button: Display Tricks (icon/name: `ic_tricks`, `displayTricks`, `uiDisplayTricks`)
- Button: Undo (icon/name: `ic_undo`, `Undo`, `undoPlay`, `buttonUndo`, `HelpUndo`)

### Bidding
- Dialog/sheet: Select Bid (`Select Bid`, `SelectBid`, `BID_DIALOG`, `BidDialogFragment`, `HUMAN BID MSG`)
- Bid type sub-menu: Select Bid Type (`Select Bid Type`, `SelectHighLow`)
- Bidding behaviors/settings hooks (see Settings section): `completeBidding`, `Never Bids`, `PLAY_NEVER_BIDS`, `NEVER_BID_VALUE`

### Trump selection
- Dialog/sheet: Select Trump (`Select Trump`, `SelectTrump`, `TRUMP_DIALOG`, `TRUMP_STATE`)
- Undo prompt: `UNDO TRUMP MSG` (`UNDO_TRUMP_MSG_ID` implied by pattern)

### Doubles selection (seems to exist)
- Dialog/sheet: Select Doubles (`Select Doubles`, `SelectDoubles`, `DOUBLES_DIALOG`, `DOUBLES_STATE`, `DOUBLES`)
- Contracts referencing doubles: `BidDoublesTrump` (and related `TRUMP_DOUBLE`)

### Tricks overlay
- Overlay/screen: Tricks (`Tricks`, `HelpTricks`, `uiClearTricks`)
- Shows won tricks by team (`Us` / `Them`) as a grid of dominoes

### Stats / Statistics
- Dashboard labels: `Statistics`, `buttonStatistics`, `spinnerStats`, `textViewMyBids`, `textViewUsGames`
- Display count options observed: `DISPLAY_5_GAMES`, `DISPLAY_10_GAMES`, `DISPLAY_25_GAMES`
- Clear stats:
  - Action: `Clear Statistics`, `ClearStatistics`, `clearStatistics`
  - Confirmation prompt: `Permanently erase all statistics?`

## Contract / bid menu (observed)

### Numeric bids
- Observed fields strongly suggest: 30..41 (`w30..w41` appeared previously; also `bid30Min_m`, `bid31Min_m`, `bid34Min_m`)

### Mark bids
- 1..7 marks:
  - `2 Marks` … `7 Marks`
  - formatting: `%-5s %1d Marks`

### Special contracts / modes
- High/Low mode selector: `HIGH LOW`, `BID_TYPE_HIGH`, `BID_TYPE_LOW`
- Sevens: `BidSevens`, `BID_SEVENS`, `BID_TYPE_SEVENS`, `STRAT_SEVENS`, `allowSevens_m`, `provSevensAllow`
- Splash: `BID_SPLASH`, `splashBid_m`, `leadSplash`, `leadSplash_m`, `leadSplashOff`, `setLeadSplash`, `provSplashAllow`, `allowSplash_m`
- Plunge: `BID_PLUNGE`, `plungeBid_m`, `Plunge`
- No Trump: `BidNoTrump`, `No Trump`, `TRUMP_NONE`, `TRUMP_NULL`

## Settings/Options (observed)

### Difficulty tiers
- `DIFFICULTY_EASIER`
- `DIFFICULTY_EASY`
- `DIFFICULTY_NORMAL`
- internal: `difficulty_m`, `provDifficulty`

### “Hide rare bids”
- `provHideRareBids`
- `uiHideRareBids_m`

### Undo
- Undo bid prompt: `UNDO BID MSG` (`UNDO_BID_MSG_ID`)
- Undo play: `undoPlay`, `uiDisplayBidUndo`

### AI/strategy toggles (names strongly suggest individual toggles)
Lead strategy:
- `Lead Low Set` (`leadLowSet`)
- `Lead Low Trump` (`leadLowTrump`)
- `Lead Win Trump` (`leadWinTrump`)
- `Lead Last Trump` (`leadLastTrump`)
- `Lead Count` (`leadCount`)
- `Lead Big Count` (`leadBigCount`)
- `Lead Pull Count` (`leadPullCount`)
- `Lead Avoid SixFour` (`leadAvoidSixFour`)
- `Lead Avoid Five Five` (`leadAvoidFiveFive`)
- `Lead Opponent Void` (`leadOpponentVoid`)
- `Lead Partner Not Void` (`leadPartnerNotVoid`)
- `Lead Only Off` (`leadOnlyOff`)
- `Lead Trump Punt` (`leadTrumpPunt`)
- `Lead Splash` / `Lead Splash Off` (`leadSplash`, `leadSplashOff`)
- `Lead Have 6/4` (`leadHaveSixFour`)
- `Lead Six Five` (`leadSixFive`)
- `Lead Win` (`leadWin`)

Discard strategy:
- `Discard Low` (`discardLow`)
- `Discard High`
- `Discard Off`
- `Discard Double` (`discardDouble`)
- `Discard Low Suit` (`discardLowSuit`)
- `Discard Splash Off` (`discardSplashOff`)
- `Follow Discard Off` (`followDiscardOff`)
- `Follow Low` (`followLow`)
- `Follow Count` (`followCount`)
- `Follow Trump Low` (`followTrumpLow`)
- `Follow Protect Count` (`followProtectCount`)
- `Follow Low No Catch` / `followLowNoCatch`

Doubles:
- `Select Doubles`
- `Doubles Low` / `Doubles High`
- `Doubles Own Suit`
- `getNumOfDoubles`, `numOfDoublesLeft`

Bidding behavior:
- `Never Bids` (`PLAY_NEVER_BIDS`)

Show trump:
- `Show Trump` (`followShowTrump`)

## Known gaps (need confirmation by deeper inspection/playtesting)
- Exact ordering and grouping of options in Settings/Options menu.\n- Exact behavior of “Hide rare bids” and “Never bids”.\n- Exact rules/ranking for High/Low/Sevens/Splash/Plunge and doubles selection.\n- Stats schema (SQL create-table string not reliably extractable via this simple scan; we’ll mirror via observed field names and behaviors).\n+
