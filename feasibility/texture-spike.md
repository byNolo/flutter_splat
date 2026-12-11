# Bounded Android texture spike

The spike adds an opt-in SurfaceProducer output to the existing Android harness.
The platform-view output remains the default and its SDK configuration is
unchanged. Both outputs use the same SplatRun file verification, camera route,
settings, loading milestones, memory samples, and report format.

## Scope and SDK seam

`TextureSplatOutput.kt` is the only bridge to SplatKit's Kotlin-internal
`RenderThread`, pinned to Maven `0.1.0-beta.4`. The bridge suppresses internal
visibility checks **for this experiment only**. No SplatKit C++ renderer, JNI
binary, shaders, decoding, sorting, or native frame pacing have been changed.
A maintained package needs a supported external-surface facade in the SDK;
successful compilation does not turn this internal API into a supported contract.

Flutter creates an ImageReader-backed SurfaceProducer. The adapter hands its
Surface to the existing renderer thread and presents the texture ID through a
normal Flutter Texture widget. The existing translucent Flutter look button is
painted above it. No frame capture, CPU pixel conversion, or per-frame Dart
transfer is introduced by the adapter.

The output seam in `android_common/SplatOutput.kt` exists solely to reuse the
measurement runner. It is not a proposed package API. The original SurfaceView
configuration was checked against the saved baseline and is unchanged.

## Reproduce

The phone must be unlocked and the app visible. The launcher detects a locked
phone rather than accepting a background run as a rendering measurement.

```powershell
# Working baseline, with real Flutter controls over the splats.
./feasibility/scripts/run-android.ps1 -Mode Flutter -FlutterUiFirst -Overlay -DurationSeconds 60

# Same fixture/settings/controls, SurfaceProducer output.
./feasibility/scripts/run-android.ps1 -Mode Flutter -Texture -FlutterUiFirst -Overlay -DurationSeconds 60
```

Repeat in reverse order after checking that the texture displays the scene
upright and with the expected image quality. Use `-SkipBuild` for an unchanged
APK. HCPP and texture mode are mutually exclusive comparison paths.

Reports identify `flutter-release-texture-overlay`, the producer implementation,
surface attachment/cleanup counts, and scene-load request count. Completed GPU
frames still do not establish actual display frame pacing or input latency.

## Functional and lifecycle checks

Keep interactions separate from timed comparisons. Launching with the additional
extra `--ez texture_checks true` exposes Resize and Dispose texture controls.
During a functional run, resize down and back to the original size before its
report finishes. Resize should replace the surface without a second scene load.
After a completed short run, background/foreground should obtain a current
surface and render again; the completed route itself does not restart.
`SPLAT_TEXTURE` logs surface generations, sizes, load count, and release.

The cleanup order is stop rendering, detach the native window synchronously,
then release the producer and engine. Flutter's surface-available/cleanup
callbacks are forwarded to that same seam. These paths require device validation.

Stop and reassess if the renderer cannot use the SurfaceProducer target without
substantial native changes. Memory reduction alone is not sufficient if overlays,
image correctness, loading, or lifecycle safety regress.

## Current validation

- Flutter analysis, the Flutter release build, and native release build passed.
- Launcher syntax and texture-option guards are checked separately.
- First device attempt was invalid: Android keyguard was showing, the app window
  was stopped, and rendering never resumed. Its first-frame timeout is not a
  texture compatibility or performance result.
- Physical image and overlapping controls passed; three taps reached native camera
  control. Resize down/back retained one scene load.
- Background/trim/foreground retained the scene, and explicit disposal released
  resources. These are smoke checks rather than exhaustive lifecycle coverage.
- Two matched one-minute pairs in opposite orders reduced mean process PSS by
  204–209 MiB and graphics accounting by about 210 MiB with overlays preserved.
- [Raw evidence, metrics, and limitations](evidence/s24fe-texture/README.md) are
  retained. No substantial renderer changes were required. A supported SDK facade
  and separate iOS validation remain necessary before architecture commitment.
