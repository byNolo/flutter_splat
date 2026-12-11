# Flutter overlays and viewport memory — December 10, 2026

Flutter controls over the viewer remain a requirement. The non-overlapping
paint-order experiment is a cost-isolation control, not a substitute for overlay
support. Architecture comparisons should use the overlay-enabled case.

## Actual overlapping controls

A real translucent Flutter button is painted above the native viewer in a Stack.
It remains visible over the rendered splats. In a separate interaction check,
three device taps reached the native camera controller and added 0.6 radians to
the scripted yaw. The Flutter label updated to `Look 3`; the scene and native
camera logs were inspected. This also passed on HCPP.

At 960 × 640 physical pixels, two classic-hybrid comparisons in opposite order
gave:

| Layout | Mean route process PSS, MiB | Graphics snapshot, MiB | Bitmap objects |
| --- | ---: | ---: | ---: |
| Whole Flutter UI first, no overlap | 617.1–623.5 | 427.6–432.6 | 1 |
| Same layout with overlapping Flutter button | 797.9–801.4 | 601.9–607.4 | 2 |

The overlap restores the second full-window image layer. In the two pairs this
adds **174–175 MiB graphics** and approximately **178–181 MiB process PSS**.
One small translucent control is sufficient in this particular composition path;
its graphics cost is not proportional to the button's own area. Its bitmap-object
allocation is only an indicator of the layer, not the size of all associated
queues, targets, or driver allocations.

The earlier approximately 618 MiB no-overlap result therefore cannot represent
the required overlaid viewer. It demonstrated an avoidable layer in that layout,
but it is not justification for restricting application overlays.

## Viewport resolution

The same scene, camera route, 3:2 aspect ratio, render scale 1, SH 0, and 661,466
loaded splats were used in both hosts. Only the **viewer** dimensions changed.
The physical 1080 × 2340 display and Flutter window were unchanged.

| Viewer, physical pixels | Relative pixel area | Native graphics, MiB | Classic hybrid + overlay graphics, MiB |
| --- | ---: | ---: | ---: |
| 480 × 320 | 25% | 248.3 | 598.3 |
| 720 × 480 | 56.25% | 244.9 | 600.2 |
| 960 × 640 | 100% | 246.8 | 601.9–607.4 |

Four times as many viewer pixels changed the overlaid host's graphics allocation
by only approximately **4–9 MiB**. Fixed scene/renderer allocations and full-window
Flutter layers dominate here. Both Flutter image objects remained the same
reported size (20,249 KiB together) at all three viewer sizes. Native results are
not strictly monotonic; queue/driver allocation state is larger than the small
resolution effect. These samples do not establish an exact bytes-per-pixel model.

Lowering viewer resolution may still change GPU work. This investigation does
not establish frame-time scaling: SDK GPU values are sampled latest queries,
clock/cache state was not controlled, and some 720-pixel runs had slower queries
than the 960-pixel runs. Nor does this test vary display/window resolution or the
SDK's independent render-scale setting.

## HCPP with overlapping controls

One exploratory HCPP run at 960 × 640 with the same button used **724.8 MiB mean
process PSS** and **532.1 MiB graphics**. The engine reported HCPP active; the
image was checked and a separate three-tap native-camera test passed. This is
about 70–75 MiB less graphics than classic hybrid with the overlay. It did not
require removing the control.

This is one short measurement, not a platform-wide selection. HCPP is an
experimental app-level engine configuration with Android/API/backend requirements;
iOS, scrolling/clipping, complex overlay arrangements, lifecycle stress, and
sustained presentation behavior have not been qualified here.

## Native texture investigation

The [source/API assessment](../../native-texture-assessment.md) describes a
SurfaceProducer-backed Android Texture candidate. It can avoid platform-view
Flutter image layers while retaining normal Flutter overlays, but its own queues,
Flutter rendering, and scene memory remain. The pinned SDK hides its Android
surface controller behind Kotlin-internal classes, and its Metal renderer has no
external GPU render-target API. A supported adapter boundary is needed, especially
on iOS. No texture implementation or texture memory result is claimed by this test.

## Protocol, evidence, and limits

- Physical S24 FE SM-S721W, Android 17/API 37, Samsung Xclipse 940 Vulkan 1.3.304.
- Flutter 3.47.7 release, SplatKit 0.1.0-beta.4. Both apps use the same shared
  renderer/camera runner and verified local fixture as the original comparison.
- Ten fresh-process measured routes, each **30 seconds** after a two-second
  warm-up. The 60-second yaw period is unchanged, so each timed route is half a
  turn. These are short memory checks, not the full performance qualification.
- Order: clear 960 A, overlay 960 A, native 960, overlay 480, native 480, overlay
  720, native 720, overlay 960 B, clear 960 B, HCPP overlay 960.
- No taps in measured runs; all report `manual_look_events: 0`. Classic and HCPP
  functional checks are separate reports with three commands each.
- Process PSS is sampled at 1 Hz. Android memory breakdowns are captured about
  10 and 20–22 seconds after launch. Table graphics values use the later snapshot;
  the two snapshots agree within each run. These are not exact loading peaks or
  a direct measure of exclusive resident GPU RAM.
- Reported thermal status stayed 0; battery temperatures were 30.8–33.1°C in the
  measured sequence. USB connection and device power/driver state apply.
- Viewport width/height, scene hash, settings, loaded splat/SH counts, completion,
  duration, and absence of manual input were validated in all ten reports.
- Scene binaries and screenshots stay outside Git because the fixture is provisional.

`summary.json` contains the derived metrics. Each named JSON is an unmodified app
report; `*-memory-10.txt` / `*-memory-22.txt` retain the Android category breakdowns,
and `*-log.txt` records the selected renderer and startup. The functional reports
are `overlay-functional.json` and `hcpp-overlay-functional.json`.

APK SHA256 values:

- Flutter: `1464772c4ce72f6764cc89e160b01b9a39c05873f3538a4c810669928150821e`
- Native: `5e968bdc5fbdabeae36e9e9339b2b86b5a58a88ccabadfb84ffe1fa9fc03b54f`

## Reproduce individual cases

```powershell
# Clear versus overlaid, same size; repeat in the opposite order as well.
./feasibility/scripts/run-android.ps1 -Mode Flutter -FlutterUiFirst -DurationSeconds 30
./feasibility/scripts/run-android.ps1 -Mode Flutter -FlutterUiFirst -Overlay -DurationSeconds 30

# Repeat both hosts at 480x320, 720x480, and 960x640.
./feasibility/scripts/run-android.ps1 -Mode Flutter -FlutterUiFirst -Overlay -ViewportWidth 480 -ViewportHeight 320 -DurationSeconds 30
./feasibility/scripts/run-android.ps1 -Mode Native -ViewportWidth 480 -ViewportHeight 320 -DurationSeconds 30

./feasibility/scripts/run-android.ps1 -Mode Flutter -Hcpp -FlutterUiFirst -Overlay -DurationSeconds 30
# While a run is active, capture its memory breakdown with:
adb shell dumpsys meminfo dev.bynolo.splat_flutter_host
```

Use `-SkipBuild` for an unchanged APK. Capture functional taps only in a separate
run, after the scene is ready; a cold launch can take longer than a fixed delay.
