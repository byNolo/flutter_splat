# iOS feasibility checkpoint — December 12, 2026

The existing UIKit and Flutter platform-view implementation now has bounded
simulator route, input and lifecycle evidence, a completed ten-minute automated
Flutter run, and a signed Flutter Release device build. Physical iPhone
performance and device lifecycle remain unqualified.

## One-loop doorway review

Reviewed the first loop of the ten-minute Flutter run with Video Understanding.
The local recording is 129.742 seconds and has no audio. Its hash and inspected
windows are in [qualification-summary.json](qualification-summary.json).
The visible route counter trails video time by approximately five seconds.

All six directed transitions were inspected using samples at 0.5–1 fps around
each crossing, with a sparse overview and loop-boundary samples:

- Living area → passage, route 5–15 seconds. The arch and continuous floor/walls
  approach and pass into the corridor.
- North bedroom entry, 33–39 seconds. The doorframe recedes and the bed/window
  remain recognizable as the camera enters.
- North bedroom exit, 48–54 seconds. The exit frame approaches and the opposite
  doorway becomes visible from the corridor.
- South bedroom entry, 58–66 seconds. The doorframe recedes into a coherent
  bedroom view.
- South bedroom exit, 75–83 seconds. The camera approaches the exit and returns
  to the corridor with the opposite bedroom visible.
- Passage → living area, 86–98 seconds. The arch approaches and the furnished
  living/dining space opens up. The remaining return leg restores the start.

Samples at route 113, 115 and 117 show the restored starting view across the
116-second boundary. No sampled crossing showed an obvious wall cut-through,
teleport or loading interruption. Soft surfaces and brief close wall views during
turns remain visible. This bounded sampled review does not certify every frame
or collision clearance. Flutter overlays remain visible throughout the inspected
windows. The raw recording and images stay in ignored local results.

## Asserted scroll and pose behavior

[gestures.json](gestures.json) contains the six successful checkpoints.
[gesture-assertions.swift](gesture-assertions.swift) retains the XCTest assertions.

| State | Scroll, logical pixels | Pitch, radians |
| --- | ---: | ---: |
| Inactive before drag | 0 | 0 |
| Inactive after drag | 33.5 | 0 |
| Activated | 33.5 | 0 |
| Active after drag | 33.5 | 0.20 |
| Done exploring | 33.5 | 0.20 |
| Back to page scrolling | 71 | 0.20 |

Position and yaw remained unchanged. All snapshots identify the same native
session and one scene load. Activation preserved pose and scroll. Exploration
changed native pitch while preserving scroll. Done preserved pose and restored
page scrolling.

The first numeric pilot exposed missing pointer hit testing. Explicit Flutter
hit areas fix camera input. The gesture layer can be rebuilt independently of
the native viewer, and becomes ignored while exploration is inactive.
Snapshot moved into the fixed app bar so querying it cannot scroll its button
into view. Slow test drags hold before release and settle before assertions.
Earlier fast-drag attempts and snapshots inside scrolling content produced
misleading offset failures; those local logs remain available.

## Background, rotation and resources

[layout-and-memory.json](layout-and-memory.json) retains the initial history.
Its first six entries are the failed gesture pilot and are not accepted as
gesture evidence. Later entries independently pass these assertions:

- Background/Home and return retain x/y/z/yaw/pitch exactly, scroll zero,
  the same native session, and one loaded scene.
- Portrait → landscape → portrait updates drawable width
  1206 → 2622 → 1206 pixels. Height stays 1500 pixels because this diagnostic
  viewer has a fixed 500-logical-pixel height. Pose, session and one load remain.
- Three recreations each have a new session and one load, followed by final
  removal. Only one viewer is mounted at a time.

Five-second settled removed-state resident memory samples were
211.05, 199.27, 142.98 and 157.44 MiB. They show no accumulating upward trend
across these removals. They are task_info resident_size observations, affected
by host paging/compression and concurrent simulator work. Loaded-state resident
memory can be lower than removed-state samples. These values do not establish
exact GPU allocation release or physical-device memory behavior.

The simulator test project and xcresult bundles remain under ignored
feasibility/results/ios-ui-probe and feasibility/results/ios-checkpoint.
The gesture source can be run as an XCTest UI target against the existing
Runner app. It requires the simulator to contain the verified Residence file.
The lifecycle source and full diagnostic history remain in the local artifacts;
the successful numeric checkpoints are retained here.

## Full automated workflow and export

[flutter-ten-minute.json](flutter-ten-minute.json) is the unmodified completed
600-second result. It contains 601 approximately one-second samples, one
scene load, zero manual commands, one million splats and SH 0 throughout.
It covers five 116-second loops plus 20 seconds. The local scene hash matches
the selected fixture. Drawable dimensions were 1206 × 1500 pixels.

Launched the existing Flutter host with --route --duration 600. It used the
same native route function as Run 10 minutes. After completion, Share results
opened the native activity sheet with the complete 366 KB JSON file. The result
was copied from app Documents for this retained export. Local screenshots show
the completed file in the share sheet and its dismissal after Copy export. No new short telemetry smoke was run.

This Debug simulator run included recording during its first loop and concurrent
test/build work on the Mac. It is functional duration/export evidence. Its SDK
FPS samples are zero despite visible camera motion, and its SDK presentTiming
flag is true even though the pinned simulator Metal path lacks presentation
callbacks. Those values are retained verbatim and support no performance claim.
Latest GPU snapshots can repeat and exclude Flutter composition. Simulator
resident memory, thermal and battery fields cannot qualify an iPhone.
Loading milestones exclude hashing and app/Flutter startup, as documented in
the host README.

The duration run used the already-built host from before the diagnostic and
gesture fixes. Those later edits affect the layout diagnostic path, while the
route and telemetry implementation is shared. The final gesture checks used
the updated simulator build.

## Signed device build

After signing into Xcode, the final Flutter Release device build succeeded with
team KD2S59AH88 and bundle ID dev.bynolo.feasibility.residenceIos. It includes
the hash-verified prepared fixture. codesign --verify --deep --strict passed.
The signer is Apple Development; the generated development profile permits
KD2S59AH88.* and expires December 12, 2027. Signing files and products stay ignored.
The earlier attempt failed because Xcode had no account/profile; the successful
retry supersedes that blocker.

This verifies a signed device build. Installation, sustained performance, memory
and lifecycle qualification require a physical eligible iPhone. No TestFlight
upload occurred. The next step is to arrange that device and run the existing
workflow. Distribution signing and external-test review remain future work.

Scene credit: “Residence | A Place That Never Existed” by Mike Gezin / Gezin
Studio, https://superspl.at/scene/79758e9e, CC BY 4.0,
https://creativecommons.org/licenses/by/4.0/. Reduced to one million splats,
SH 0, rotated coordinates and converted to SPZ v3 for flutter_splat.
