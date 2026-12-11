# Residence five-minute native / Flutter texture baseline — December 11, 2026

Both release hosts completed **300 seconds** of the same Residence route on the
physical S24 FE, with screen recording off. Flutter used SurfaceProducer texture
output with the real overlapping Flutter control enabled and untouched.
This is a retained **single native → Flutter pair**, suitable as an initial
regression reference, not a universal performance guarantee or isolated causal
measurement of embedding overhead.

## Matched configuration

- Samsung SM-S721W, Android 17 / API 37, Samsung Xclipse 940, Vulkan 1.3.304.
- Flutter 3.47.7 release, Dart 3.13.5, SplatKit 0.1.0-beta.4. Both APKs contain
  the same native SplatKit library; hashes are in [environment.json](environment.json).
- `residence-room-route-v1`, period 116 seconds, run duration 300 seconds:
  two full loops plus 68 seconds of the third.
- Same local one-million-splat SPZ, SH 0, no LOD, render scale 1,
  960 × 640 physical viewport, 65° vertical FOV, 60 fps cap and native camera clock.
- Scene SHA256: `69b7ad4b8ba57ff3e3ee59593531958ac2bcf924235dc398d19cdff9e6f49a60`.
- Both reports completed, requested one scene load, retained 1,000,000 loaded
  splats / SH 0 throughout, and recorded zero manual camera commands.
- Flutter diagnostics identify `ImageReaderSurfaceProducer`, one attachment,
  zero surface cleanups and one scene-load request during measurement.

## Results

| Measurement | Native | Flutter texture + overlay |
| --- | ---: | ---: |
| Mean SDK FPS snapshot | 49.42 | 59.80 |
| Lowest SDK FPS snapshot | 37.98 | 56.13 |
| SDK FPS snapshots below 30 | 0 | 0 |
| Mean latest SDK GPU query, ms | 10.99 | 9.80 |
| Mean route process PSS, MiB | 457.06 | 660.83 |
| Observed sampled all-phase peak PSS, MiB | 460.60 | 671.69 |
| Load request → first completed GPU frame, ms | 468 | 460 |
| Initial → final battery temperature, °C | 30.9 → 30.9 | 30.9 → 32.4 |
| Maximum reported Android thermal status | 0 | 0 |
| Running samples | 293 | 292 |

The Flutter host used **203.77 MiB more mean process PSS** in this pair. This
includes its engine, UI, composition and producer resources; it is not a texture
buffer allocation measurement. The higher Flutter SDK throughput and lower latest
GPU queries do not establish a general Flutter speedup: output/presentation paths
differ, recording is off, order was not reversed, and the SDK query excludes a
complete accounting of Flutter composition.

Across the first and second full route cycles:

| Measurement | Native cycle 1 → 2 | Flutter cycle 1 → 2 |
| --- | ---: | ---: |
| Mean SDK FPS snapshot | 50.10 → 48.74 | 59.80 → 59.74 |
| Mean latest SDK GPU query, ms | 10.89 → 11.09 | 9.84 → 9.85 |
| Mean process PSS, MiB | 457.51 → 456.32 | 661.20 → 659.61 |

No accumulating sampled PSS growth is evident over these two loops. Five minutes
and sampled PSS do not prove absence of leaks or establish longer-duration
thermal behavior. Battery temperature is a coarse sensor proxy, not a GPU clock
measurement; thermal status 0 does not establish constant clocks.

## Procedure and controls

The first attempted native launch was rejected by the existing lock-screen guard
before a measurement started; no result from it is accepted. The successful pair
used fresh processes through the existing launcher. The Flutter release build
ran on the PC while the native measurement ran; no Flutter installation or
rendering ran on the phone during that native measurement.

After native completion, a separate [ten-second Flutter preflight](flutter-preflight.json)
checked the current APK's Residence selection, upright image, camera movement
and visible overlapping `Look 0` button. Its screenshot remains in ignored local
results and its measurements are excluded from the pair. The app was then stopped
and the phone cooled to 30.9°C / thermal status 0 before the timed Flutter launch.
Both timed reports' first running samples were 30.9°C.

USB remained connected and battery level was 100%. To avoid another idle lock,
stay-awake-on-USB was enabled **after** native measurement, held during cooldown
and Flutter measurement, and restored to its original value 0 afterward. Both
foreground benchmark views already keep the display awake while running.
No brightness, clock, power profile or renderer setting was changed. Ambient
temperature, background services, adaptive refresh and clocks were not locked.

No recording process was present in the preflight/timed-run checks. No screenshots
or camera input were taken during either 300-second measurement. Both apps were
force-stopped after completion and the original stay-awake setting was verified.

## Retained files and regression use

- [native.json](native.json) and [flutter-texture-overlay.json](flutter-texture-overlay.json):
  unmodified app reports, including the entire route case and requested camera
  telemetry. Their sample cadence is approximately 1 Hz, not exactly 300 samples.
- [comparison.json](comparison.json): output of the existing comparison script.
- [summary.json](summary.json): derived validation and whole-run, minute-window
  and full-cycle aggregates. First/last minutes cover different route phases;
  use the complete cycles as well when checking trends.
- [environment.json](environment.json): source hashes, APK/library hashes, SDK
  versions, ordering and conditions. Source was the uncommitted working tree
  based on commit `14ec9a6`; the hashes identify what was measured.
- `*-start-battery.txt` and `*-start-thermal.txt`: starting-condition snapshots.
  No APKs, scene binaries or scene images are included here.

Reproduce without recording, leave the overlay untouched, and let the phone cool
to comparable starting temperature between runs:

```powershell
./feasibility/scripts/run-android.ps1 -Mode Native -Case Residence -DurationSeconds 300
./feasibility/scripts/run-android.ps1 -Mode Flutter -Case Residence -Texture -Overlay -DurationSeconds 300
node ./feasibility/scripts/compare.mjs <native-report.json> <flutter-report.json>
```

Compare future runs per host using the same scene hash, route case, viewport,
quality settings, duration, build mode and similar initial temperature. Treat a
suspected regression as a reason to repeat in alternating order, not as a failure
based solely on this one pair. No automatic threshold or new benchmarking
framework was introduced.

SDK FPS is submitted/rendered-work telemetry, **not verified presented FPS or
input latency**. Latest GPU samples can repeat and omit Flutter composition.
PSS includes Android/driver accounting; the sampled peak is not an exact loading
high-water mark. Scene hashing warms file I/O before timed loading. Loading excludes
app/engine startup and first screen presentation; the 8 ms difference is not an
embedding startup conclusion. The first useful Android evidence is stronger now,
but cross-platform and public-package feasibility remain separate work.
