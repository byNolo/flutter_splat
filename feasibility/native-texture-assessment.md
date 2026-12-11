# Native texture integration assessment

This source/API assessment preceded the bounded Android spike. The subsequent
[physical-device results](evidence/s24fe-texture/README.md) establish a working
SurfaceProducer prototype with overlays and lower memory on the S24 FE, without
native renderer changes. The supported SDK API and iOS constraints below remain;
this is not an architecture selection. The platform-view baseline is retained.

## What a texture path could change

A Flutter `Texture` is composed by Flutter, so a `Stack` can paint navigation
widgets above it without a native platform-view overlay layer. This can avoid the
particular full-window Flutter image layers measured in classic hybrid composition.
It does not remove Flutter's own renderer, the splat scene's GPU allocations, or
the texture producer's buffers. Reduced total memory and acceptable presentation
pacing need measurement; the original overhead is not all composition overhead.

## Android: plausible without CPU pixel readback

Flutter's [SurfaceProducer API](https://api.flutter.dev/javadoc/io/flutter/view/TextureRegistry.SurfaceProducer.html)
provides a Flutter-managed Android `Surface`, a texture ID, physical size, and
surface lifecycle callbacks. Its newer backend uses an `ImageReader`; it is not
the classic platform-view full-window image layer. The size can match the viewer.
The [migration guide](https://docs.flutter.dev/release/breaking-changes/android-surface-plugins)
describes this backend-independent path for native producers, including Impeller.

The intended data path is:

```text
SplatKit Vulkan renderer → Android Surface/BufferQueue → Flutter-managed texture
                                                        ↓
                                               Texture widget + Flutter controls
```

The pinned SplatKit `v0.1.0-beta.4` source at
`9cb3c047664419a062f21f65e147184c48f330d4` already routes an Android `Surface`
through JNI to its native renderer. The public C++
[VulkanRenderer](https://github.com/Xget7/splatkit/blob/9cb3c047664419a062f21f65e147184c48f330d4/packages/splatkit-android/src/main/cpp/include/splatkit/vulkan/VulkanRenderer.h)
accepts an `ANativeWindow`, supports resizing, and can detach a window while
retaining the world. That is compatible in shape with a SurfaceProducer target;
no CPU frame capture is required by this design. Surface capabilities, formats,
fences, actual copies/blits, and image orientation still need a real prototype.

The integration boundary is the maintenance concern. In this pinned Maven SDK,
[RenderThread](https://github.com/Xget7/splatkit/blob/9cb3c047664419a062f21f65e147184c48f330d4/packages/splatkit-android/src/main/kotlin/com/splatkit/engine/RenderThread.kt)
and `SplatEngine` are Kotlin `internal`; `SplatSurfaceView` privately owns them.
Their public-looking Java bytecode is not a supported Kotlin API. A durable adapter
needs a supported headless renderer/controller that accepts an external Surface,
or a source-built native host. Reflection, visibility suppression, and copying
the renderer thread are not proposed package implementations.

Surface replacement is part of the adapter, not an optional detail. Before a
producer surface is destroyed, rendering must stop and the native window must be
detached synchronously. On recreation/resize, obtain the current Surface, attach
it on the renderer thread, update size, and resume without reloading the scene.
Avoid caching a Surface across producer lifecycle changes. Flutter's queues and
SplatKit's render thread must agree on ownership and GPU completion before release.

## iOS: a separate renderer extension

Flutter's [FlutterTexture protocol](https://api.flutter.dev/ios-embedder/protocol_flutter_texture-p.html)
provides `CVPixelBuffer` frames. The method name `copyPixelBuffer` does not require
rendering frames through CPU memory: a Metal-compatible pixel-buffer pool and
[`CVMetalTextureCache`](https://developer.apple.com/documentation/corevideo/cvmetaltexturecache)
can provide GPU-backed render targets, with correct buffer
lifetime and completion synchronization.

The pinned SplatKit
[MetalRenderer](https://github.com/Xget7/splatkit/blob/9cb3c047664419a062f21f65e147184c48f330d4/packages/splatkit-ios/Sources/SplatKitCore/include/SplatKit/metal/MetalRenderer.h)
accepts a `CAMetalLayer` and drawable size. It does not expose rendering directly
into an externally supplied Metal texture or CVPixelBuffer. Its `captureNextFrame`
returns CPU BGRA bytes, which is a capture facility rather than the intended
mobile rendering integration. A performant Flutter texture path needs an offscreen
GPU render-target API plus a small buffer pool and completion notifications.
Android's Surface adapter alone therefore does not establish iOS feasibility.

## Small next experiment if the platform-view evidence warrants it

Use one Android SurfaceProducer, one local scene, one native render thread, and
one Flutter Texture with the same overlapping button. First establish a supported
surface-controller boundary with upstream/source integration; no public Flutter
package API needs to be designed for this spike.

Success means the scene renders upright at the requested physical size, Flutter
controls remain visible and tappable, camera commands work, and background,
foreground, resize, and disposal safely replace/release surfaces. Then compare
graphics/PSS and presentation behavior against the **overlaid** platform-view
baseline at the same size. Measure producer buffer costs too. A reduction only
against a different layout, lower resolution, or weaker image quality does not
answer the architecture question.
