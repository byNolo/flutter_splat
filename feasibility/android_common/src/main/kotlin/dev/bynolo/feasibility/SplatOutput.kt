package dev.bynolo.feasibility

import android.content.Context
import com.splatkit.CameraPose
import com.splatkit.CoordinateFrame
import com.splatkit.LensSettings
import com.splatkit.SplatStats
import com.splatkit.SplatSurfaceView
import org.json.JSONObject
import java.io.File

/** Only the output seam for the feasibility comparison, not a package API. */
interface SplatOutput {
    val view: SplatSurfaceView? get() = null
    val width: Int
    val height: Int
    val gpuDescription: String
    var listener: SplatSurfaceView.Listener?
    fun configure(settings: JSONObject)
    fun setPose(pose: CameraPose)
    fun loadWorld(file: File)
    fun readStats(): SplatStats
    fun keepAwake(enabled: Boolean)
    fun resume()
    fun pause()
    fun release()
    fun diagnostics(): JSONObject = JSONObject()
}

class SurfaceViewOutput(context: Context) : SplatOutput {
    override val view = SplatSurfaceView(context)
    // Render-buffer dimensions can differ from rounded platform-widget bounds.
    override val width get() = view.holder.surfaceFrame.width()
    override val height get() = view.holder.surfaceFrame.height()
    override val gpuDescription get() = view.gpuDescription
    override var listener: SplatSurfaceView.Listener?
        get() = view.listener
        set(value) { view.listener = value }

    override fun configure(settings: JSONObject) {
        view.holder.setFixedSize(settings.getInt("viewport_width_px"), settings.getInt("viewport_height_px"))
        view.touchLookEnabled = false
        view.sourceFrame = CoordinateFrame.RUB
        view.renderScale = settings.getDouble("render_scale").toFloat()
        view.maxShDegree = settings.getInt("sh_degree")
        view.shDegree = settings.getInt("sh_degree")
        view.splatBudget = settings.getInt("splat_budget")
        view.maxFramesPerSecond = settings.getInt("fps_cap").toFloat()
        view.linearBlending = false
        view.setLens(LensSettings(fieldOfViewDegrees = settings.getDouble("vertical_fov_degrees").toFloat()))
    }
    override fun setPose(pose: CameraPose) { view.cameraPose = pose }
    override fun loadWorld(file: File) = view.loadWorld(file)
    override fun readStats() = view.readStats()
    override fun keepAwake(enabled: Boolean) { view.keepScreenOn = enabled }
    override fun resume() = view.resume()
    override fun pause() = view.pause()
    override fun release() = view.release()
    override fun diagnostics() = JSONObject().apply {
        put("kind", "surface-view")
        put("buffer_width_px", width); put("buffer_height_px", height)
        put("layout_width_px", view.width); put("layout_height_px", view.height)
    }
}
