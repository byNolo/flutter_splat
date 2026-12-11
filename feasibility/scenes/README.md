# Initial comparison scene

The first fixture is the **Apartment / SA3D_R&D_XP47** sample attributed to
Stéphane Agullo, downloaded from the PlayCanvas engine examples at commit
`e2d82c0751909b9375cda7313711958cadd1a854`.

- [Pinned source](https://github.com/playcanvas/engine/blob/e2d82c0751909b9375cda7313711958cadd1a854/examples/assets/splats/apartment.sog)
- [Mirror attribution](https://github.com/playcanvas/engine/blob/main/examples/assets/splats/apartment.txt)
- [Original listing](https://superspl.at/scene/cdcec084)

**Provisional fixture:** the mirror attribution lists CC BY 4.0, while the original
listing currently lists CC BY-NC 4.0. The binary is excluded from Git and is not
bundled in either APK. Resolve the discrepancy or replace this fixture before
redistributing a benchmark dataset. It is useful for the initial furnished-interior
native/Flutter comparison; it is not yet a qualified multi-room traversal benchmark.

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
