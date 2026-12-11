# S24 FE memory investigation — December 10, 2026

The additional memory is predominantly Android-reported graphics allocation in
Flutter's rendering/composition path. A plain native platform view, with no
SplatKit instance or scene, reproduces much of it. This is evidence against
duplicate scene data being the main cause; it is not a per-allocation GPU trace.

The most useful reduction found here is avoiding an unnecessary full-window
overlay in this particular host layout. The public package API and renderer
architecture have not been changed.

Follow-up: the [overlapping-controls tests](../s24fe-overlays/README.md) confirm that
real Flutter controls over the viewer restore the second image layer. The lower
non-overlapping number below is a diagnostic result, not the required overlay-enabled
viewer baseline. Overlay support remains required.

## Controls before scene loading

These are fresh-process `dumpsys meminfo` snapshots approximately six seconds
after launch. The Flutter variants use the same release APK and screen UI.

| Idle host | Total PSS, MiB | Graphics, MiB |
| --- | ---: | ---: |
| Native, empty SplatKit view | 76.8 | 57.5 |
| Flutter UI, no platform view or SplatKit | 248.9 | 150.9 |
| Flutter UI + plain native placeholder, classic hybrid | 476.7 | 369.9 |
| Flutter UI + empty SplatKit view, classic hybrid | 524.9 | 412.3 |

Adding the plain platform view adds about **228 MiB PSS**, of which about
219 MiB is in the graphics category. Adding the empty SplatKit view adds another
48 MiB PSS. No scene file has been loaded in these controls. These are phase
snapshots, not peak measurements or a claim that every Flutter app has this cost.

## Loaded scene comparisons

All runs use the original verified 661,466-splat scene, SH 0, 960 × 640 physical
pixels, render scale 1, and the same native 60-second yaw route. SplatKit remains
on Vulkan in every variant. Shared renderer and camera code is unchanged.

| Flutter host | Mean route PSS, MiB | Loaded graphics snapshot, MiB |
| --- | ---: | ---: |
| Original classic hybrid, three repeats | 776.2–803.0 | 602.1–602.2 |
| Experimental HCPP, two repeats | 695.9–700.5 | 498.4–513.6 |
| Classic hybrid, whole Flutter UI painted first, two tests | 618.3–646.9 | 427.6–432.6 |
| Impeller disabled, diagnostic only | 511.2 | 311.7 |

HCPP reduced mean PSS by **80–92 MiB** in the alternating sequence
HCPP → original → HCPP → original. GPU-time sample means remained about
10.7–11.0 ms; this investigation does not measure actual display frame pacing.
The same scene was visually checked in the HCPP view.

