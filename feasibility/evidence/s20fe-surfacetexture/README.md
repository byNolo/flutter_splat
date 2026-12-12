# Final S20 FE experiment: SurfaceTexture — December 11, 2026

**The opt-in SurfaceTexture adapter restored most native rendering throughput on
this S20 FE while retaining Flutter overlays and lower observed process memory.**
It avoids the ImageReader consumer path using supported Flutter APIs. This closes
the focused S20 FE investigation for now. Textures remain the preferred integration
architecture, platform views remain a compatibility candidate, and no automatic
backend selection or package API was introduced. The next priority is iOS.

## Matched, untraced results

All four accepted release runs used the same Residence SPZ, 1,000,000 splats,
SH 0, 116-second route, render scale 1, 65° vertical FOV and 60 fps cap. Each ran
for **120 seconds**, one complete route loop plus four seconds. Every Flutter run
kept the overlapping control enabled and untouched. Recording and screenshots
were off during measurement.

| Measurement | Native | ImageReader texture | SurfaceTexture texture | Platform view |
| --- | ---: | ---: | ---: | ---: |
| Mean SDK FPS snapshot | 48.82 | 25.03 | 45.67 | 46.60 |
| Mean latest GPU query, ms | 20.17 | 28.60 | 20.09 | 20.26 |
| Mean process PSS, MiB | 162.01 | 239.45 | 215.83 | 231.35 |
| Sampled all-phase peak PSS, MiB | 254.06 | 351.38 | 338.78 | 348.81 |
| End-state reported Graphics, MiB | 40.09 | 88.40 | 77.11 | 80.07 |
| Load → first completed GPU frame, ms | 610 | 606 | 549 | 659 |
| First running battery temperature, °C | 27.1 | 27.1 | 27.2 | 27.3 |
| Last running battery temperature, °C | 27.9 | 27.2 | 28.3 | 28.4 |
| Maximum thermal status | 0 | 0 | 0 | 0 |

SurfaceTexture's mean SDK throughput was about **82% higher than ImageReader**,
and about **6.5% below native**. Observed mean PSS was **23.62 MiB below
ImageReader** and **15.52 MiB below the platform view**. Peak and Graphics
accounting were also lower, though the Graphics difference against the platform
view was only about 3 MiB. This is one fixed-order batch, not a statistical
memory-saving guarantee or a general performance ranking across devices.

The native, ImageReader and platform-view runs each retained one zero FPS
snapshot near route startup. SurfaceTexture had none. Below-30 counts were
2, 102, 3 and 1 respectively; SurfaceTexture's minimum was 29.52. Zeros remain in
the averages. SDK snapshots do not establish a sustained presented 30 fps
baseline. The S20 FE remains exploratory, not a first-release acceptance gate.

All reports completed, loaded once, retained 1,000,000 splats / SH 0 in running
samples, and recorded zero manual camera commands. Existing `compare.mjs` guards
accepted native against each Flutter report with matching case definitions and
actual render dimensions. See `compare-*.json` and [performance-summary.json](performance-summary.json).

### Viewport correction

