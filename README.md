# CastIt

Legacy landscape SpriteKit game for iPhone and iPad. Reactivation work is tracked in
https://github.com/guilermebarciki/CastIt/issues/2 through /9.

## Local development

- Xcode 26.2 (Swift 6.2.3) or newer.
- iOS 15.0 minimum, raised from 14.6 because Firebase 13 requires iOS 15.
- Open `CastIt.xcodeproj` (the workspace also works).
- Dependencies use Swift Package Manager. **Do not run pod install.** The original
  Podfile/lock are retained only as historical inputs to the audit.
- Commit `CastIt.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`.
- Pinned: Firebase 13.2.0, Google Mobile Ads 13.13.0, UMP 3.1.0.
- Meta was only used for automatic events and advertising identifiers, with no
  login or sharing consumers in this checkout. It is no longer linked.
- Analytics and automatic Crashlytics collection default to OFF. ATT alone must
  not be used to enable analytics. A future opt-in requires its own consent design.

Resolve packages and build:

```sh
xcodebuild -resolvePackageDependencies -project CastIt.xcodeproj -scheme CastIt \
  -clonedSourcePackagesDirPath build/SourcePackages

xcodebuild -project CastIt.xcodeproj -scheme CastIt -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/DerivedData -clonedSourcePackagesDirPath build/SourcePackages \
  -disableAutomaticPackageResolution CODE_SIGNING_ALLOWED=NO build
```

Replace Debug with Release for the second configuration. For tests, use a simulator
identifier from `xcrun simctl list devices available`:

```sh
xcodebuild -project CastIt.xcodeproj -scheme CastIt -configuration Debug \
  -destination 'platform=iOS Simulator,id=SIMULATOR_UUID' \
  -derivedDataPath build/DerivedData -clonedSourcePackagesDirPath build/SourcePackages \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO test
```

Unsigned archive, for inspecting device compilation and packaged manifests only:

```sh
xcodebuild -project CastIt.xcodeproj -scheme CastIt -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/CastIt.xcarchive \
  -derivedDataPath build/DerivedData -clonedSourcePackagesDirPath build/SourcePackages \
  -disableAutomaticPackageResolution CODE_SIGNING_ALLOWED=NO archive
```

An unsigned archive is **not** distribution validation. Before shipping, use the
existing Apple account/profile to sign, validate in Organizer, and test on physical
devices. Game Center capability must exist in the registered App ID and provisioning
profile. Unused development push entitlement has been replaced by Game Center.
No upload, submission, or publication is part of local verification.

## Ads and consent

- Debug always uses Google's sample units for banner, interstitial and rewarded.
- Release uses existing production units. Use launch argument `-CastItTestAds`
  to test Release with sample units. Never click production ads for testing.
- Configure and publish the appropriate UMP messages in **AdMob > Privacy &
  messaging**, including an ATT message if tracking is intended. No account-side
  message has been verified in this session.
- UMP updates before Mobile Ads initialization. Every ad load and presentation is
  gated on `canRequestAds`. Valid stored consent may permit contextual ads after
  an update network failure; a first-launch failure never bypasses consent.
- Menu > Privacy & support exposes ad choices when UMP requires them, and allows
  retrying a failed privacy request.
- ATT changes on activation clear cached ads. No Meta tracking or Analytics
  collection is enabled by that permission.
- Fullscreen objects are single-use. Failed loads retry at 15/30/45 seconds,
  then wait for a later view appearance or user action. No infinite polling.
- Interstitials require 120 seconds of active gameplay and a 120-second presentation
  cooldown within the current game controller. Rewarded grants exactly one continue
  only from the SDK's earned-reward callback.
- Logs contain ad error domain/code and response ID, without dumping full request
  information or identifiers. Use Ad Inspector on a registered test device for
  deeper diagnosis.

## Privacy and release configuration

The menu includes policy/support entry points, but actual HTTPS URLs are still
needed in Info.plist keys `CastItPrivacyPolicyURL` and `CastItSupportURL`. Missing
URLs show an honest unavailable message and remain a **release blocker**.
Do not invent a policy URL or mark privacy work complete on this basis.

Dependency privacy manifests are included in built products. No empty app manifest
was added: the current first-party source does not call required-reason APIs found
by the audit (UserDefaults, file timestamps, disk space, boot time or keyboards).
Inspect the final archive and SDK manifests; App Privacy declarations, tracking
domains, audience/age treatment, and the App Store privacy report still need human
verification against the actual account settings.

Crashlytics symbol upload is opt-in for a signed archive with build setting
`CASTIT_UPLOAD_SYMBOLS=YES`. It is skipped by local builds and unsigned archives.
Collection remains off until a deliberate privacy decision changes it.

## Operational follow-up

See `docs/REACTIVATION.md` for per-issue status and the remaining device/account
checks. Monitor production no-fill/error codes after release, update SDKs before
sunset, and rerun consent/ad/lifecycle checks after each SDK change.