Classic hybrid composition redirects Flutter UI through full-window image layers,
including an overlay for Flutter content painted after a platform view. See the
[Flutter documentation](https://docs.flutter.dev/platform-integration/android/platform-views).
The Android snapshots show two non-malloced bitmap objects totaling about 20 MiB
in this layout. Their count is an indicator of the image layers, not the total
size of all their queues, render targets, or associated driver allocations.

The Flutter engine log explicitly marks Impeller opt-out as deprecated. Disabling
it is useful to isolate backend-dependent graphics costs; it is not the proposed
package solution. HCPP is experimental, requires Android 34+ and Impeller/Vulkan,
and is an application engine setting. It is not silently enabled by the package.
On the pinned Flutter 3.47.7 SDK, the experiment also uses the matching
`initHybridAndroidView` controller, not just the engine flag.

## Avoiding the unnecessary overlay

The harness's controls do not overlap the native viewer, but painting them and
the app bar after the viewer produced another full-window image layer. Painting
the whole Flutter scaffold first and the native viewer last removed that layer.
The native viewport remains at the same location and size. Memory breakdowns
changed from two bitmap objects / ten Android views to one bitmap / nine views.

The first whole-UI test used 646.9 MiB mean route PSS and a 427.6 MiB graphics
snapshot, versus 776–793 MiB PSS and about 602 MiB graphics in the original
layout. The scene was visually checked. This supports an avoidable composition
allocation, rather than a scene-format or quality change, as the explanation.

The final repeat used the **same APK** for both layouts (`hybrid-final.json` then
`ui-first-2.json`):

| Measurement | Original layout | Whole Flutter UI first | Reduction |
| --- | ---: | ---: | ---: |
| Mean route process PSS, MiB | 803.0 | 618.3 | 184.7 |
| Loaded graphics snapshot, MiB | 602.2 | 432.6 | 169.6 |
| Mean sampled SplatKit GPU time, ms | 10.98 | 10.82 | — |

The graphics saving repeated at approximately 170–175 MiB across the whole-UI
tests. Total PSS also depends on runtime/heap retention, so 184.7 MiB is this
pair's observed reduction, not a universal guarantee. Both routes completed and
their image, viewport, splat counts, SH degree, and settings were checked. The
normal native repeat was 399.5 MiB, leaving about **219 MiB additional process
PSS** in the final optimized host. This investigation has not attributed that
remainder to individual GPU allocations. Backend diagnostics show a substantial
graphics-dependent portion; they do not establish it as irreducible overhead.

`-FlutterUiFirst` retains this as an optional feasibility-host experiment, with
the original layout as the default comparison baseline. Its positioning assumes
this fixed app bar and viewer layout. It is not an implementation for scrolling
viewers or Flutter controls that need to cover the splats. Those remain valid
package requirements; an actual overlapping overlay has a graphics cost.
We did not test combining this option with HCPP and do not assume additive savings.

```powershell
./feasibility/scripts/run-android.ps1 -Mode Flutter -FlutterUiFirst -DurationSeconds 60
```

## Native heap variability

The ordinary native repeat used 399.5 MiB mean route PSS, close to the initial
393–395 MiB result. An earlier native control used 311.8 MiB and took 5,078 ms
to reach its first completed GPU frame instead of 221 ms in the repeat. It had
substantially less retained native-heap memory. Both reports are retained as
`native-1.json` and `native-2.json`; the difference is not explained by scene size
or camera settings. We have not isolated why that allocation retention differed.

This variability, code/font residency, swap, and graphics-driver accounting mean
the original **429 MiB** is an observed difference, not a fixed Flutter overhead.
Use the matched comparisons and category breakdowns, rather than subtracting
an isolated cold native result from every Flutter run. PSS is not exact physical
RAM consumption, and 1 Hz samples are not exact loading peaks.

## Reproduce the isolation

Build/install the Flutter release host using the normal run script. Then stop
both experiment apps before each launch. These intent extras are diagnostic
controls in the feasibility host, not a proposed public API:

```powershell
adb shell am force-stop dev.bynolo.splat_native
adb shell am force-stop dev.bynolo.splat_flutter_host
adb shell am start -S -n dev.bynolo.splat_flutter_host/.MainActivity --es memory_probe flutter-only
# Or: --es memory_probe placeholder / --es memory_probe splat
# After six seconds:
adb shell dumpsys meminfo dev.bynolo.splat_flutter_host
```

For a loaded HCPP repeat:

```powershell
./feasibility/scripts/run-android.ps1 -Mode Flutter -Hcpp -DurationSeconds 60
```

For the backend diagnostic, a fresh launch can include `--ez enable-impeller false`.
All renderer flags require a new process. Do not compare an unchanged foreground
activity after merely delivering new extras.
The launcher now uses `am start -S` to stop/restart the target atomically. A final
validation attempt that delivered extras to an existing idle activity was rejected
by the run-ID guard and rerun; it is not included among the measured reports.

## Evidence identity

JSON files are the unmodified app reports. `*-loaded.txt` and `*-idle*.txt` are
Android memory breakdowns. Targeted startup logs establish renderer/composition
selection. No scene binaries or screenshots are distributed here.

Native APK SHA256:
`e2cc11b2b9bc05f799760eab58522a84ecc8e6b70a23615b135dd92fb31f0974`.

Flutter APK for the idle controls, HCPP/classic repeats, and Skia diagnostic:
`24a6d419714b8901181687b0aefd4a1fea5a1e62951291a6fd3bd70fa3cd0e76`.

An intermediate body-only paint-order attempt (`flutter-first-1.json`, APK
`a7acbe7375d130eeeb0338a50a3dd2420e9b6ebd629b8f4edd2f1a8dbd2ef3be`)
kept both image layers and did not establish a meaningful graphics saving. That
implementation was removed. The subsequent whole-UI experiment is recorded separately.

First whole-UI experiment APK (`ui-first-1.json`):
`91c2086b6ecf1cde182988b604db9c83214f0bd28ca2e7beb9ebeaba4a9fdae8`.

Final paired-layout APK (`hybrid-final.json`, `ui-first-2.json`):
`cba83c41f0603bd41636fde5eccd5543a383575fbbc2efd36aba2ca12f885017`.
The final UI-first layout also fixes the controls column to the full screen width;
the native viewport is unchanged from the first whole-UI test.

`summary.json` derives means and memory categories from all eleven retained
reports, including the native outlier and unsuccessful body-only experiment.
All eleven reports passed checks for completion, matching scene/settings, 60-second
duration, actual 960 × 640 viewport, and 661,466 loaded splats at SH 0. Flutter
analysis, release compilation, and PowerShell option/syntax validation passed.
The benchmark apps were stopped after collection to release their resources.
