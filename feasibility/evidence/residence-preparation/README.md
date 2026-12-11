# Residence replacement qualification — December 10, 2026

Follow-up: [deterministic route and native doorway validation](../s24fe-residence-route/README.md)
completed on December 11. The static inspection below remains the original
scene-selection evidence.

**Selected for the next room-to-room traversal experiment.** The prepared scene
passes an initial native S24 FE loading and static-view suitability check.
Continuous traversal, Flutter embedding with this scene, sustained performance
and the 30/60 fps targets are still unqualified.

## Source and license

[Residence | A Place That Never Existed](https://superspl.at/scene/79758e9e)
by **Mike Gezin / Gezin Studio** (`gezinstudio`), published as CC BY 4.0.
The creator describes a synthetic apartment captured from 7,200 rendered images.

After sign-in, SuperSplat's Download dialog offered source `.ssog` and PLY.
The PLY export is a ZIP containing `license.txt` and `scene.ply`. The included
[license notice](source-license.txt) names Mike Gezin and this exact scene URL,
links CC BY 4.0 and explicitly allows commercial use with credit. It agrees with
the creator's listing; no conflicting terms were found in this download.
ZIP extraction and CRC checks passed. Source hashes, size, header and sampled
position ranges are retained in [source metadata](source-metadata.json).

The ZIP is 1,174,397,872 bytes; the PLY is 1,174,397,318 bytes with 4,976,253
Gaussians, SH 3, `opacity_linear`, sRGB color metadata and a mip rendering note.
The listing's 195.64 MB describes its source publication, not this PLY export or
runtime memory. No extra decoder was needed.

Archive SHA256:
`219e64565bbdd2e1442fe1d98a4a0ca1b0f7b132cd1bdf9dfaaa199867b20d2e`

Source PLY SHA256:
`053b3983d6e2f433477e8a40e6bbaa462b8dd4c8c4d0a6149f341633f1216bc4`

## Preparation

The existing pinned `@playcanvas/splat-transform@3.13.1` produced **1,000,000
Gaussians, SH 0, SPZ v3**, 15,877,244 bytes (15.14 MiB). Preparation reduces
detail; one million is an initial bounded fixture size, not an optimized limit.

```powershell
npm.cmd exec --yes --package=@playcanvas/splat-transform@3.13.1 -- splat-transform feasibility/results/scene-search/residence-source.ply --filter-harmonics 0 --rotate 180,0,0 --decimate 1000000 feasibility/results/scene-search/residence-1m-rub.ply
npm.cmd exec --yes --package=@playcanvas/splat-transform@3.13.1 -- splat-transform feasibility/results/scene-search/residence-1m-rub.ply --spz-version 3 feasibility/scenes/residence-1m.spz
```

Decimation uses an intermediate PLY as required by the tool. Sampled source
geometry places floors near Y=0 and ceilings at negative Y. The X rotation makes
Y upright; this was confirmed in native images. Geometry slices show multiple
partitioned rooms, furniture and a central passage, rather than relying on the
scene title alone. Slices are not collision geometry or clearance proof.

Prepared PLY SHA256:
`7193248d282cb0126b0b329b47ae470ecc65f17661e7d09e2a05722945eb0774`

Prepared SPZ SHA256:
`69b7ad4b8ba57ff3e3ee59593531958ac2bcf924235dc398d19cdff9e6f49a60`

Credit when distributing this prepared derivative or its rendered media:

> “Residence | A Place That Never Existed” by Mike Gezin / Gezin Studio,
> https://superspl.at/scene/79758e9e, licensed CC BY 4.0,
> https://creativecommons.org/licenses/by/4.0/. Prepared for flutter_splat by
> reducing to one million splats, retaining SH 0, rotating coordinates and
> converting to SPZ v3.

The asset retains CC BY 4.0; the project's MIT license does not replace it.
Scene binaries and inspection images remain excluded from Git.

## Native S24 FE inspection

The existing standalone native host, shared SplatRun, SplatKit 0.1.0-beta.4,
960 × 640 physical viewport, render scale 1, no LOD, 60 fps cap and native static
camera override were reused. No renderer or Flutter integration change was needed.
The inspection ID now derives from the scene case ID instead of naming Apartment.

The candidate [case](case.json) was temporarily compiled as `case.json` in a
separate inspection build; the original source case was restored byte-for-byte.
The normal baseline APK was rebuilt afterward. The candidate APK is kept in
ignored `feasibility/.cache/residence-native.apk`.
Its SHA256 is `a50cf3c5a3504afba8f4291573332822066b4092d50f6bb82a3e2caef115a32d`.

Seven completed five-second static views were inspected on SM-S721W. All verified
the prepared file's SHA256, reported 1,000,000 loaded splats / SH 0, and used
pitch zero. Coordinates below use the prepared RUB frame; yaw is radians.

| Raw report | Position | Yaw | Visual observation |
| --- | --- | ---: | --- |
| `living.json` | 5, 1.5, -3 | 1.57 | Upright furnished living area; sofa, seating, curtains and windows. |
| `corridor.json` | 9, 1.5, -4.7 | -1.57 | Coherent passage with several doorways and continuous floor/walls. |
| `north-room.json` | 13.4, 1.5, -3.5 | -1.57 | Bedroom interior; recognizable bed, lamp and furnishings. |
| `south-room.json` | 13.2, 1.5, -7.2 | -1.57 | Second bedroom with usable furniture detail. |
| `north-return.json` | 13.4, 1.5, -3.5 | 0.64 | Bedroom doorway looking back into the passage. |
| `south-doorway.json` | 12.5, 1.5, -4.7 | -0.27 | Passage through doorway into the second bedroom. |
| `living-return.json` | 8, 1.5, -4.7 | 1.57 | Passage exit toward living/dining area and kitchen fittings. |

There is softness and some wall/detail distortion. In these views it does not
prevent recognizing the rooms and connections or produce the severe rear-room
breakdown observed in the previous fixture. This is a qualitative suitability
screen, not an image-quality equivalence study against the full source scene.
The source's mip/color metadata also warrants checking visual consistency when
comparing hosts; no renderer changes were made to interpret it differently.

The static anchors suggest a living → passage → bedroom → passage → other
bedroom → living route. They are **not** a verified waypoint sequence: turns,
doorway alignment and intervening camera positions still need checking. The
reports' short SDK FPS/memory samples do not establish sustained or displayed FPS.

Screenshots and source geometry plots are retained locally under ignored
`feasibility/results/scene-search/`. The seven JSON files here are unmodified
app reports. The original apartment bytes, default case and earlier evidence remain
available for historical comparisons; do not compare different scenes as a host
overhead measurement.
