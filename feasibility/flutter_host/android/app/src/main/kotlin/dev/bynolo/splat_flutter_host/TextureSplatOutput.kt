@file:Suppress("INVISIBLE_MEMBER", "INVISIBLE_REFERENCE")

package dev.bynolo.splat_flutter_host

import android.app.Activity
import android.util.Log
import com.splatkit.CameraPose
import com.splatkit.CoordinateFrame
import com.splatkit.LensSettings
import com.splatkit.SplatStats
import com.splatkit.SplatSurfaceView
import com.splatkit.engine.RenderThread
import dev.bynolo.feasibility.SplatOutput
import io.flutter.view.TextureRegistry
import org.json.JSONObject
import java.io.File

/**
 * Pinned-beta.4 spike only: the sole access to SDK-internal RenderThread.
 * This reuses the shipped renderer unchanged. Shipping needs a supported SDK facade;
 * visibility suppression is not the proposed package integration.
 */
class TextureSplatOutput(
    private val activity: Activity,
    registry: TextureRegistry,
    initialWidth: Int,
    initialHeight: Int,
) : SplatOutput {
    private val thread = RenderThread(activity.cacheDir.absolutePath)
    private val producer = registry.createSurfaceProducer(TextureRegistry.SurfaceLifecycle.resetInBackground)
    val textureId: Long get() = producer.id()
    override val width get() = producer.width
    override val height get() = producer.height
    override val gpuDescription get() = thread.gpuDescription
    override var listener: SplatSurfaceView.Listener? = null
    private var attached = false
    private var resumed = false
    private var released = false
    private var attachments = 0
    private var cleanups = 0
    private var loads = 0

    init {
        producer.setSize(initialWidth, initialHeight)
        thread.onEvent = { event, message, count ->
            when (event.name) {
                "WORLD_READY" -> listener?.onWorldReady(count)
                "WORLD_FRAME_READY" -> listener?.onWorldFrameReady(count)
                "WORLD_FAILED" -> listener?.onWorldFailed(message)
                "GPU_FAILED" -> listener?.onGpuFailed(message)
            }
        }
        producer.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
            override fun onSurfaceAvailable() { attach() }
            override fun onSurfaceCleanup() { detach() }
        })
        attach()
        Log.i("SPLAT_TEXTURE", "created id=$textureId size=${width}x$height crop_rotation=${producer.handlesCropAndRotation()}")
    }

    private fun attach() {
        if (released) return
        if (attached) detach()
        thread.surfaceCreated(producer.surface)
        thread.surfaceResized(width, height)
        attached = true
        attachments++
        if (resumed) thread.resume()
        Log.i("SPLAT_TEXTURE", "attached generation=$attachments size=${width}x$height loads=$loads")
    }

    private fun detach() {
        if (!attached) return
        thread.pause()
        thread.surfaceDestroyed() // Completes before Flutter may reclaim its Surface.
        attached = false
        cleanups++
        Log.i("SPLAT_TEXTURE", "detached cleanups=$cleanups loads=$loads")
    }

    fun resize(width: Int, height: Int) {
        check(!released)
        require(width in 160..960 && height in 160..1280)
        detach()
        producer.setSize(width, height)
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
        if (!attached) attach()
        thread.resume()
    }
    override fun pause() { resumed = false; if (!released) thread.pause() }
    override fun release() {
        if (released) return
        resumed = false
        detach()
        released = true
        producer.setCallback(null)
        producer.release()
        thread.onEvent = null
        thread.release()
        keepAwake(false)
        Log.i("SPLAT_TEXTURE", "released id=$textureId loads=$loads attachments=$attachments cleanups=$cleanups")
    }
    override fun diagnostics() = JSONObject().apply {
        put("kind", "flutter-surface-producer")
        put("texture_id", textureId)
        put("surface_attachments", attachments)
        put("surface_cleanups", cleanups)
        put("scene_load_requests", loads)
        put("producer_class", producer.javaClass.name)
        put("crop_rotation_handled", producer.handlesCropAndRotation())
        put("sdk_internal_bridge", true)
        put("attached", attached)
        put("resumed", resumed)
    }
}
