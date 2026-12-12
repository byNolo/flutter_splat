# Residence on the S20 FE — December 11, 2026

Both release hosts completed the matched **300-second** Residence route on the
physical S20 FE. Flutter used the existing SurfaceProducer texture output with
the overlapping Flutter control enabled and untouched. Screen recording was off.

This is an **exploratory older-device reference**, as agreed, rather than a
required 30 fps release gate. The Flutter path shows a substantial throughput gap
on this device. One native → Flutter pair identifies a follow-up question; it
does not establish its cause or verify presented frame rate.

## Configuration

- Samsung SM-G781W, Snapdragon SM8250, Adreno 650, Vulkan 1.1.128,
  Android 13 / API 33. Reported system MemTotal: 5,763,068 KiB.
- SplatKit 0.1.0-beta.4, Flutter 3.47.7 release, arm64. Both APKs contain the same
  native renderer library. Build and source hashes are in [environment.json](environment.json).
- `residence-room-route-v1`, period 116 seconds: two full loops plus 68 seconds.
- Same prepared 1,000,000-splat SPZ, SH 0, no LOD, render scale 1,
  960 × 640 physical viewport, 65° vertical FOV and 60 fps cap.
- Both completed with one scene load, 1,000,000 loaded splats / SH 0 throughout
  running samples, and zero manual camera commands.
- Flutter diagnostics show `ImageReaderSurfaceProducer`, one surface attachment,
  zero cleanups and one load. Its process log reports Vulkan initialization
  followed by **Impeller OpenGLES fallback**; SplatKit reports its Vulkan renderer.
  The fallback is retained evidence, not a diagnosis of the performance gap.

## Results

| Measurement | Native | Flutter texture + overlay |
| --- | ---: | ---: |
| Mean SDK FPS snapshot | 48.85 | 29.93 |
| Lowest SDK FPS snapshot | 0 | 0 |
| Lowest positive SDK FPS snapshot | 29.53 | 19.06 |
| SDK FPS snapshots below 30 | 4 / 295 | 165 / 292 |
| Mean latest GPU query, ms | 20.13 | 25.78 |
| Mean route process PSS, MiB | 175.89 | 215.04 |
| Observed sampled all-phase peak PSS, MiB | 287.15 | 334.47 |
| Load request → upload, ms | 880 | 584 |
| Load request → first completed GPU frame, ms | 927 | 631 |
| First → last running battery temperature, °C | 29.9 → 31.2 | 30.2 → 32.0 |
| Maximum reported thermal status | 0 | 0 |

Both zero FPS snapshots occur near route startup (native 120 ms, Flutter 402 ms).
They remain in the means, minima and below-30 counts. These SDK snapshots alone
cannot distinguish initialization of telemetry from a displayed stall. Native's
three other below-30 samples are approximately 29.53–29.55 fps. Flutter has
repeated lower readings across the route, so its mean near 30 does not establish
a sustained 30 fps baseline.

The first and second complete route cycles show:

| Measurement | Native cycle 1 → 2 | Flutter cycle 1 → 2 |
| --- | ---: | ---: |
| Mean SDK FPS snapshot | 48.10 → 49.22 | 30.55 → 29.38 |
| Mean latest GPU query, ms | 20.39 → 20.13 | 25.27 → 26.30 |
| Mean process PSS, MiB | 233.71 → 140.02 | 225.83 → 210.39 |

Flutter's mean process PSS is 39.15 MiB higher in this pair. The falling PSS
samples show that memory residency/accounting changes during these runs; they
do not measure exact allocation ownership. Do not interpret the much lower PSS
than the S24 FE as proof of lower physical GPU allocation: Android version,
driver accounting, memory residency and device conditions differ.

## Procedure and limits

ADB authorization was resolved before installation. A 15-second Flutter smoke
completed. Two subsequent ADB screenshot attempts hung; capture clients and their
identified device processes were stopped before either measured run. A separate
60-second Flutter preflight completed, and the user confirmed the scene was
upright, moving beneath a visible Look 0 overlay. These preflights are retained
separately and excluded from the comparison. Overlay tapping was not tested on
this device. No screenshots were taken during the measured pair.

Preflights reached thermal status 2. Rendering was stopped and the phone cooled
for approximately 4 minutes 44 seconds before native, reaching thermal status 0
and a prelaunch battery temperature of 30.2°C. After native, a 20-second cooldown
reached 30.4°C / status 0 before Flutter. The first running temperatures differ
by 0.3°C. Raw cooldown and starting-condition logs are retained.

USB stayed connected and charging. USB stay-awake was temporarily changed from
0 to 2 for the batch and restored to 0 afterward; both apps were stopped. No
brightness, clock or power-profile setting was changed. Ambient temperature,
automatic brightness, background services and GPU clocks were not controlled.
Media-projection snapshots report no active projection. The captured Flutter
process log contains no runtime exception.

SDK FPS is renderer telemetry, not verified whole-screen presented FPS, frame-time
percentiles or input latency. Latest GPU queries may repeat and omit Flutter
composition. Thermal status 0 does not establish constant clocks. PSS is sampled
at about 1 Hz; its maximum is not an exact loading high-water mark. Scene hashing
warms file I/O before loading, and loading excludes app/engine startup. Flutter
also had prior scene preflights; this is not a controlled cold-load comparison.

This pair uses later harness APKs than the
[S24 FE baseline](../s24fe-residence-five-minute/README.md); the scene, route and
timed renderer settings match, but the binaries, Android version and Flutter
backend differ. It is not a controlled cross-device regression test. Repeat or
reverse order before attributing a cause to embedding. No renderer, quality,
package API or benchmark infrastructure changes were made for this test.

## Evidence and reproduction

- [native.json](native.json), [flutter-texture-overlay.json](flutter-texture-overlay.json): raw measured reports.
- [comparison.json](comparison.json): output of the existing comparison script.
- [summary.json](summary.json): low-snapshot counts, ranges and complete-cycle summaries.
- [environment.json](environment.json): source/build provenance, settings and controls.
- `*-preflight.json`, `visual-confirmation.txt`: separate smoke/visual qualification.
- `*-cooldown.txt`, `*-start-*.txt`, `*-condition-checks.txt`, `*-log.txt`: retained conditions and focused process logs.

Scene provenance and preparation remain in the
[Residence qualification](../residence-preparation/README.md). Scene binaries and
rendered media are excluded from Git.

```powershell
./feasibility/scripts/run-android.ps1 -Mode Native -Case Residence -DurationSeconds 300
# Stop the native app and let the phone return to comparable starting conditions.
./feasibility/scripts/run-android.ps1 -Mode Flutter -Case Residence -Texture -Overlay -DurationSeconds 300
node ./feasibility/scripts/compare.mjs <native-report.json> <flutter-report.json>
```

Leave the phone unlocked, foreground and untouched; keep recording off. Review
the initial thermal/temperature samples before accepting a matched comparison.
