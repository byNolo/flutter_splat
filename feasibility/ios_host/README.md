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
respectively. Waypoint indices start at zero. Continuous route replay is pending.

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
static route anchors and two camera commands. Full route playback, broader
Flutter layout and lifecycle coverage, and physical iPhone performance remain
open. The next smallest step is a signed physical iPhone run of the current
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
