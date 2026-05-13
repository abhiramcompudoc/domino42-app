# 42 Dominoes (iOS clean-room)

This workspace contains a clean-room Swift/SwiftUI implementation of a **42 Dominoes** game, designed to mirror the workflow/UI of the provided Android APK **without** copying its proprietary code/assets.

## What’s in here

- `ui_refs/`: Screenshot references used to mirror UI layout
- Swift Package targets:
  - `GameCore`: Rules + state machine + scoring
  - `GameAI`: Heuristic bidding + play
  - `GameUI`: SwiftUI screens/components
  - `Domino42App`: iOS SwiftUI app entry (open in Xcode)

## Reference APK and `decoded_apk/` (local only)

The reference Android package and an **apktool** decode tree are **not committed** (smaller clones; you supply your own copy where you have rights to use it). Parity notes in `APK_SPEC.md` and `APK_PARITY_AUDIT.md` refer to paths like `decoded_apk/smali/...` as a conventional layout.

1. Obtain the reference APK (same artifact your team is allowed to inspect), and save it in the repo root as `42_6.5_APKPure.apk` (or adjust the name and commands below).
2. Decode with **apktool** into the path the docs expect — pick one:
   - Bundled jar (no global install):

```bash
java -jar tools/apktool.jar d -f -o decoded_apk 42_6.5_APKPure.apk
```

   - Or a [system-installed apktool](https://apktool.org/):

```bash
apktool d -f -o decoded_apk 42_6.5_APKPure.apk
```

3. After that, local paths such as `decoded_apk/smali/com/gmail/droid42app/Game.smali` match the audit documents. Nothing in the shipped iOS app reads these files at runtime.

## Open in Xcode

Open the folder as a Swift Package in Xcode:

- File → Open… → select this folder (`42 Dominoes App`)
- Select the `Domino42App` scheme and run on an iOS simulator/device.

## App Store notes

- See `PRIVACY_POLICY.md` for a draft privacy policy.
- See `RELEASE_CHECKLIST.md` for a lightweight submission checklist.

## Legal/branding note

This project uses **new branding/assets**. Do not ship third-party branding/assets unless you have explicit rights and the license permits it.

