# APK Run Log Format (for parity automation)

This document defines the **machine-readable output** we need from automated APK runs so we can replay and diff against the Swift engine.

## Why this exists
- We want to compare **exact, step-by-step behavior** (especially `legalPlays`, trick winners, phase transitions).
- Human descriptions aren’t reproducible; logs are.
- The iOS app already supports replay via `GameTrace` (`Sources/GameCore/GameTrace.swift`). This format is designed to be trivially translatable into a `GameTrace` plus **optional expectations**.

## Recommended format: JSON (single file per run)

### Top-level schema

```json
{
  "version": 1,
  "game": {
    "rules": { /* ruleset fields */ },
    "dealer": "north|east|south|west",
    "seed": 12345,
    "initialHands": {
      "north": ["6-6","6-5","..."],
      "east":  ["..."],
      "south": ["..."],
      "west":  ["..."]
    }
  },
  "steps": [
    {
      "idx": 0,
      "action": { "type":"newHand" },
      "expect": {
        "phase": "bidding|selectingTrump|selectingDoubles|playing|handSummary|gameOver",
        "currentSeat": "north|east|south|west",
        "contract": "optional-string",
        "trump": "optional-string",
        "trick": {
          "leader": "north|east|south|west",
          "plays": ["south:6-4","west:..."]
        },
        "legalPlays": ["6-4","6-3"]
      }
    }
  ]
}
```

### Notes
- **`initialHands` is strongly recommended**: if the APK can emit the deal, we get perfect replay alignment.
- If the APK cannot emit the deal, emit at least a stable **seed** or a **TraceGame** string we can parse to reconstruct hands.
- `expect.legalPlays` is the single most valuable field for diagnosing “who can play what”.
- `expect` fields are optional. If provided, the iOS parity runner will assert them. If omitted, we can still replay actions and compare coarse milestones.

## Minimal viable format (actions only)

If you cannot instrument the APK to emit legality sets, emit just actions and any deal identifier:

```json
{
  "version": 1,
  "game": { "seed": 12345, "dealer":"north" },
  "actions": [
    { "type":"newHand" },
    { "type":"bid", "seat":"east", "contract":"31" },
    { "type":"selectTrump", "seat":"east", "trump":"sixes" },
    { "type":"play", "seat":"east", "domino":"6-5" }
  ]
}
```

This is still useful because we can replay and then add expectations later.

