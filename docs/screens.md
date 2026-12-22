# Screens

The live UI is SwiftUI in `GameUI`. Layout reference images in `docs/images/apk-ref-*.png` come from `ui_refs/` and show the Android workflow the project set out to mirror. The current iOS skin is `DesignTheme`: system backgrounds, green accent, cards, and code-drawn tiles.

## Main menu — `RootView`

Buttons:

- **Play** — new game, then table.
- **Resume** — only if a snapshot file exists.
- **Statistics**
- **Preferences** (the view title; `HelpView` still says “Settings” in one sentence)
- **Help**

Background follows light/dark and high contrast. Color scheme follows `themePreference`.

## Help

Static “How to Play” text: bidding, trump, tricks, undo, a short settings list, and controls. It is not generated from the engine.

## Game table — `GameTableView`

![Current table layout](images/table-layout.png)

Structure, top to bottom:

1. HUD card: back chevron, phase pill, turn, trump when not in play, Details, status line, score summary. Optional AI rationale.
2. Prompt row: whose turn, open bid, follow-suit, Sevens instruction.
3. Square table: played tiles placed north, east, south, west. Trump tiles get a green marker. A just-finished trick can linger.
4. Bottom inset: contract, trump, led suit while playing; human hand in two rows (4 + 3); bar with Tricks, Bid, and Undo.

Human seat is south. Partner is north. West is Opponent Left. East is Opponent Right.

The navigation bar is hidden. Back returns to the menu. The in-progress game remains in `GameStore` and is autosaved.

### HUD score

- Points goal: “Us X · Them Y”, including live hand points while playing.
- Marks goal: marks versus the target.

Details opens a sheet with the bidding log and, during a trick, led suit and led tile.

`bidderBox` and `scoreboardBox` are still defined in `GameTableView` (status lines, Pts/Mk/Gm columns, set mark, quit-early chip, and a dead-contract hint). The view `body` does not place those two boxes on screen. The visible HUD is `hudRow` plus the Details sheet.

### Dialogs

Choice dialogs dim the table but leave the bottom hand strip undimmed so the hand stays visible. Dialogs sit above the hand so taps hit the menu.

| Dialog | When |
|---|---|
| Select Bid | Human taps Bid, or forced last-chance auto-open |
| Select Bid Type | After choosing a marks bid |
| Select Trump | Human must name trump |
| Select Doubles | Marks-low chose doubles trump |
| Nel-O Doubles | Nel-O bidder chooses doubles mode |
| Hand Over | After the deferred summary delay |
| Illegal play alert | Illegal tile tap |

Marks rows are labeled like `1 Mark (H, L, 7s)`. The type list comes from `legalMarkBidTypes`, so Low, Sevens, and Nel-O appear only when the ruleset allows them.

`BidPickerSheet` and `TrumpPickerSheet` are still in the package. `GameTableView` uses the in-table `ApkBidDialog` and `ApkTrumpDialog` instead.

### Tricks sheet — `TricksOverlay`

Us and Them sections, each tile from won tricks. Empty state: “No tricks yet”.

### Hand summary

Title “Hand Over” or “Hand Over — Set”. Shows result, contract, bidder, team, hand points, marks change. Coaching and practice goals appear when those settings are on. Next hand acknowledges the summary.

## Tiles — `DominoTileView`

![Black 6-4 tile](images/tile-6-4-black.png)

![Colored 6-4 tile with trump marker](images/tile-6-4-colored.png)

The table uses black pips. Snapshot tests also cover colored pips and a trump marker. Accessibility label is `Domino a-b`. Tile aspect ratio is 324×164.

## Statistics — `StatsView`

Header “42 Dominoes”. Filter menu: All Hands, Last 5, Last 10, Last 25.

Cards:

- **Games** — sum of scoreboard games, subtitle us-them.
- **Hands** — `handsPlayed`, subtitle us-them hand wins.
- **My Bids** — count and win-loss for the human as bidder.

All-hands rows use lifetime contract maps. Filtered rows use `myBidHandHistory`. Up to 24 all-time rows are shown.

Reference layout:

![Statistics reference](images/apk-ref-stats.png)

## Preferences — `SettingsView`

Cards: AI, Coaching & drills, Gameplay, Appearance, Advanced.

Player profile is a nested screen: active profile picker, new profile, reset learning, and adaptive calibration lines when adaptive AI is on.

Opening bid drill pushes `GameTableView` and loads the drill trace.

DEBUG maintenance buttons are compiled only in DEBUG.

## Debug trace — `DebugTraceView`

DEBUG: text editor, Load Trace, status line. Prefills the current gameplay export envelope when opened. Release: message that replay is disabled.

## Reference workflow screenshots

These images document the reference table workflow (bidder/bid/trump HUD, score columns, bid menu, tricks overlay). They are not the current SwiftUI rendering.

![Reference table](images/apk-ref-table.png)

![Reference bid menu](images/apk-ref-bid-menu.png)

![Reference play](images/apk-ref-play.png)

![Reference tricks](images/apk-ref-tricks.png)

## Orientation and devices

Info.plist allows portrait and landscape. The table sizes the square board from the available geometry and keeps the hand in a bottom safe-area inset.
