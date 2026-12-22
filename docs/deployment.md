# Deployment

## What can be shipped

The deployable client is the iOS app:

- Swift package executable `Domino42App`, or
- Xcode application target `Domino42iOS`.

Display name: `Domino42`. Marketing version in Info.plist: `1.0`. Build: `1`. Minimum iOS: 16.0. Device family: iPhone and iPad.

There is no backend to deploy. The privacy draft says the MVP has no analytics, ads, or external SDKs.

## Build artifacts in the repo

| Artifact | Purpose |
|---|---|
| `Package.swift` | SPM products and tests |
| `Domino42iOS.xcodeproj` | Xcode app + framework targets |
| `Domino42iOS/Info.plist` | Bundle display name, version, orientations |
| `tools/generate_ios_xcodeproj.rb` | Regenerates the Xcode project |

No CI workflow files are present in this checkout. Tests are run locally with `swift test` or Xcode.

## Signing

The checked-in project uses automatic signing and an empty `DEVELOPMENT_TEAM`. A developer sets the team in Xcode for device installs and archives. Do not commit signing certificates, provisioning profiles, or API keys. None of those files are in the repository.

Bundle identifier `com.example.Domino42iOS` is a placeholder-style identifier from the generator. Replace it with the identifier registered for distribution before an App Store submission. That change is a release task, not something this documentation pull request applies.

## App Store checklist already in the repo

`RELEASE_CHECKLIST.md` asks for:

- Final original app name, 1024 icon, optional launch screen
- Store description, screenshots, support URL, privacy policy URL
- Confirmation that third-party trademarks/assets are not included
- Offline play, save/resume, and the path New Game → Bid → Trump → Play → Display Tricks → Stats
- Version and build numbers
- App Privacy answers consistent with “no data collected”
- Privacy manifest if Apple requires it

`PRIVACY_POLICY.md` is a draft dated 2026-04-14. It says game save data stays on device and asks for a support contact before submission. The contact line is still a placeholder in that draft.

## Runtime deployment shape

After install, the app writes only to its sandbox Documents directory:

- snapshot
- stats
- settings
- adaptive AI store

Upgrading the app keeps those files if the bundle identifier and container stay the same. Codable defaults exist so older snapshots can load when new fields are added. See [Maintenance](maintenance.md).

## TraceReplay

`TraceReplay` is a developer executable, not an App Store product. It is useful on macOS for replaying exported JSON. It is not referenced by the iOS app target’s runtime UI except insofar as the same libraries are shared.

## What not to distribute

- `42_6.5_APKPure.apk` and `decoded_apk/` — gitignored reference material.
- `ui_refs` screenshots of the reference app — development references, not App Store screenshots of this client.
- APK-derived visual resources: production UI is guarded so it does not call `ApkTheme` or `ApkAssets`. The PNGs remain in the GameUI resource bundle and are also copied into the Xcode app target by the generator, but the live tile view draws its own pips.

## Suggested local archive flow

1. Set the signing team and a distribution bundle identifier in Xcode.
2. Run the test targets.
3. Exercise the release checklist path on a device, including background/resume.
4. Archive `Domino42iOS` and follow Apple’s upload process.

This repository does not contain Fastlane, export options plists, or store credentials.
