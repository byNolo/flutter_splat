# iOS route functional check — December 12, 2026

Both existing simulator hosts completed 120 seconds of native-clock playback,
including the 116-second loop boundary, after the configured two-second warmup.
The shared route JSON supplies times, poses and period. Position and pitch use
smoothstep within each straight segment. Yaw uses the shortest angular arc.
Navigation starts after the first completed world frame.

The two retained JSON reports contain requested camera checkpoints sampled at
approximately one second. They each report one scene load, zero manual commands,
one million loaded splats and SH 0. The runtime verified the prepared scene's
SHA256 before loading. Checkpoints describe requested poses. They do not prove
that every requested pose was presented.

Native Release and Flutter Debug simulator builds passed with the existing
Xcode 26.6 / Flutter 3.44.5 toolchain. The hosts ran on separate arm64 iOS 26.5
simulators on the M1 Mac. These are functional results. Concurrent simulator
execution, screenshots and Debug Flutter make these unsuitable performance data.
Local screenshots show recognizable bedroom and passage views and a visible
Flutter overlay during playback. Exhaustive doorway visual review remains open.

Reproduce by appending `--route` to either existing host's simulator launch.
Default duration is 120 seconds. `--duration 600` selects ten minutes.
Read Documents/route-result.json after completion. An interruption or manual
camera command terminates playback and records the reason. Static waypoint
inspection and the ordinary interactive launch remain available.

Scene credit and preparation notices are in
[Residence preparation](../residence-preparation/README.md). Scene binaries and
raw screenshots remain ignored.

The later five-second [telemetry smoke](flutter-telemetry-smoke.json) completed
with one load, zero manual input and six samples. Its drawable is 1206 × 1500
after the layout screen extension. The original two route reports precede that
extension and used full-screen views. They serve as functional path evidence,
not matched performance comparisons with this telemetry smoke.

Requested checkpoints in both full-loop reports matched an independent evaluation
of Android's interpolation with maximum absolute errors below 0.000001. This
checks interpolation and the loop boundary, not frame presentation.

On the final Flutter simulator build, the local XCTest sequence passed overlay
input, embedded/dedicated switching, Explore/Done, resize, three remove/recreate
cycles, and background/return. The share test completed a short route and opened
the native share sheet. Its screenshot was inspected and showed the JSON file,
Copy and Save to Files. Local logs and screenshots remain in ignored results.

Flutter analysis, final Debug simulator build, unsigned Flutter arm64 Release
build and unsigned standalone native archive passed. The native archive's
embedded SPZ hash matched the expected fixture. Signing for these bundle
identifiers, physical iPhone performance, ten-minute device execution, complete
doorway review, quantified scroll/pose preservation, rotation and settled
resource growth remain unqualified. No TestFlight upload occurred.
