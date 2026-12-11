# flutter_splat

Work toward an open-source Flutter package for navigating photorealistic Gaussian
splat environments on Android and iOS, with native rendering, programmatic camera
control, and optional Flutter navigation controls.

**Status: Android feasibility work.** This repository contains prototype hosts,
reproduction scripts, and retained benchmark evidence. It is not yet a reusable
Flutter package or stable public API; iOS implementation is still pending.

The experiments use the same SPZ file, SplatKit `0.1.0-beta.4`, physical viewport,
camera route, and renderer settings in two separately installed apps:

- `feasibility/android_native`: standalone native Android release app; no Flutter.
- `feasibility/flutter_host`: Flutter host with platform-view, experimental HCPP,
  and SurfaceProducer texture outputs, including real overlapping Flutter controls.
- `feasibility/android_common`: shared Kotlin measurement runner and scene settings.
- `feasibility/evidence`: curated raw device reports and findings.

See [feasibility instructions](feasibility/README.md).

## Findings so far

On a physical Galaxy S24 FE, the bounded Android texture spike preserved Flutter
overlays and reduced mean process PSS by 204–209 MiB (26–27%) against the classic
platform-view baseline in matched one-minute comparisons. Image, camera controls,
resize, background/resume, and disposal smoke checks passed. This is preliminary
evidence, not sustained performance qualification or an architecture commitment.

- [Initial native/Flutter comparison](feasibility/evidence/s24fe-initial/README.md)
- [Memory investigation](feasibility/evidence/s24fe-memory/README.md)
- [Overlays and viewport resolution](feasibility/evidence/s24fe-overlays/README.md)
- [Android texture spike](feasibility/evidence/s24fe-texture/README.md)
- [Texture API and maintenance assessment](feasibility/native-texture-assessment.md)

The texture adapter accesses SDK-internal APIs for the experiment. A supported
surface API is needed before packaging. SplatKit remains a candidate; the
cross-platform architecture and public API have not been finalized.

## Scope

The package will own scene loading, native rendering, camera control, optional
navigation controls, and Flutter integration. Applications supply local prepared
scene files and own downloading, caching, and application UI. Capture, training,
editing, collision-aware movement, and large-scale streaming are outside the
initial scope.

The current benchmark fixture is provisional and has conflicting source license
labels. Scene binaries, scene screenshots, APKs, caches, signing material, and
machine-specific configuration are excluded from version control. See
[scene provenance and preparation](feasibility/scenes/README.md).

## License

Project code is licensed under [MIT](LICENSE), copyright 2026 byNolo.
[Third-party components](THIRD_PARTY_NOTICES.md) retain their respective licenses.
