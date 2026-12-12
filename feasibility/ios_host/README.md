# iOS Residence feasibility

Two iOS app targets use the same public SplatKit `SplatMetalView`. `ResidenceNative`
is a standalone UIKit app. `Runner` embeds that view through Flutter `UiKitView`
and draws a Flutter **Look +15°** button over it. The control becomes available
after SplatKit reports its first completed world frame.

## Requirements and renderer choice

- Xcode with an iOS Simulator runtime. Checked on an M1 MacBook Air with macOS
  26.3.1, Xcode 26.6 (17F113), and the arm64 iPhone 17 Pro simulator on iOS 26.5.
- Flutter 3.44.5 and Dart 3.12.2 were used for the separate iOS harness. The
  Android host's Flutter 3.47.7 and Dart 3.13.5 setup stays in its own project.
- Both Xcode projects resolve exact SplatKit iOS `0.1.0-beta.4` via SwiftPM. The
  manifest uses Swift tools 5.9 and targets iOS 17+. Its release binary has
  arm64 device and arm64/x86_64 simulator slices. Physical devices need Apple
  GPU family 7 or newer (A14+). The simulator bypasses the family gate and
  still needs the Metal shaders to compile. The published binary lets these
  hosts build without CMake or a locally built renderer.
  [Release and package](https://github.com/Xget7/splatkit-ios/releases/tag/v0.1.0-beta.4)
- At monorepo commit `9cb3c047664419a062f21f65e147184c48f330d4`, the public
  Metal renderer takes a `CAMetalLayer` and a drawable size. It obtains the
  layer's next drawable and presents it. The capture path returns CPU BGRA
  bytes. The public interfaces expose no external `MTLTexture` render target.
  [MetalRenderer.h](https://github.com/Xget7/splatkit/blob/9cb3c047664419a062f21f65e147184c48f330d4/packages/splatkit-ios/Sources/SplatKitCore/include/SplatKit/metal/MetalRenderer.h)
- The platform-view path uses UIKit hybrid composition. Both hosts render
  directly to SplatKit's layer without per-frame pixel readback. A Flutter
  texture path would require an upstream or source-built Metal output API,
  a pool of Metal-compatible BGRA `CVPixelBuffer` targets, and synchronization
  for GPU completion, Flutter consumption and buffer reuse. See the
  [iOS platform-view guide](https://docs.flutter.dev/platform-integration/ios/platform-views)
  and the [FlutterTexture protocol](https://api.flutter.dev/ios-embedder/protocol_flutter_texture-p.html).

## Run locally

Run from the repository root. Set `simulator` to the UUID of a booted iOS
simulator from `xcrun simctl list devices booted`.

```sh
simulator=YOUR_SIMULATOR_UUID
scene=feasibility/scenes/residence-1m.spz
shasum -a 256 "$scene"
```

Expect `69b7ad4b8ba57ff3e3ee59593531958ac2bcf924235dc398d19cdff9e6f49a60`.
Both apps load from their own `Documents` directory. The build bundles only the
[existing shared route JSON](../android_common/src/main/assets/residence-route.json),
used for the starting pose, static waypoint inspections, lens and render settings.
The simulator fills the screen at its native scale. The Android run used a
fixed 960 × 640 physical-pixel viewport.

```sh
install_scene() {
  xcrun simctl install "$simulator" "$1" || return
  local app_data
  app_data="$(xcrun simctl get_app_container "$simulator" "$2" data)" || return
  mkdir -p "$app_data/Documents" || return
  cp "$scene" "$app_data/Documents/residence-1m.spz"
}

xcodebuild -project feasibility/ios_host/ios/Native/ResidenceNative.xcodeproj \
  -scheme ResidenceNative -configuration Release \
  -destination "platform=iOS Simulator,id=$simulator" \
  -derivedDataPath feasibility/results/ios-native-build CODE_SIGNING_ALLOWED=NO build

native=dev.bynolo.feasibility.residenceNative
install_scene feasibility/results/ios-native-build/Build/Products/Release-iphonesimulator/ResidenceNative.app "$native"
xcrun simctl launch --terminate-running-process "$simulator" "$native"
```

Wait for **First Metal frame**. In the UIKit app drag to change yaw and pitch, tap
**Look +15°** to turn, and tap **Forward 0.5 m** to move in the view direction.
Append `--waypoint 5`, `--waypoint 8` or `--waypoint 14` to a launch command
to open the hallway, north bedroom or south bedroom pose from the route,
respectively. Waypoint indices start at zero. Append --route for timed playback,
as described in the December 12 continuation below.

```sh
(cd feasibility/ios_host && flutter build ios --simulator --debug)
flutter_app=dev.bynolo.feasibility.residenceIos
install_scene feasibility/ios_host/build/ios/iphonesimulator/Runner.app "$flutter_app"
xcrun simctl launch --terminate-running-process "$simulator" "$flutter_app"
```

Tap the overlapping Flutter button and verify the count increments and the
rendered view turns. Use `simctl launch --console` to see upload, first-frame
and native pose logs. Keep screenshots and build outputs under ignored
`feasibility/results/`.

## Simulator result

Both apps loaded the exact Residence SPZ and reported a first completed Metal
frame with 1,000,000 splats and SH 0. The simulator used a 1206 × 2622 drawable
in portrait. UIKit rendered the upright living-room view, the hallway and both
bedroom anchors. An XCTest tap on **Forward 0.5 m** moved x from 5.000 to 4.500
at the starting heading. The Flutter UI test tapped the button over the Metal
image. Its count changed from 0 to 1, and the native pose log reported yaw
1.832 rad, up from 1.570 rad, at the same position. The before and after
screenshots show the room turning beneath the Flutter overlay.

Flutter analysis, the UIKit Release simulator build, the Flutter Debug simulator
build and unsigned arm64 device builds for both hosts passed. Screenshots,
the local XCTest result bundle and build logs are in ignored
`feasibility/results/` on the test Mac. This check covered the starting view,
static route anchors and two camera commands. The December 12 continuation
below records subsequent route and layout work. The next smallest step is a signed physical iPhone run of the current
Flutter platform view with this same scene and overlay. Extend that harness to
replay the shared route before collecting sustained frame pacing and memory.
A Flutter texture experiment becomes relevant if the physical platform-view
measurements show a composition limit.

## Scene credit

[Residence | A Place That Never Existed](https://superspl.at/scene/79758e9e)
by **Mike Gezin / Gezin Studio**, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
Prepared for flutter_splat by reducing to one million splats, retaining SH 0,
rotating coordinates and converting to SPZ v3. See the
[preparation record and source notice](../evidence/residence-preparation/README.md).

## December 12 continuation

Merged Android main milestone `2efb73b` through local merge `03f988f`.
The subsequent iOS edits are left uncommitted for review.

Both existing hosts now accept `--route` and optional `--duration 120`.
They verify SHA256 before the SDK load, wait for world-frame readiness and the
JSON warmup, and use a shared native clock to replay the JSON route. Static
`--waypoint` remains available. Route results are written atomically to
Documents/route-result.json. The [120-second functional reports](../evidence/ios-residence-route/README.md)
retain one load and zero manual commands for each host.

The Flutter screen adds embedded/dedicated layouts, Explore/Done, resize,
remove/recreate, Snapshot, Run 10 minutes and Share results. Active viewer input
uses an eager Flutter recognizer. A local XCTest sequence passed overlay input,
Explore/Done, resize, three recreations and background/return. Quantified scroll,
exact pose preservation, rotation and memory-release qualification remain open.
The initial broad-swipe test scrolled its controls out of view and failed.
The successful retry used a targeted viewer drag. Subsequent source changes
keep the viewer mounted in a non-lazy scroll container.

The automated run uses the existing native route timer. One JSON file contains
configuration, approximately 1 Hz samples, requested route checkpoints and scene
credit. Sharing opens the iOS share sheet. Manual camera input, resizing,
backgrounding and disposal terminate the active run with a reason. The active
run disables idle locking and restores its prior value on termination.

Loading milestones measure SDK load request to upload callback and first
completed world-GPU-frame callback. Hashing occurs before this clock and warms
file access. App/Flutter startup and hashing are excluded. The first-frame
callback may precede presentation of the requested starting camera pose.

SDK FPS is its half-second renderer snapshot. The SDK's presentTiming flag is
retained verbatim. The simulator's Metal path lacks presentation callbacks, so
its timing fields cannot qualify display performance. Latest GPU time comes from
the SDK Metal command buffer completion timestamps and can repeat across samples.
It excludes Flutter composition. Percentiles, whole-screen presented FPS and
input latency are unmeasured. Resident memory is task_info resident_size sampled
at 1 Hz, not PSS, exact GPU ownership or an exact peak. Battery level may be -1
when unavailable. Thermal state and Low Power Mode are platform observations.

Use separate processes for native and Flutter comparisons. Match actual drawable
dimensions, settings, duration and starting temperature/power conditions.
Sequential runs have order, thermal and cache effects. Repeat alternating order
on a physical iPhone before drawing performance conclusions.

## TestFlight preparation

The Mac has an Apple Development identity and a local provisioning profile for
another application under team `KD2S59AH88`. The two feasibility identifiers
have no signing team committed. Configure signing for each existing target in
Xcode using that team. Distribution credentials and provisioning for these
identifiers still need verification.

For an optional self-contained fixture build, set `RESIDENCE_EMBED_SCENE=1`
in the Xcode build environment. The existing target's final build phase verifies
and copies the ignored prepared SPZ into the app resources. The runtime copies
it into Documents on first use and verifies it before loading. The result
includes the CC BY 4.0 attribution and preparation notice. Preserve those notices
when distributing. The binary remains excluded from Git.

Prepare Flutter Release configuration with
`flutter build ios --config-only --release --no-codesign` from ios_host.
Then archive the existing Runner workspace using Xcode Product → Archive, or:

```sh
RESIDENCE_EMBED_SCENE=1 xcodebuild \
  -workspace feasibility/ios_host/ios/Runner.xcworkspace -scheme Runner \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath feasibility/results/ResidenceFlutter.xcarchive \
  DEVELOPMENT_TEAM=KD2S59AH88 CODE_SIGN_STYLE=Automatic archive
```

For the standalone reference, archive
`ios/Native/ResidenceNative.xcodeproj`, scheme `ResidenceNative`, with its
existing bundle identifier. Keep archives and signing files under ignored paths.
Upload and distribution require separate user authorization.

Pinned physical-device eligibility is iOS 17+ with Apple GPU family 7 or newer,
covering A14+ iPhones, including iPhone SE third generation. iPhone SE second
generation and iPhone 11 use A13 and fall below the SDK's GPU requirement.
Simulator success does not qualify the physical-device 30/60 fps targets.

Apple permits up to 100 internal testers who are App Store Connect users with
app access. Friends can use external testing, up to 10,000 testers, without
App Store Connect roles. The first build added for external testing goes through
TestFlight App Review. Builds last up to 90 days. Use normal App Store Connect
distribution, since an Internal Only upload cannot be used for external testers.
See [Apple's TestFlight overview](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/)
and [internal tester rules](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers).

## Qualified checkpoint follow-up

The [December 12 checkpoint evidence](../evidence/ios-checkpoint/README.md)
supersedes the pending simulator items listed above. It records all doorway
directions in one loop, asserted scroll/pose transitions, same-scene
background/resume and rotation, settled recreation samples, and the full
600-second workflow with export. The numeric gesture tests exposed and fixed
pointer hit testing; their diagnostic button now stays in the app bar.

After Xcode account sign-in, a signed Flutter Release device build succeeded
under team KD2S59AH88, with its embedded fixture and verified code signature.
Physical-device installation, sustained performance and lifecycle remain pending.
The initial missing-account signing limitation is resolved.