Every new run rendered a **960 × 640 physical buffer**, verified by both report
fields and SplatKit swapchain logs before accepting comparisons. The original
platform view's widget bounds round to 960 × 639 on this phone. The harness now
uses Android's supported
[`SurfaceHolder.setFixedSize`](https://developer.android.com/reference/android/view/SurfaceHolder#setFixedSize(int,%20int))
to give that view an explicit 960 × 640 rendering buffer. Buffer dimensions and
layout bounds are reported separately; the buffer is scaled to the view bounds.
The comparison therefore matches rendering resolution without concealing the
remaining widget-layout rounding. This is not a responsive package-widget API.

The earlier 960 × 639 observations remain unchanged in their original evidence.
New matched measurements use the corrected buffer size, rather than retroactively
accepting the earlier mismatch.

## Frame handoff and synchronization

Separate **20-second stock Perfetto captures** began about seven seconds into
fresh 40-second diagnostic runs. These all rendered 960 × 640 and retained
overlays and the normal Flutter OpenGLES fallback. Their FPS/memory are not used
as performance baselines because tracing adds overhead.

| Diagnostic observation | ImageReader | SurfaceTexture | Platform view |
| --- | ---: | ---: | ---: |
| Main-thread `waitForever` spans | 431 | 0 observed | 80 |
| Main-thread aggregate wait, ms | 14,389.58 | 0 observed | 538.06 |
| Mean SplatKit `QueuePresentKHR`, ms | 18.881 | 9.308 | 9.944 |
| Returned swapchain images | 10 | 4 | 4 |

Main-thread trace coverage was present for every case, including 4,773 main-thread
slices for SurfaceTexture. Its missing wait spans are not an empty app trace.
The normal ImageReader signature reproduced the
[earlier handoff diagnosis](../s20fe-sync/README.md), while the alternative consumer
removed the observed long main-thread wait pattern and reduced presentation
backpressure. This supports the ImageReader handoff as a material contributor
on this device. It does not isolate every driver operation or prove that all
GPU-side waits disappeared.

**Trace-quality qualification:** the processor dropped 3 negative-timestamp
events in ImageReader, 3 in SurfaceTexture and 18 in the platform capture. No
other nonzero loss/overrun statistic was reported. Their origin was not resolved
in this bounded experiment. Keep these captures as qualified diagnostics, not
loss-free timing or presented-frame evidence. This does not affect the separate
untraced results above. SQL, quality output and app-specific aggregates are retained.

The SurfaceTexture report also records **5,431 consumption callbacks** across its
untraced run. These are Flutter texture-consumption notifications, including
startup/warmup, not a unique-frame or presentation counter.

## Adapter and functional checks

The new adapter uses public
[`TextureRegistry.createSurfaceTexture()`](https://api.flutter.dev/javadoc/io/flutter/view/TextureRegistry.html#createSurfaceTexture())
and `SurfaceTextureEntry` APIs, Android `Surface`, buffer sizing and the supported
frame-consumed listener. Flutter retains ownership of GL texture consumption,
transforms and synchronization. The adapter does not call `updateTexImage`,
alter fences, force a Flutter backend or read pixels through CPU memory.

Native rendering still uses the existing pinned SplatKit RenderThread bridge.
That bridge remains SDK-internal, as in the original experiment; resolving the
supported SplatKit integration boundary is still required before packaging.
Flutter's engine and SplatKit's native library are **byte-identical** to the
preserved APK. No shader, JNI, native renderer or Flutter source was changed.

The existing layout harness passed these checks on the physical S20 FE:

- Upright image and visible overlapping Look/Forward controls, visually inspected
  from a separate functional screenshot kept in ignored local results.
- Look, forward movement and a viewer drag changed the native camera.
- Resize from 809 × 1280 to 404 × 640 and back, retaining the texture ID and one
  loaded scene; SDK logs confirmed the new buffer extents.
- Embedded layout, activation and overlapping Look control; then dedicated layout.
- Home/background, requested BACKGROUND trim and resume preserved the exact pose,
  texture ID and one load. Consumption callbacks advanced from 632 to 680.
- Three remove/recreate cycles, followed by final removal: four creates and four
  disposals, one load per recreated session, matching native attach/cleanup logs.

Removed-state Graphics returned to **61,880 KiB** after every removal. PSS after
the first, second, third and final removal was 150,460, 149,933, 146,815 and
145,220 KiB. No accumulating removed-state footprint is evident in these cycles;
this is not exhaustive leak proof. Loaded functional buffers differed from the
timed benchmark size, so those memory snapshots are lifecycle evidence only.
Loading cancellation, process death and other devices/backends were not qualified.

## Conditions, preservation and reproduction

The accepted run order was native → ImageReader → SurfaceTexture → platform view,
with fresh processes and cooldowns. USB stayed connected, charging at 100% during
the functional check. Brightness, ambient conditions, clocks and background
services were not locked. Thermal status is not a GPU-clock measurement.

An initial completed native run started colder (24.6°C) and is retained as
`cold-reference-native.json`, excluded from the matched table. Cooling was stopped
between runs when that cold target proved slow to reproduce with the screen
awake; native was rerun once in a reproducible band. The raw ImageReader cooldown
log includes both the abandoned cold-target wait and accepted cooldown. No timed
run was interrupted by that correction.

PSS/Graphics are Android accounting, not exact allocation ownership. Peaks are
sampled, not exact high-water marks. Scene hashing warms file I/O, and loading
excludes app/engine startup. The old five-minute references use older APKs and
different conditions; they remain historical references rather than a causal
before/after test. All prior evidence hashes were checked unchanged.

Reproduce with the same prepared scene and comparable starting conditions:

```powershell
./feasibility/scripts/run-android.ps1 -Mode Native -Case Residence -DurationSeconds 120
./feasibility/scripts/run-android.ps1 -Mode Flutter -Case Residence -Texture -Overlay -DurationSeconds 120
./feasibility/scripts/run-android.ps1 -Mode Flutter -Case Residence -Texture -TextureBackend SurfaceTexture -Overlay -DurationSeconds 120
./feasibility/scripts/run-android.ps1 -Mode Flutter -Case Residence -Overlay -DurationSeconds 120
```

Use the same explicit `-TextureBackend SurfaceTexture` with `-LayoutChecks` for
functional checks. ImageReader remains the existing texture default; the
SurfaceTexture experiment is manually selected and qualified only on this GLES
device. No automatic backend or compatibility-fallback policy was added.

Reports, focused logs, memory snapshots, functional event history, comparison
outputs, SQL and capture configuration are retained here. [environment.json](environment.json)
records source/build provenance, conditions and raw trace hashes; `engine-binary-hashes.json`
and `preserved-evidence-hashes.json` establish preservation. Raw system traces,
screenshots, scene files, APKs and one-off batch scripts remain ignored locally.
The prior Flutter APK is preserved at `feasibility/.cache/s20fe-surfacetexture-before.apk`.

Both release builds and Flutter analysis passed. USB stay-awake was restored to
its original value 0, both benchmark apps were stopped, and task-owned device
captures were removed. This ends S20 FE investigation for now. Prioritize iOS
route/lifecycle qualification and preparing the automated physical-iPhone test,
using the existing working iOS harness.
