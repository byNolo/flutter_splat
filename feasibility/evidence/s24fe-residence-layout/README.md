# Residence Flutter layouts and lifecycle — December 11, 2026

The release Flutter texture host passed the focused functional checks below on
the physical Galaxy S24 FE (SM-S721W, Android 17 / API 37), using the existing
prepared Residence scene: 1,000,000 splats, SH 0, with Flutter overlays preserved.
This checks integration feasibility, not sustained performance or a package API.
The [five-minute baseline](../s24fe-residence-five-minute/README.md) remains separate.

## Layouts and gestures

| Check | Observed result |
| --- | --- |
| Dedicated viewer | Flutter Look/Forward controls and viewer drags change the native camera. |
| Embedded viewer | A 260 dp viewer inside a scrolling Flutter page renders with rounded clipping and overlapping controls. |
| Scroll first | Swiping within the inactive viewer scrolls the page 85.33 dp without changing the camera. |
| Activate to explore | A vertical viewer swipe changes pitch and leaves page scroll at 0. |
| Outside an active viewer | Swiping application content scrolls the page 58.67 dp without changing the camera. |
| Overlapping control | Look changes the native camera while exploration is active. |
| Done exploring | A subsequent viewer swipe scrolls the page again, without camera input. |
| Resize and switch layouts | Same texture registration and loaded scene; no extra decode. Dedicated 760 × 1280, embedded 960 × 709 physical render pixels, plus half-size resize/restore. |

The first attempt exposed a real gesture conflict: an ordinary pan recognizer
lost vertical drags to the ancestor scroll view even after activation. The
retained [failed pilot](gesture-before-fix.json) records page scrolling instead of
camera movement. The diagnostic widget now claims pointer streams eagerly only
inside an activated viewer; Flutter overlay buttons remain above that region.
The sequence above passed after the fix. Page scrolling is not disabled globally.

## Lifecycle and resources

Home → background, a requested Android BACKGROUND trim, and foreground return
preserved the exact camera pose, texture ID 0 and one loaded scene. The producer
reattached its surface (attachment count 6 → 7) without decoding again. The paused
snapshot reports `resumed=false`. This does not simulate process death or prove
that Android honored a particular memory-reclamation request.

The first rotation attempt did not rotate: the benchmark activity was explicitly
portrait-only. A functional-mode-only orientation override enabled the actual
portrait → landscape → portrait check. It passed at **760 × 1280 → 960 × 232 →
760 × 1280**, with the same texture/world, one scene load, upright images and a
working overlapping Look control in landscape. Timed benchmarks stay portrait.

Three remove/recreate cycles passed, followed by final removal. Each recreation
allocated a new texture ID (1, 2, 3) and loaded the scene once. Removal cleared the
native session and left Flutter controls usable. Release logs show matching
attachment/cleanup counts for all four released sessions.

| Settled snapshot | Process PSS, KiB | Reported Graphics, KiB |
| --- | ---: | ---: |
| Loaded before removal | 526,148 | 421,269 |
| First removal | 251,380 | 150,237 |
| Second removal | 246,519 | 150,237 |
| Third removal | 247,314 | 150,237 |
| Final removal after third recreation | 247,392 | 150,237 |

Graphics accounting returned to the same level after every removal, dropping
264.68 MiB from the loaded state. The removed-state PSS did not accumulate across
these cycles. These are Android accounting snapshots after a short settle, not
exact GPU allocation measurements or proof of leak freedom. The first loaded
snapshot follows background trimming; the later recreated loaded PSS is therefore
not a matched memory comparison.

## Reproduction and retained evidence

```powershell
./feasibility/scripts/run-android.ps1 -Mode Flutter -Case Residence -Texture -Overlay -LayoutChecks
```

The opt-in screen reuses the existing host, native runner and texture adapter.
It holds a static starting camera so gesture/lifecycle checks can compare poses;
it does not run or overwrite a timed benchmark report. Use Snapshot to record
state in the app's external `files/results/layout-checks.json`. The launcher
returns after opening this screen. Scene files remain local and excluded from Git.

- [layout-checks.json](layout-checks.json): unmodified successful gesture,
  background/resume and disposal event history. Its no-op initial rotation
  snapshots are not accepted as rotation evidence.
- [stage-summary.json](stage-summary.json): named checkpoints extracted from that
  history; pose, gesture counters, scroll offset, load and texture diagnostics.
- [rotation-checks.json](rotation-checks.json): separate actual rotation run on
  the final APK, also verifying the new launcher option.
- [timed-smoke.json](timed-smoke.json): the ordinary ten-second Residence route
  completed on the final APK at 960 × 640, with one load and zero manual camera
  commands. This protects the existing timed path; it is not a new performance
  baseline or a full route-loop check.
- `lifecycle-log.txt`, `rotation-log.txt`: focused application/texture release
  logs. No Flutter exceptions, native failures or GPU failure events were found
  in the captured process logs. Release-mode logs alone cannot prove layout fit;
  local screenshots were also inspected.
- `meminfo-*.txt`: raw Android memory accounting, including the unmatched
  recreated loaded snapshot.
- [environment.json](environment.json): distinct failed-pilot, successful
  gesture/disposal and final rotation/smoke APK hashes, plus final source hashes.

Release builds and Flutter analysis passed. Screenshots stay in ignored local
results. Temporary USB stay-awake and orientation settings were restored after
testing. No rendering engine, shader or JNI changes were needed; the adapter
still uses the experimental SDK-internal bridge.

This covers one Android device and ordinary in-process lifecycle transitions.
iOS, process-death restoration, cancellation during loading, accessibility,
extreme widget sizes and exhaustive memory-leak testing remain unqualified.
Explicit removal in this diagnostic screen is not yet a reusable widget lifecycle
contract. No package API or benchmark framework was introduced.
