# Setup

## Requirements

From `Package.swift` and the Xcode project:

- Swift tools 5.9
- iOS 16+ to run the app
- macOS 13+ is a declared package platform (useful for package builds and `TraceReplay`)
- Xcode, to run on a simulator or device

This documentation was written from the repository sources. Running the iOS UI requires Apple tooling; the package also declares macOS 13.

## Clone contents

A normal clone includes Swift sources, tests, `ui_refs`, docs in the repo root, `Package.swift`, and `Domino42iOS.xcodeproj`.

`.gitignore` excludes:

- `.build`, `Packages`, `DerivedData`, `.derivedData`, `build/`
- Xcode user data
- `.cursor/`
- `decoded_apk/`
- `42_6.5_APKPure.apk`

The reference APK and decode tree are local-only. `README.md` explains that parity notes refer to paths such as `decoded_apk/smali/...` as a conventional layout. Nothing in the shipped app reads those files.

## Open and run

From `README.md`:

1. In Xcode, File → Open and select the repository folder.
2. Select the `Domino42App` scheme.
3. Run on an iOS simulator or device.

Alternatively open `Domino42iOS.xcodeproj` and run the `Domino42iOS` target. Display name is `Domino42`. Bundle identifier in the project is `com.example.Domino42iOS`. Signing style is Automatic and `DEVELOPMENT_TEAM` is empty, so a local team must be selected in Xcode before a device build. That team value is a local Xcode setting, not a repository secret.

On first launch, `RootView` builds `Ruleset.texas42IntersectionDefault`, creates `GameStore`, and calls `loadIfPresent()`.

## Command-line package commands

From the repository root, with a Swift toolchain:

```bash
swift build
swift test
swift run TraceReplay path/to/trace.json
swift run TraceReplay path/to/trace.json --features
swift run TraceReplay path/to/trace.json --annotate-plays
```

`TraceReplay` exits 64 if the JSON path argument is missing, and exits 1 on decode or replay errors.

## Snapshot tests

`SnapshotHarness` reads environment key `SNAPSHOT_RECORD`. When that key equals `1`, goldens are written under `ui_refs/golden/iphone_15_pro_max/`. Otherwise a missing golden skips the test, and a mismatch writes rendered/golden/diff PNGs under `ui_refs/artifacts/iphone_15_pro_max/`.

The canvas is iPhone 15 Pro Max points: 430×932 at scale 3.

## Optional local APK decode

Only if you have rights to inspect a reference APK. Commands from `README.md`:

```bash
java -jar tools/apktool.jar d -f -o decoded_apk 42_6.5_APKPure.apk
```

or a system apktool:

```bash
apktool d -f -o decoded_apk 42_6.5_APKPure.apk
```

`tools/apktool.jar` is vendored for local decode. Do not commit the APK or `decoded_apk/`.

## Regenerating the Xcode project

```bash
ruby tools/generate_ios_xcodeproj.rb
```

The script deletes and recreates `Domino42iOS.xcodeproj`, wires Swift sources and resources, and writes `Domino42iOS/Info.plist` only if that plist is missing. It requires the Ruby `xcodeproj` library.

## Verify a fresh setup

1. `swift test` (or the Xcode test action) completes.
2. Launch the app: menu shows Play, Statistics, Preferences, Help. Resume appears only when `domino42_snapshot_v2.json` exists.
3. Play → Bid → trump if required → play a legal tile → Tricks → hand summary → Next hand.
4. Background the app and confirm Resume returns to the saved table.

Release-oriented checks are also listed in `RELEASE_CHECKLIST.md`.
