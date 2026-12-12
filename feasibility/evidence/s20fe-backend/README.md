# S20 FE backend investigation — December 11, 2026

**The OpenGLES fallback is deliberate. Disabling Impeller did not remove the
texture-path slowdown.** An additional existing platform-view control performed
much closer to the native reference while Flutter still used OpenGLES, although
its actual surface was one pixel shorter than requested. This points toward the
texture output/composition path for further investigation; it does not isolate
the cost of a specific fence, buffer operation or graphics API.

The [five-minute baseline](../s20fe-residence-five-minute/README.md), its reports,
and the tested APK remain unchanged. No application, renderer or Flutter-engine
source changes were made. This investigation stops after a 15-second smoke and
three 120-second diagnostic runs.

## Why Flutter chose OpenGLES

The installed Flutter framework revision is
`abaf9c523780a608bd46686fd5e53740a07077f8` (3.47.7). Its pinned
[driver policy](https://github.com/flutter/flutter/blob/abaf9c523780a608bd46686fd5e53740a07077f8/engine/src/flutter/impeller/renderer/backend/vulkan/driver_info_vk.cc#L391)
routes Adreno 650 and older GPUs away from Impeller Vulkan, citing driver
workarounds. The
[context initialization](https://github.com/flutter/flutter/blob/abaf9c523780a608bd46686fd5e53740a07077f8/engine/src/flutter/shell/platform/android/android_context_vk_impeller.cc#L62)
prints its Vulkan startup message before applying that check, explaining why
both Vulkan and OpenGLES messages appear in the same startup log. They do not
mean the final Flutter renderer uses both backends concurrently.

SplatKit's separate Vulkan renderer continues to work on this hardware. Flutter
applies its own renderer-specific driver policy. No engine patch or driver-policy
bypass was attempted. The pinned
[rendering selector](https://github.com/flutter/flutter/blob/abaf9c523780a608bd46686fd5e53740a07077f8/engine/src/flutter/shell/platform/android/flutter_main.cc#L267)
also restricts explicit Impeller backend selection to debug/profile builds.
There is no accepted stock-release Vulkan control in this investigation.

The available same-APK control is the `enable-impeller=false` launch extra,
which selects Skia OpenGLES. The retained engine log confirms the opt-out and
warns that it is deprecated. This is a diagnostic control, not a proposed
production setting or long-term integration dependency.

## Device results

All three runs used the same release APK, local Residence file, 1,000,000 splats,
SH 0, native 116-second route, 65° FOV, render scale 1 and 60 fps cap. Each ran for
120 seconds: one full loop plus four seconds. Flutter overlays stayed enabled;
there were no camera commands, recordings or screenshots during measurement.

| Control | Actual pixels | Mean SDK FPS | Mean latest GPU query, ms | Mean PSS, MiB |
| --- | --- | ---: | ---: | ---: |
| Impeller OpenGLES + texture | 960 × 640 | 28.00 | 26.28 | 224.07 |
| Skia OpenGLES + texture | 960 × 640 | 26.30 | 28.37 | 217.94 |
| Impeller OpenGLES + platform view, qualified | 960 × 639 | 46.91 | 20.14 | 228.46 |

The two texture controls both identify `ImageReaderSurfaceProducer`, one surface
attachment, zero cleanups and one scene load. Their case definitions and actual
dimensions match. Changing Flutter's renderer while retaining that producer did
not restore native-like throughput. The small Impeller/Skia difference is not a
general performance ranking from a single fixed-order pair.

The platform-view control uses the original hybrid composition path with the
same OpenGLES fallback and overlapping control. Its final report confirms the
startup log's **960 × 639** surface against a **960 × 640** request. It is therefore
**not accepted as an exact matched-resolution benchmark**. Its approximately
47 SDK FPS is a directional observation, not a measured causal saving from
changing output paths. Correct the sizing discrepancy before a formal A/B test.

The original native five-minute mean was 48.85 SDK FPS. That run has a different
duration and starting conditions; it is context, not a new matched native control.
The pattern suggests that OpenGLES alone is insufficient to explain the entire
gap. It leaves texture handoff, synchronization, target/buffer configuration and
composition as possible contributors. No component was individually timed.

Below-30 SDK snapshots were 81/116 for Impeller texture, 94/116 for Skia texture
and 1/118 for the platform view. The latter includes one zero near route startup;
it remains in the mean and count. The two texture controls contain no zero
snapshots. Full ranges and telemetry are in [summary.json](summary.json).

## Conditions and limits

- Samsung SM-G781W / Adreno 650, Android 13 / API 33; SplatKit 0.1.0-beta.4.
- Every run completed, loaded once and recorded zero manual camera commands.
  Running samples retained 1,000,000 splats / SH 0. Thermal status stayed 0.
- First → last running battery temperatures: Impeller texture 25.7 → 26.4°C;
  Skia texture 25.9 → 26.3°C; platform view 25.9 → 27.7°C. Cooldowns and starting
  conditions are retained. Temperatures are lower than the five-minute baseline.
- The user confirmed the moving Skia scene was upright with the Look 0 overlay
  visible. No overlay tap was performed during these timed controls. The normal
  path had already been visually qualified in the baseline work.
- The initial attempted smoke ran behind the lock screen during source review.
  Its stale prior report was rejected by run ID. It contributes no measurement.
  The successful batch began after unlocking and kept USB stay-awake enabled.
- USB remained connected. Stay-awake was restored to its original value 0, and
  the app was stopped. No brightness or power-profile setting was changed.
- Fixed run order, single runs, sampled SDK timing, uncontrolled ambient
  conditions and clocks prevent strong causal attribution. SDK FPS is not
  verified presented FPS; GPU queries omit a complete Flutter composition cost.
  PSS is sampled accounting, not exact allocation ownership or peak memory.

The bounded outcome is to preserve the normal backend and existing baselines.
The next useful investigation, if needed, is the texture output/interop path,
with exact viewport matching. No engine patch, quality reduction, replacement
renderer, package API or device-specific production selection was introduced.

## Reproduction and evidence

Use the existing APK and already prepared app-local Residence file. Launch a
fresh process with a unique run ID; use `true` for the normal Impeller control
and `false` for the Skia control:

```powershell
adb shell am start -S -n dev.bynolo.splat_flutter_host/.MainActivity --ez autorun true --ez texture true --ez overlay true --es benchmark_case residence --ei viewport_width 960 --ei viewport_height 640 --ei duration_seconds 120 --es run_id UNIQUE_RUN_ID --ez enable-impeller false
```

Collect only `result.json` with the matching run ID and completed status from
the app's external `files/results/` directory. Cool to comparable starting
conditions between controls. The platform-view observation used the existing
launcher, without `-Texture`:

```powershell
./feasibility/scripts/run-android.ps1 -Mode Flutter -Case Residence -Overlay -SkipBuild -DurationSeconds 120
```

Raw reports, focused process logs, cooldowns and the visual confirmation are
retained here. [environment.json](environment.json) records the APK hash, order,
flags and qualifications; `flutter-source-hashes.json` identifies inspected
engine files. `baseline-evidence-hashes.json` records the existing five-minute
evidence hashes, verified unchanged after this investigation. The one-off batch
stays in ignored local results; no new benchmarking framework was added.
