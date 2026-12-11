# Residence deterministic route — December 11, 2026

Follow-up: [matched five-minute native / Flutter texture results](../s24fe-residence-five-minute/README.md)
were collected subsequently with overlays enabled and recording off. The
functional-only scope below describes this earlier doorway check.

**Native S24 FE functional validation passed.** One 120-second run completed the
116-second loop and continued into the next cycle. Doorway entries and exits
were visually checked using a device screen recording. Sustained comparisons
and physical Flutter validation of this route have not been run.

## Fixed route

The shared runner reads [residence-route.json](../../android_common/src/main/assets/residence-route.json).
The same case is selectable in the standalone native, Flutter platform-view and
Flutter texture hosts. Apartment remains the default and its original case is
unchanged. Only JSON settings are bundled; apps still load the local SPZ file.

The camera remains at Y=1.5 with pitch zero:

| Route time, seconds | Movement / view |
| --- | --- |
| 0–5 | Start in living area; turn toward passage. |
| 5–15 | Move from (5, -3) to passage entrance (8, -4.7), in X/Z. |
| 15–33 | Align and move along corridor to (12.5, -4.7); turn toward north bedroom. |
| 33–39 | Cross north doorway to (13.4, -3.5). |
| 39–48 | Look into bedroom, then turn toward its exit. |
| 48–54 | Return through north doorway to corridor. |
| 54–58 | Turn toward south bedroom. |
| 58–66 | Cross south doorway to (13.2, -7.2). |
| 66–75 | Look into bedroom, then turn toward its exit. |
| 75–83 | Return through south doorway to corridor. |
| 83–111 | Align, return along corridor, then enter living area. |
| 111–116 | Restore starting yaw and hold; repeat without a pose jump. |

Positions interpolate along straight segments with smoothstep easing, stopping
at each anchor. Yaw takes the shortest angular arc; stationary anchors separate
turns from crossings. No spline rounds a corner through a wall. One native
Choreographer clock drives the route, independently of Dart frame timing.
Camera poses requested by the runner are recorded with the existing 1 Hz samples;
these are not measured GPU/display camera timestamps. Static inspection overrides
still take precedence and are marked separately from route comparisons.

## Device observations

[native-functional.json](native-functional.json) is the unmodified app report:
SM-S721W, SplatKit 0.1.0-beta.4, 960 × 640 physical pixels, render scale 1, SH 0,
no LOD, 60 fps cap, same verified one-million-splat Residence bytes.

- Status complete; one scene-load request; zero manual look commands.
- All 119 running samples retained 1,000,000 loaded splats and SH 0.
- The recording shows both bedroom entrances and exits through the open doorways,
  corridor travel and the return to the living area. No visible wall cut-through,
  teleport, loading interruption or loss of recognizable scene coverage was found
  in the reviewed crossings. Fine wall/detail softness remains as documented in
  the scene qualification.
- A whole-route overview and 0.5-second sampled images across both bedroom
  crossings in both directions were inspected. This is a bounded visual check,
  not collision clearance or a frame-by-frame display-pacing analysis.
- Samples at 114.474, 115.487, 116.503 and 117.519 seconds have the same starting
  position (5, 1.5, -3) and yaw 1.57. Recorded images also show a continuous loop
  boundary, followed by the next cycle's initial turn.

Screen recording was enabled, so **do not use this run's FPS, GPU or memory
samples as the sustained performance baseline**. SDK FPS and recording frame
counts do not establish displayed FPS. The renderer pauses after the requested
run completes; black frames after completion are outside the route check.

Video and review images remain in ignored `feasibility/results/residence-route/`.
Video SHA256: `d9b32b7fea0b279fde9cb6ddb99b36ffd3b87a7fc5f95ac38118f2f8fd6f4024`.
Native APK SHA256: `4118a0ae85fb02cb7285a89ee9a7e0c4fcd99bb8c3e22ce36e03a81a737047a1`.

## Reproduce

Prepare the [licensed Residence SPZ](../residence-preparation/README.md), then:

```powershell
./feasibility/scripts/run-android.ps1 -Mode Native -Case Residence -DurationSeconds 120
```

`-SkipBuild` is appropriate only after building the current host. The launcher
checks the scene hash before installation and validates the selected case ID/hash
in the report, so an older APK cannot silently run Apartment instead.
Omitting `-Case` retains the Apartment turn. Residence cycles repeat every 116
seconds regardless of the requested run duration.

Future Flutter route runs use the same `-Case Residence` with `-Texture -Overlay`
or the retained platform-view output. They are not part of this functional pass.

Native release build and Flutter release Kotlin compilation passed. Launcher
syntax, closed-loop timing/height constraints, unchanged Apartment case, and the
existing comparison script's retained pair passed checks. A post-run physical
Apartment smoke attempt was rejected by the existing locked-phone guard; no
result from that attempt is accepted. Both benchmark apps were stopped afterward.

Scene credit: “Residence | A Place That Never Existed” by Mike Gezin / Gezin
Studio, https://superspl.at/scene/79758e9e, CC BY 4.0,
https://creativecommons.org/licenses/by/4.0/. Reduced to one million splats,
SH 0, rotated and converted to SPZ v3 for flutter_splat.
