@file:Suppress("INVISIBLE_MEMBER", "INVISIBLE_REFERENCE")

package dev.bynolo.splat_flutter_host

import android.app.Activity
import android.util.Log
import android.view.Surface
import com.splatkit.CameraPose
import com.splatkit.CoordinateFrame
import com.splatkit.LensSettings
import com.splatkit.SplatStats
import com.splatkit.SplatSurfaceView
import com.splatkit.engine.RenderThread
import io.flutter.view.TextureRegistry
import org.json.JSONObject
import java.io.File
import java.util.concurrent.atomic.AtomicLong

/** Opt-in GLES-device experiment. Only the existing SplatKit bridge is SDK-internal.
 * Flutter owns the registered SurfaceTexture and its GL consumption/synchronization.
 */
class SurfaceTextureSplatOutput(
    private val activity: Activity,
    registry: TextureRegistry,
    initialWidth: Int,
    initialHeight: Int,
) : FlutterTextureOutput {
    private val thread = RenderThread(activity.cacheDir.absolutePath)
    private val entry = registry.createSurfaceTexture()
    private val consumed = AtomicLong()
    private var surface: Surface
    override val textureId get() = entry.id()
    override var width = initialWidth
        private set
    override var height = initialHeight
        private set
    override val gpuDescription get() = thread.gpuDescription
    override var listener: SplatSurfaceView.Listener? = null
    private var attached = false
    private var resumed = false
    private var released = false
    private var attachments = 0
    private var cleanups = 0
    private var loads = 0

    init {
        entry.surfaceTexture().setDefaultBufferSize(width, height)
        surface = Surface(entry.surfaceTexture())
        entry.setOnFrameConsumedListener { consumed.incrementAndGet() }
        thread.onEvent = { event, message, count ->
            when (event.name) {
                "WORLD_READY" -> listener?.onWorldReady(count)
                "WORLD_FRAME_READY" -> listener?.onWorldFrameReady(count)
                "WORLD_FAILED" -> listener?.onWorldFailed(message)
                "GPU_FAILED" -> listener?.onGpuFailed(message)
            }
        }
        attach()
        Log.i("SPLAT_TEXTURE", "surface-texture created id=$textureId size=${width}x$height")
    }

    private fun attach() {
        check(!released)
        thread.surfaceCreated(surface)
        thread.surfaceResized(width, height)
        attached = true
        attachments++
        if (resumed) thread.resume()
    }

    private fun detach() {
        if (!attached) return
        thread.pause()
        // Detach and finish native use before changing/releasing the producer Surface.
        thread.surfaceDestroyed()
        attached = false
        cleanups++
    }

    override fun resize(width: Int, height: Int) {
        check(!released)
        require(width in 160..960 && height in 160..1280)
        if (this.width == width && this.height == height) return
        detach()
        surface.release()
        this.width = width
        this.height = height
        entry.surfaceTexture().setDefaultBufferSize(width, height)
        surface = Surface(entry.surfaceTexture())
        attach()
    }

    override fun configure(settings: JSONObject) {
        thread.setSourceFrame(CoordinateFrame.RUB)
        thread.setRenderScale(settings.getDouble("render_scale").toFloat())
        thread.setMaxShDegree(settings.getInt("sh_degree"))
        thread.setShDegree(settings.getInt("sh_degree"))
        thread.setSplatBudget(settings.getInt("splat_budget"))
        thread.setMaxFramesPerSecond(settings.getInt("fps_cap").toFloat())
        thread.setLinearBlending(false)
        thread.setLens(LensSettings(fieldOfViewDegrees = settings.getDouble("vertical_fov_degrees").toFloat()))
    }
    override fun setPose(pose: CameraPose) = thread.setCameraPose(pose)
    override fun loadWorld(file: File) { loads++; thread.loadWorldFile(file.absolutePath) }
    override fun readStats() = thread.readStats(SplatStats())
    override fun keepAwake(enabled: Boolean) { activity.window.decorView.keepScreenOn = enabled }
    override fun resume() {
        if (released) return
        resumed = true
        thread.resume()
    }
    override fun pause() { resumed = false; if (!released) thread.pause() }
    override fun release() {
        if (released) return
        resumed = false
        detach()
        released = true
        surface.release()
        entry.setOnFrameConsumedListener(null)
        entry.release()
        thread.onEvent = null
        thread.release()
        keepAwake(false)
        Log.i("SPLAT_TEXTURE", "surface-texture released id=$textureId loads=$loads attachments=$attachments cleanups=$cleanups consumed=${consumed.get()}")
    }
    override fun diagnostics() = JSONObject().apply {
        put("kind", "flutter-surface-texture")
        put("texture_id", textureId)
        put("surface_attachments", attachments)
        put("surface_cleanups", cleanups)
        put("scene_load_requests", loads)
        put("consumption_callbacks", consumed.get()) // Notifications, not presented/unique frames.
        put("producer_class", entry.javaClass.name)
        put("attached", attached)
        put("resumed", resumed)
        put("sdk_internal_bridge", true)
    }
}
