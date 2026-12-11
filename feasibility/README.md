# First Android feasibility comparison

One scene, one native host, one Flutter host. There is no plugin API, benchmark
service, scenario framework, or iOS harness in this first slice.

## Requirements

- Flutter/Dart, Android SDK, JDK 21, Node/npm, and PowerShell.
- Authorized arm64 Android phone with Vulkan 1.1; the initial acceptance device
  is the Galaxy S24 FE. Native capability/driver compatibility is tested, not assumed.
- Set `sdk.dir` in each Android project's ignored `local.properties`. Flutter creates
  its own file; copy its Android SDK entry into `android_native/local.properties`.

## Run

```powershell
./feasibility/scripts/run-android.ps1 -Mode Native -DurationSeconds 600
./feasibility/scripts/run-android.ps1 -Mode Flutter -DurationSeconds 600
node ./feasibility/scripts/compare.mjs ./feasibility/results/native-<id>.json ./feasibility/results/flutter-<id>.json
```

The script prepares/verifies the scene, builds and installs the chosen app, stages
the local file, stops both experiment apps, and starts a clean process. After an
initial untimed storage-setup launch, loading is timed separately from a two-second
warm-up and the scripted route. The phone stays awake during the run. Results are
saved on the phone and pulled into ignored `feasibility/results/`.

Curated raw reports and the initial A/B and B/A observations are retained in
[initial S24 FE evidence](evidence/s24fe-initial/README.md).

Use `-DurationSeconds 15` for a smoke test, `-SkipBuild` for an unchanged APK, and
`-Serial <adb-device-id>` when more than one phone is connected. Keep the app
foreground; leaving it marks an active run interrupted. Reopen the app for another run.

For the experimental HCPP comparison, add `-Hcpp` to the Flutter command. The
default remains the original hybrid composition baseline. This checks the engine's
actual HCPP support and uses Flutter 3.47's matching controller; a fallback is not
accepted as an HCPP measurement. HCPP requires Android 34+ and Impeller/Vulkan.
See the [Flutter platform-view documentation](https://docs.flutter.dev/platform-integration/android/platform-views).

The focused [S24 FE memory investigation](evidence/s24fe-memory/README.md) retains
the memory breakdowns, isolation controls, and composition experiments.
`-FlutterUiFirst` tests painting this fixed, non-overlapping Flutter UI before the
native viewer to avoid an unnecessary overlay image layer. It preserves the
baseline by default and is not a general layout strategy for overlapping controls
or scrolling viewers. Do not assume its savings combine with `-Hcpp`.

Flutter navigation controls and other widgets over the viewer are required.
`-Overlay` adds a real translucent Flutter button above the native viewer; its
camera command is functional. Combine it with `-FlutterUiFirst` to test whether an
overlap restores the allocation that the non-overlapping layout avoided. Timed
memory comparisons leave the button untouched; interaction checks use a separate
run and record `manual_look_events` / `manual_yaw_offset_radians`.

`-ViewportWidth` and `-ViewportHeight` select physical pixels in both hosts and
are recorded in each report's case. Use matching aspect ratios for resolution
comparisons; the viewport dimensions are checked against the actual native view.
For example:

```powershell
./feasibility/scripts/run-android.ps1 -Mode Flutter -FlutterUiFirst -Overlay -ViewportWidth 480 -ViewportHeight 320 -DurationSeconds 30
./feasibility/scripts/run-android.ps1 -Mode Native -ViewportWidth 480 -ViewportHeight 320 -DurationSeconds 30
```

The [native texture assessment](native-texture-assessment.md) describes the Android
SurfaceProducer candidate and the separate iOS GPU-target work, including the SDK
API boundaries. The [Android texture spike results](evidence/s24fe-texture/README.md)
record matched measurements with overlays, plus image/lifecycle smoke checks.
The [overlay and resolution evidence](evidence/s24fe-overlays/README.md) records the
physical S24 FE tests. Overlapping controls restore the classic-hybrid image layer;
the overlay-enabled measurements are the appropriate architecture baseline.
The opt-in [Android texture spike](texture-spike.md) reuses the same runner and
overlay controls. Use `-Texture` for that output; the platform-view baseline is
still the default. Its SDK-internal bridge is experimental, not a package API.

## Matched case

`android_common/src/main/assets/case.json` is compiled into both apps:

- 960 × 640 **physical** pixels, render scale 1, 65° vertical field of view.
- 60 fps cap to expose headroom above the 30 fps baseline; no LOD and SH degree 0.
- Same local SPZ bytes, hash verified before timed loading (the verification also
  warms the file cache in both hosts; these are not cold-I/O measurements).
- Fixed position, one full yaw turn every 60 seconds; the same native Choreographer
  clock drives both apps. This is an initial rendering comparison, not the eventual
  room-to-room route.

Check that the image and orientation are correct before accepting measurements.
The actual native view dimensions and effective loaded splat/SH counts are in each report.

## Measurements and limits

Reports contain upload and first-completed-GPU-frame loading milestones, 1 Hz SDK
FPS/GPU/sort snapshots, sampled process PSS, thermal status, and battery temperature.
Zero/unavailable GPU measurements are recorded as null. Android's public SDK does
not expose the presentation timing flag or raw presentation intervals: these FPS
snapshots do **not** establish whole-screen delivery, frame-time percentiles, or
input latency. PSS samples provide an observed maximum, not exact loading high-water.
Loading measurements exclude application and Flutter-engine startup.

Compare release builds. A single A/B pair is exploratory: repeat in alternating
order at similar starting temperature/charging conditions before assigning an
embedding overhead or calling a regression. A 60 fps cap can hide headroom; compare
GPU timings and process memory as well, with their stated limitations.

## Scene status

See [scene provenance](scenes/README.md). The first furnished apartment asset is
provisional because of conflicting source license labels. Scene binaries stay out
of Git and APKs. A clearly licensed multi-room scene can replace it without changing
the host architecture.
