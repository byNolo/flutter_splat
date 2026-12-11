# Android texture feasibility spike — December 10, 2026

The SurfaceProducer output worked on the physical S24 FE without changing the
SplatKit native renderer. It preserved the real overlapping Flutter control and
reduced mean process PSS by **204–209 MiB (26–27%)** against the overlaid classic
platform-view baseline. The platform-view output remains available and is still
the default. This establishes a promising Android candidate, not a final package
architecture or cross-platform feasibility pass.

## Matched comparison

Both outputs ran in the **same release APK**, using the same verified local
661,466-splat SPZ, SH 0, render scale 1, 960 × 640 physical viewport, 65° vertical
FOV, and native camera route. The translucent Flutter look button was present in
every measured run and untouched. The sequence was platform → texture → texture
→ platform, each a fresh process with a two-second warm-up and **60-second** route.

| Measurement | Platform A/B | Texture A/B | Texture B/A | Platform B/A |
| --- | ---: | ---: | ---: | ---: |
| Mean route process PSS, MiB | 782.7 | 573.9 | 580.5 | 784.5 |
| Observed sampled peak PSS, MiB | 790.5 | 577.6 | 586.1 | 798.0 |
| Graphics snapshot, MiB | 601.7 | 391.9 | 391.9 | 601.9 |
| Mean latest SDK GPU sample, ms | 10.73 | 9.52 | 9.69 | 10.84 |
| Load request → first completed GPU frame, ms | 374 | 316 | 292 | 369 |

The graphics reduction repeated at approximately **210 MiB**. Android reported
ten views and two non-malloced bitmap objects for the platform view, versus six
views and no such bitmap objects for the texture output. The texture still has
its own buffers and Flutter renderer allocations; it does not make rendering free.
The SDK logged ten Vulkan swapchain images for the producer versus four for the
SurfaceView. Image count is not a measurement of in-flight depth or input latency.

The saved final images were visually compared: the scene was upright, framing
and visible image quality matched, and the Flutter control was correctly above
the splats. No resolution/SH/LOD reduction was used. Screenshots are retained only
in ignored local results because the fixture's license status is provisional.

## Functional and lifecycle validation

- Three taps on the texture's Flutter overlay reached native camera control,
  adding 0.6 radians of yaw. The visible label and scene changed.
- Resizing 960 × 640 → 480 × 320 → 960 × 640 replaced the surface twice. The
  functional report records three attachments, two cleanups, and **one** scene
  load request; the resized and restored images were inspected.
- A separate ten-second run was backgrounded after completion, received an
  app-targeted Android BACKGROUND trim-memory event, and returned to the foreground.
  Surface cleanup and reattachment were logged. Only one file decode occurred,
  the scene rendered again, and another overlay camera command worked.
- Explicit Dispose texture detached and released the producer/engine. Graphics
  accounting fell from **397.3 MiB to 146.7 MiB**, and the viewer cleared while
  Flutter UI remained. No renderer timeout, native crash, or GPU failure was found
  in the retained lifecycle log.

These are bounded smoke checks, not a long-duration leak test or exhaustive
Android lifecycle qualification. Device auto-lock invalidated earlier attempts;
those were excluded. The final lifecycle sequence ran continuously on an unlocked
phone to avoid idle gaps.

## Implementation and maintenance boundary

The only SDK-internal bridge is
`flutter_host/android/app/src/main/kotlin/dev/bynolo/splat_flutter_host/TextureSplatOutput.kt`.
It uses the pinned SDK's RenderThread with internal-visibility suppression for
this spike. It forwards producer surfaces and lifecycle, configuration, loading,
poses, and stats; it does not copy renderer code or implement another frame loop.

No C++ renderer, shader, JNI binary, sorting, decoding, or native frame-pacing
change was needed. The original and spike APKs contain the identical
`libsplatkit.so` SHA256:

`e30d211af0f0748781fb9645a120064584f402beb5c52217c7375541352d283b`.

The shared runner now has a narrow output seam. Its SurfaceView configuration
was compared against the saved baseline and is unchanged. Texture mode uses the
same options and route. There is no CPU pixel readback or per-frame Dart pixel
transfer added by the adapter. Driver-side copies/blits were not profiled, so
this is not a verified zero-copy claim.

Before packaging, replace internal API access with a supported external-surface
facade in SplatKit (or assess a maintained source integration). The Android result
does not solve the separate iOS offscreen Metal target/API requirement. Keep the
platform-view baseline until those integration and maintenance questions are resolved.

## Measurement limits

- Samsung SM-S721W, Android 17/API 37, Xclipse 940 Vulkan 1.3.304; Flutter 3.47.7
  release and SplatKit 0.1.0-beta.4. Only this physical device is qualified here.
- SDK FPS snapshots averaged about 48–49 submitted frames/s for the platform
  path and about 60 for the texture path. They do **not** establish displayed FPS,
  frame pacing, or input latency. SDK GPU queries exclude a complete accounting
  of Flutter composition. The lower GPU samples are not a general speedup guarantee.
- PSS is sampled at 1 Hz. Graphics/category snapshots are captured about 10 and
  25 seconds after launch. Sampled peaks are not exact loading high-water or
  exclusive physical GPU RAM. GL/EGL memtrack categories include driver accounting
  even though both renderers use Vulkan.
- Battery temperature increased from 32.0°C to 35.3°C; reported thermal status
  stayed 0. Clocks, shader caches, filesystem state, and charging effects were not
  controlled as a cold-start or sustained thermal experiment.
- File hashing reads the scene before timed loading. Loading excludes engine/
  activity startup and texture/surface creation; the first GPU milestone is not
  first screen presentation. Do not interpret the small load-time difference as
  isolated embedding startup overhead.
- These one-minute fixed-position turns do not replace the representative
  multi-room traversal, ten-minute runs, broader device matrix, or iOS validation.

## Retained evidence and reproduction

`platform-ab.json`, `texture-ab.json`, `texture-ba.json`, and `platform-ba.json`
are unmodified app reports. Category snapshots and targeted logs share their
prefixes. `functional.json` records resize and camera commands;
`texture-lifecycle-final.json`, `lifecycle-final-log.txt`, and lifecycle memory
snapshots record cleanup/resume/disposal. `summary.json` contains derived metrics
and paired differences, validated against matching settings, viewport, scene hash,
duration, loaded splat/SH counts, zero timed-run input, and output diagnostics.

Measured Flutter APK SHA256:
`9700d8dc20909f9601a415a2acd28ab0ecddb166d51f6a05e5292a3f14022812`.

```powershell
./feasibility/scripts/run-android.ps1 -Mode Flutter -FlutterUiFirst -Overlay -DurationSeconds 60
./feasibility/scripts/run-android.ps1 -Mode Flutter -Texture -FlutterUiFirst -Overlay -DurationSeconds 60
# Repeat the pair in reverse order. Use -SkipBuild for an unchanged APK.
```

See [spike controls and SDK seam](../../texture-spike.md). Both release builds and
Flutter analysis passed; launcher syntax and incompatible-output option guards
were checked. Benchmark apps were stopped after collection.
