# Apartment scene qualification — December 10, 2026

**Decision: do not adopt this asset as the representative multi-room benchmark.**
It remains the provisional fixture for the existing rendering/composition results.
A limited kitchen/living/entrance route is plausible, but the rear corridor and
room do not provide consistently usable image quality in the current prepared
scene. Redistribution licensing also remains unresolved.

## Physical inspection

The existing standalone native release host ran on the S24 FE (SM-S721W).
An opt-in static camera pose was added to the shared runner and native launcher.
The default `apartment-turn-v1` case, file bytes, renderer settings, viewport,
and Flutter output paths were unchanged. Inspection reports are marked
`inspection_only: true`; the comparison script rejects them as benchmarks.

Each retained report is a completed five-second **static view**, following the
existing load and warm-up. Positions use the prepared scene's RUB coordinates;
yaw and pitch are radians. These views establish scene suitability observations,
not continuous traversal, collision clearance, or sustained performance.

| Report | Position | Yaw | Observation from local screenshot |
| --- | --- | ---: | --- |
| `living.json` | -7, 1.5, 4 | 2.1 | Furnished living area, arched entrance opening, good central detail. |
| `dining.json` | -9.5, 1.5, 3.8 | 1.57 | Entrance and adjacent kitchen visible from the main open area. |
| `kitchen.json` | -12, 1.5, 2.5 | 0 | Kitchen counter and fittings; useful near furniture detail. |
| `entry.json` | -12.4, 1.5, 6.2 | 1.57 | Small entrance space; closed door, visible novel-view distortion. |
| `side-doorway.json` | -7.5, 1.5, 7.3 | 3.14 | Rear opening leads into a corridor with another room visible ahead. |
| `beyond-side-doorway.json` | -7.5, 1.5, 8.8 | 3.14 | Corridor coverage becomes soft and stretched. |
| `hallway.json` | -7.5, 1.5, 10 | 3.14 | Strong stretched surfaces and blurred furnishings ahead. |
| `rear-room.json` | -7.5, 1.5, 11.7 | 3.14 | Severe loss of usable detail inside the apparent rear room. |
| `hallway-return.json` | -7.5, 1.5, 10 | 0 | Living/dining area remains recognizable through the doorway; nearby corridor surfaces degrade. |

All pitches are zero. Local horizontal slices of Gaussian centers, exported from
the same SPZ with the already-pinned preparation tool, helped locate openings.
They are not a floor plan or collision mesh. The central furnished area has more
coherent coverage than the region beyond its rear opening.

The deterioration is specific to these prepared bytes, settings and viewpoints.
An attempted independent image render did not produce a verified matching control
view and is excluded from the evidence. This inspection does not isolate source
coverage, conversion, and renderer behavior from one another.

Screenshots and geometry plots remain in ignored
`feasibility/results/apartment-qualification/`. Only the unmodified JSON reports
are retained here. Their short-run FPS values are not performance findings.

## Licensing investigation

Checked December 10, 2026:

- The [PlayCanvas attribution note at a fixed revision](https://github.com/playcanvas/engine/blob/36e954da5dea62fc4f2db817d53391795be574d8/examples/assets/splats/apartment.txt)
  identifies SA3D_R&D_XP47, Stéphane Agullo, scene ID `cdcec084`, and CC BY 4.0
  including commercial use.
- The note was added on February 2, 2026 in
  [commit 36e954d / PR #8429](https://github.com/playcanvas/engine/commit/36e954da5dea62fc4f2db817d53391795be574d8).
  That PR's description and issue comments did not explain the conflicting terms.
- Our [pinned asset revision](https://github.com/playcanvas/engine/blob/e2d82c0751909b9375cda7313711958cadd1a854/examples/assets/splats/apartment.sog)
  is dated January 21, 2026. `apartment.txt` is absent at that revision (raw-file
  request returned 404); the attribution is from a later revision.
- The linked [creator's SuperSplat listing](https://superspl.at/scene/cdcec084),
  now titled LES TANINS – EXPERIMENT, labels its download and description
  **CC BY-NC 4.0**. Its displayed splat count also differs from our mirror fixture;
  a version-specific grant is possible but was not established.

**Outcome: unresolved; not cleared for a bundled, commercially reusable benchmark.**
The mirror note does not resolve which authorized grant applies to our exact
fixture. Conflicting labels also do not establish that a valid earlier CC BY
grant was revoked: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) states
that its grant is irrevocable while its terms are followed.
[CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/) has a noncommercial
condition and does not provide the unrestricted commercial reuse desired here.

Clearance would require creator confirmation, or documented authority from
PlayCanvas, covering the pinned SOG hash, converted runtime files, public benchmark
redistribution, commercial reuse, and rendered screenshots/video, with attribution.
No external inquiry was sent. Given the route-quality result, selecting one
clearly licensed replacement is preferable to extending this investigation.

## Reproduce

Use the existing launcher:

```powershell
./feasibility/scripts/run-android.ps1 -Mode Native -DurationSeconds 5 -InspectionPose -7.5,1.5,7.3,3.14,0
./feasibility/scripts/run-android.ps1 -Mode Native -SkipBuild -DurationSeconds 5 -InspectionPose -7.5,1.5,10,3.14,0
./feasibility/scripts/run-android.ps1 -Mode Native -SkipBuild -DurationSeconds 5 -InspectionPose -7.5,1.5,11.7,3.14,0
```

Inspect the displayed frame before launching the next view. Omitting
`-InspectionPose` runs the unchanged timed turn. The option is native-only and
accepts five finite values: x, y, z, yaw, pitch (pitch within +/- pi/2).

Source SOG SHA256:
`961aad67c47e6ee236bd3789978745da6b2ae6afe7f1a0863e05617ef03881d5`

Prepared SPZ SHA256:
`7b0d8b0af03bb816fd06baf5458aeb2e6e359c41ef1329cbc9b08df9dd12a693`

Both hashes were rechecked. The source contains 661,466 Gaussians and no SH bands.
Inspection native APK SHA256:
`6342b9bf4f1e2433e69c7c5b6764502afd64ce60f2d9ecb99873393867cf6a74`

No new scene optimization was applied. Native release build, Flutter release
Kotlin compilation, launcher syntax/pose guards, and a launcher-driven inspection
passed. The comparison script accepts the original pair and rejects inspections.
