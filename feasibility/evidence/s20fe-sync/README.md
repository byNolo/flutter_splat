# S20 FE texture synchronization investigation — December 11, 2026

**The texture path shows substantial main-thread fence waiting and presentation
backpressure.** Two stock system traces narrow the earlier throughput gap to a
concrete handoff symptom. They do not establish an isolated GPU execution stall,
a deadlock, or a complete Samsung-driver call chain.

Textures remain the preferred integration candidate; platform views remain a
potential compatibility fallback. No application rendering code, Flutter engine,
driver policy, synchronization behavior or default selection was changed. The
existing APK and benchmark reports are preserved.

## Captured evidence

Using the same release APK on the S20 FE, a 20-second Perfetto capture began
approximately seven seconds into each fresh 40-second Residence run. One used
the normal ImageReader texture output and one used the existing platform view.
Both retained Flutter overlays, the normal Impeller OpenGLES fallback, the same
local one-million-splat SH 0 scene, camera route and quality settings. There was
no recording, screenshot capture or manual camera input.

| Observed span | Texture | Platform view |
| --- | ---: | ---: |
| Captured trace span, seconds | 20.064 | 20.012 |
| Main-thread `waitForever` count | 436 | 80 |
| Main-thread `waitForever` aggregate, ms | 14,567.81 | 573.15 |
| Mean main-thread `waitForever`, ms | 33.412 | 7.164 |
| Main-thread sleeping during those waits, ms | 14,482.666 | 568.059 |
| Mean SplatKit `QueuePresentKHR`, ms | 19.483 | 9.626 |
| Mean SplatKit frame-slot span, ms | 0.826 | 0.493 |
| Mean `AcquireNextImageKHR`, ms | 0.220 | 0.216 |

The main thread is identified by **TID = PID**, not just its truncated name.
Scheduling data shows that almost all its fence-wait time is spent sleeping,
rather than executing CPU work. SplatKit's main extra CPU wall-time is in
presentation; waiting for its reusable frame slot or acquiring a swapchain image
is comparatively short in this capture.

These are overlapping durations on different threads and nested scopes, not
additive costs. In particular, `AcquireNextImageKHR` is inside the frame-slot
span, and Android emits nested `queueBuffer` spans; those queue spans must not
be counted twice. Background GPU-completion worker waits are not counted as
main-thread stalls or proof that the GPU itself is idle.

Perfetto reported no nonzero data-loss, dropped-event or buffer-overrun statistics
in either capture. The traces were approximately 21.3 and 31.6 MB. See the
retained quality-query output and [summary.json](summary.json).

## Source review: the likely handoff mechanism

The pinned
[Flutter ImageReader implementation](https://github.com/flutter/flutter/blob/abaf9c523780a608bd46686fd5e53740a07077f8/engine/src/flutter/shell/platform/android/io/flutter/embedding/engine/renderer/FlutterRenderer.java#L529)
delivers image-availability callbacks on the main looper. That callback calls
Android's `ImageReader.acquireLatestImage()` before queuing the image for Flutter.
It keeps a bounded set of images; this is not evidence of an unbounded queue or
an accumulating resource leak.

In the Android 13 AOSP reference,
[ImageReader's native acquisition](https://android.googlesource.com/platform/frameworks/base/+/refs/tags/android-13.0.0_r1/media/jni/android_media_ImageReader.cpp#543)
calls `BufferItemConsumer.acquireBuffer` using its default fence-wait behavior.
The [consumer implementation](https://android.googlesource.com/platform/frameworks/native/+/refs/tags/android-13.0.0_r1/libs/gui/BufferItemConsumer.cpp#58)
waits for the acquired buffer's producer fence before returning. This provides
a source-compatible explanation for lengthy waits on the main-thread image
callback. **It is a reference-source interpretation, not a sampled native or
Java stack from this Samsung firmware.** The trace labels alone cannot identify
every wait's caller.

Flutter separately has a consumer-side image-fence wait on Android 13+, before
using the image. That required correctness gate should not be confused with a
proven attribution of the observed main-thread spans. The GLES texture path
[imports hardware buffers through EGLImage](https://github.com/flutter/flutter/blob/abaf9c523780a608bd46686fd5e53740a07077f8/engine/src/flutter/shell/platform/android/image_external_texture_gl_impeller.cc#L34).
There is no explicit per-frame CPU pixel readback in the inspected path; driver
internal copies or other GPU work were not measured.

The pinned SplatKit
[frame loop](https://github.com/Xget7/splatkit/blob/9cb3c047664419a062f21f65e147184c48f330d4/packages/splatkit-android/src/main/cpp/rendering/vulkan/presentation/VulkanFrameLoop.cpp#L78)
uses bounded waits for reusable frame fences and image acquisition, then submits
work and presents with synchronization semaphores. Its
[swapchain selection](https://github.com/Xget7/splatkit/blob/9cb3c047664419a062f21f65e147184c48f330d4/packages/splatkit-android/src/main/cpp/rendering/vulkan/presentation/VulkanSwapchain.cpp#L121)
respects the surface's image-count capabilities. Logs show **10 returned images**
for the ImageReader surface and **4** for the platform view, both format 37 and
present mode 2. That is a surface/consumer difference, not evidence that reducing
buffer count arbitrarily would be valid or improve performance.

## Limits and disposition

Both diagnostic runs completed with one scene load, zero camera commands and
thermal status 0. Running battery temperatures were 23.4 → 23.9°C for texture
and 23.9 → 24.0°C for platform view. The platform surface remains 960 × 639
versus 960 × 640 for texture. There was no cooldown or alternating-order repeat.
This is a qualitative diagnostic pair, not an exact matched performance baseline.

Tracing scheduling and graphics events adds overhead. The 40-second reports are
retained for identity, scene and lifecycle checks; their FPS must not replace
the untraced [five-minute reference](../s20fe-residence-five-minute/README.md) or
the earlier [backend controls](../s20fe-backend/README.md). No GPU hardware
execution counters or stack samples were captured. Root-cause attribution of
each wait and a safe remedy remain open.

The next bounded experiment would change only the texture consumer/handoff,
using a supported SurfaceTexture-backed diagnostic adapter on this GLES device,
while retaining the ImageReader baseline, overlays and driver safeguards. That
could test whether avoiding this ImageReader callback path reduces the observed
waits. It would still need image, camera, resize, lifecycle and memory checks;
it is not a proposed default switch or an implemented change in this step.

## Retained artifacts

- `texture-report.json`, `platform-report.json`: completed 40-second diagnostic reports.
- `*-log.txt`: focused application/SDK logs, including surface and backend selection.
- `*-slices.csv`, `*-wait-parents.csv`, `*-wait-states.csv`, `*-quality.csv`:
  app-specific span aggregates, ancestry, scheduling overlap and quality checks.
  Quality files contain multiple CSV result sets from the retained SQL.
- `*.sql` and `trace-config.pbtxt`: the stock capture configuration and queries.
- [environment.json](environment.json): tool/build identity and raw trace hashes.
  `source-hashes.json` identifies the inspected source files.

Raw system traces stay in ignored local `feasibility/results/s20fe-sync/`;
they include system-wide scheduling metadata and are not added to Git. Analysis
used the official Perfetto v59.1 Windows AMD64 trace processor, verified against
its published prebuilt hash, under Windows ARM64 emulation. No benchmark
framework or permanent tooling dependency was added.

The first capture command could not read a config file from `/data/local/tmp`;
it produced no trace. The successful capture supplied the same config on stdin
using stock Perfetto. USB stay-awake was restored to its original value 0, the
app was stopped, and task-owned trace/config files were removed from the phone.
