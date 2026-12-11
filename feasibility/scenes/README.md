# Initial comparison scene

For the next traversal experiment, [Residence by Mike Gezin](../evidence/residence-preparation/README.md)
is the selected replacement: verified CC BY 4.0 download, prepared one-million-splat
SPZ and initial native S24 FE scene inspection. The original default fixture below
is preserved for reproducing earlier comparisons.

The first fixture is the **Apartment / SA3D_R&D_XP47** sample attributed to
Stéphane Agullo, downloaded from the PlayCanvas engine examples at commit
`e2d82c0751909b9375cda7313711958cadd1a854`.

- [Pinned source](https://github.com/playcanvas/engine/blob/e2d82c0751909b9375cda7313711958cadd1a854/examples/assets/splats/apartment.sog)
- [Mirror attribution (later fixed revision)](https://github.com/playcanvas/engine/blob/36e954da5dea62fc4f2db817d53391795be574d8/examples/assets/splats/apartment.txt)
- [Original listing](https://superspl.at/scene/cdcec084)

**Provisional fixture:** the mirror attribution lists CC BY 4.0, while the original
listing currently lists CC BY-NC 4.0. The binary is excluded from Git and is not
bundled in either APK. Resolve the discrepancy or replace this fixture before
redistributing a benchmark dataset. It is useful for the initial furnished-interior
native/Flutter comparison.

**Qualification result (December 10, 2026): do not adopt it as the representative
multi-room benchmark.** Physical S24 FE inspection found usable central living,
dining and kitchen views, but substantial distortion in the rear corridor/room.
The licensing investigation confirmed the conflicting labels and did not establish
an authorized, version-specific CC BY grant. Keep the existing baseline evidence;
choose a clearly licensed replacement for the representative traversal.
See [inspection poses, raw reports, licensing sources and limits](../evidence/s24fe-apartment-inspection/README.md).

Preparation uses the existing external tool `@playcanvas/splat-transform@3.13.1`:

```powershell
./feasibility/scripts/prepare-scene.ps1
```

The conversion applies a 180-degree X rotation to put the scene upright in the
shared RUB coordinate frame, then writes SPZ v3. It retains approximately 661,000
splats and zero spherical-harmonic bands. Both apps verify the converted SHA256
from `android_common/src/main/assets/case.json` before loading it.

Source SHA256: `961aad67c47e6ee236bd3789978745da6b2ae6afe7f1a0863e05617ef03881d5`

Converted SHA256: `7b0d8b0af03bb816fd06baf5458aeb2e6e359c41ef1329cbc9b08df9dd12a693`
