# Replacement candidate — December 10, 2026

Candidate: [Residence | A Place That Never Existed](https://superspl.at/scene/79758e9e)
by Mike Gezin / Gezin Studio (`gezinstudio`), scene ID `79758e9e`.

**Status: selected for the next traversal experiment after native static inspection.**
See [verified preparation, license, hashes and seven device views](../evidence/residence-preparation/README.md).
The creator's own listing explicitly labels the download CC BY 4.0 and describes
an apartment created from 7,200 synthetic images, intended for walking through
its rooms. The public viewer displayed a furnished living area. Connected-room
coverage was subsequently checked in native living, corridor, bedroom and doorway
views. Continuous movement and sustained performance remain to be qualified.

The listing reports 4,976,253 splats and 195.64 MB. Those are source/publication
figures, not runtime memory estimates. Download requires a SuperSplat login.
After sign-in, the download dialog explicitly confirmed commercial reuse with
attribution and offered a source `.ssog` and a PLY export. The PLY download is a
ZIP containing `license.txt` and `scene.ply`. Its header declares 4,976,253 vertices,
SH 3, `opacity_linear`, sRGB color metadata and `SplatRenderMode: mip`.
The embedded license names Mike Gezin, the same scene URL and CC BY 4.0, explicitly
allowing commercial use with credit. ZIP integrity and source hashes passed;
conversion produced a 1,000,000-splat SH 0 SPZ v3 (15,877,244 bytes) that loaded
correctly on the S24 FE. Seven native static views passed an initial suitability
screen. The evaluation steps below describe the bounded selection process;
matched traversal/performance runs remain pending.
The existing fixture, case and preparation script remain unchanged.

## Bounded evaluation

1. Download the original using the site's Download control. Retain the creator,
   scene URL, CC BY 4.0 notice, download date and original SHA256 with the fixture.
   Inspect any accompanying license notice for conflicting conditions.
2. Verify that the original is a supported SOG, PLY or SPZ asset with the existing
   pinned `@playcanvas/splat-transform@3.13.1`. No additional decoder is proposed.
3. Prepare one candidate at about 1,000,000 splats, SH 0, SPZ v3 using that tool's
   existing decimation/conversion operations. Confirm axes visually rather than
   copying the old scene's rotation blindly. Record the exact command and output
   SHA256. Preparation is outside the runtime package.
4. Inspect the prepared scene using the existing native host's static camera-pose
   option. Require usable views in at least two furnished rooms and their
   connecting passage/doorways, from both sides. Reject if preparation destroys
   that coverage; do not add streaming or change the renderer to accommodate it.
5. Only after this check, create a distinct benchmark case and matched native /
   Flutter-texture smoke runs on the S24 FE. Preserve the original apartment case
   and evidence. No 30/60 fps claim is made for this candidate yet.

CC BY 4.0 permits commercial reuse and adaptation with attribution, a license link
and an indication of changes. Suggested credit, subject to checking the download:

> “Residence | A Place That Never Existed” by Mike Gezin / Gezin Studio, via SuperSplat,
> https://superspl.at/scene/79758e9e, licensed CC BY 4.0,
> https://creativecommons.org/licenses/by/4.0/. Prepared for flutter_splat by
> reducing the splat count, retaining SH 0 and converting to SPZ v3.

Use that change notice only after actually performing the preparation. The scene
has its own asset license; it is not covered by the project's MIT license.

## Focused screening

- [Apartment, ethan3111](https://superspl.at/scene/96ec171a): smaller publication
  (30.63 MB, 2,748,013 splats), but the uploader describes recording footage from
  a 3D scene without identifying that underlying scene's provenance. Not preferred
  for replacing an asset already rejected over provenance uncertainty.
- [full apartment, dima_kuz](https://superspl.at/scene/eed8f458): creator describes
  an iPhone capture and publishes CC BY 4.0, but its 9,983,049 splats / 320.96 MB
  require a larger reduction. A public preview did not establish the full route.
- [Hotel Suite](https://superspl.at/scene/a2099215): promising 500K splats, but the
  checked page did not offer a download/license grant. Not selected.

Stop the search here while obtaining and evaluating the leading candidate;
neither licensing metadata nor browser appearance establishes mobile suitability.
