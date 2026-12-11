package dev.bynolo.feasibility

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Debug
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import android.view.Choreographer
import com.splatkit.CameraPose
import com.splatkit.SplatSurfaceView
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.security.MessageDigest
import java.util.UUID
import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.sin

/** The same experiment is compiled unchanged into both hosts. */
class SplatRun(
    private val context: Context,
    private val host: String,
    private val durationSeconds: Int,
    private val runId: String = UUID.randomUUID().toString(),
    viewportWidthPx: Int = 960,
    viewportHeightPx: Int = 640,
    outputFactory: (() -> SplatOutput)? = null,
    private val inspectionPose: DoubleArray? = null,
    benchmarkCase: String = "apartment",
    private val layoutChecks: Boolean = false,
    private val notify: (Map<String, Any?>) -> Unit,
) {
    val case = JSONObject(context.assets.open(when (benchmarkCase) {
        "apartment" -> "case.json"
        "residence" -> "residence-route.json"
        else -> error("Unknown benchmark case: $benchmarkCase")
    }).bufferedReader().use { it.readText() }).apply {
        require(viewportWidthPx in 160..960 && viewportHeightPx in 160..1280)
        put("viewport_width_px", viewportWidthPx)
        put("viewport_height_px", viewportHeightPx)
        if (layoutChecks) {
            require(benchmarkCase == "residence" && inspectionPose != null)
            put("functional_only", true)
        }
        if (inspectionPose != null) {
            require(inspectionPose.size == 5 && inspectionPose.all { it.isFinite() })
            require(inspectionPose[4] in -PI / 2..PI / 2)
            put("id", "${getString("id")}-inspection")
            put("inspection_only", true)
            put("position", JSONArray(inspectionPose.take(3)))
            put("initial_yaw_radians", inspectionPose[3])
            put("pitch_radians", inspectionPose[4])
        }
    }
    private val routeSettings = case.optJSONObject("route")
    private val waypoints = routeSettings?.getJSONArray("waypoints")?.let { points ->
        List(points.length()) { index ->
            val point = points.getJSONObject(index)
            val p = point.getJSONArray("position")
            require(p.length() == 3)
            doubleArrayOf(point.getDouble("seconds"), p.getDouble(0), p.getDouble(1), p.getDouble(2),
                point.getDouble("yaw_radians"), point.getDouble("pitch_radians"))
        }.also { frames ->
            require(frames.size >= 2 && frames.all { it.all(Double::isFinite) })
            require(frames.first()[0] == 0.0 && frames.last()[0] == routeSettings.getDouble("period_seconds"))
            require(frames.zipWithNext().all { (a, b) -> b[0] > a[0] })
            require((1..5).all { frames.first()[it] == frames.last()[it] })
        }
    }
    private var requestedPose: CameraPose? = null
    private var sceneLoadRequests = 0
    private val beforeRendererPssKb = Debug.getPss()
    private val output = outputFactory?.invoke() ?: SurfaceViewOutput(context)
    val view: SplatSurfaceView get() = checkNotNull(output.view)
    private val handler = Handler(Looper.getMainLooper())
    private val choreographer = Choreographer.getInstance()
    private val samples = JSONArray()
    private var phase = "idle"
    private var released = false
    private var loadStarted = 0L
    private var routeStarted = 0L
    private var uploadMs: Long? = null
    private var firstGpuFrameMs: Long? = null
    private var actualSha256: String? = null
    private var manualYawOffset = 0.0
    private var manualLookEvents = 0
    private val power = context.getSystemService(PowerManager::class.java)

    init {
        output.configure(case)
        output.listener = object : SplatSurfaceView.Listener {
            override fun onWorldReady(splatCount: Int) {
                uploadMs = SystemClock.elapsedRealtime() - loadStarted
            }
            override fun onWorldFrameReady(splatCount: Int) {
                if (phase != "loading") return
                firstGpuFrameMs = SystemClock.elapsedRealtime() - loadStarted
                setPose(0.0)
                if (layoutChecks) {
                    phase = "interactive"
                    publish()
                    return
                }
                phase = "warmup"
                publish()
                handler.postDelayed({
                    if (phase == "warmup") {
                        phase = "running"
                        routeStarted = SystemClock.elapsedRealtime()
                        choreographer.postFrameCallback(route)
                        publish()
                    }
                }, case.getLong("warmup_seconds") * 1000L)
            }
            override fun onWorldFailed(message: String) = finish("failed", message)
            override fun onGpuFailed(message: String) = finish("failed", message)
        }
    }

    fun start() {
        if (phase != "idle" || released) return
        phase = "verifying"
        output.keepAwake(true)
        publish()
        val file = File(context.getExternalFilesDir("scenes"), case.getString("scene_file"))
        Thread({
            try {
                check(file.isFile) { "Scene missing. Use feasibility/scripts/run-android.ps1 to stage it." }
                val digest = MessageDigest.getInstance("SHA-256")
                file.inputStream().buffered().use { input ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        digest.update(buffer, 0, count)
                    }
                }
                val sha = digest.digest().joinToString("") { "%02x".format(it) }
                check(sha == case.getString("scene_sha256")) { "Scene hash differs from case.json" }
                handler.post {
                    if (phase != "verifying" || released) return@post
                    actualSha256 = sha
                    phase = "loading"
                    loadStarted = SystemClock.elapsedRealtime()
                    sample()
                    handler.postDelayed(sampler, 1000L)
                    publish()
                    sceneLoadRequests++
                    output.loadWorld(file)
                    handler.postDelayed({
                        if (phase == "loading") finish("failed", "No completed scene frame within 60 seconds")
                    }, 60_000L)
                }
            } catch (error: Exception) {
                handler.post { if (!released) finish("failed", error.message ?: error.toString()) }
            }
        }, "scene-hash").start()
    }

    private fun setPose(seconds: Double) {
        if (inspectionPose == null && waypoints != null) {
            val t = seconds % routeSettings!!.getDouble("period_seconds")
            val index = waypoints.indexOfLast { it[0] <= t }.coerceAtMost(waypoints.lastIndex - 1)
            val a = waypoints[index]
            val b = waypoints[index + 1]
            val u = (t - a[0]) / (b[0] - a[0])
            // Stop at each anchor; interpolate within each straight segment, never round a doorway corner.
            val blend = u * u * (3.0 - 2.0 * u)
            fun lerp(i: Int) = (a[i] + (b[i] - a[i]) * blend).toFloat()
            val yawDelta = atan2(sin(b[4] - a[4]), cos(b[4] - a[4]))
            requestedPose = CameraPose(lerp(1), lerp(2), lerp(3),
                (a[4] + yawDelta * blend + manualYawOffset).toFloat(), lerp(5))
            output.setPose(requestedPose!!)
            return
        }
        val position = case.getJSONArray("position")
        val yaw = case.getDouble("initial_yaw_radians") +
            (if (inspectionPose != null) 0.0 else
                2.0 * PI * (seconds % case.getDouble("turn_period_seconds")) / case.getDouble("turn_period_seconds")) + manualYawOffset
        requestedPose = CameraPose(
            position.getDouble(0).toFloat(), position.getDouble(1).toFloat(), position.getDouble(2).toFloat(),
            yaw.toFloat(), case.getDouble("pitch_radians").toFloat(),
        )
        output.setPose(requestedPose!!)
    }

    // Functional overlay checks use a separate run; timed comparisons leave this at zero.
    fun lookFromOverlay(deltaYaw: Double) {
        if (released) return
        if (layoutChecks) { lookForLayoutCheck(deltaYaw, 0.0); return }
        manualYawOffset += deltaYaw
        manualLookEvents++
        setPose(if (routeStarted == 0L) 0.0 else (SystemClock.elapsedRealtime() - routeStarted) / 1000.0)
    }

    // Harness-only free look; the timed benchmark route remains unchanged.
    fun lookForLayoutCheck(yawDelta: Double, pitchDelta: Double) {
        check(layoutChecks)
        require(yawDelta.isFinite() && pitchDelta.isFinite())
        if (released || phase != "interactive") return
        val pose = requestedPose ?: return
        manualLookEvents++
        requestedPose = pose.copy(yaw = pose.yaw + yawDelta.toFloat(),
            pitch = (pose.pitch + pitchDelta.toFloat()).coerceIn(-1.4f, 1.4f))
        output.setPose(requestedPose!!)
    }

    fun layoutSnapshot(): JSONObject {
        check(layoutChecks && !released)
        val stats = output.readStats()
        return JSONObject().apply {
            put("case_id", case.getString("id"))
            put("scene_sha256", actualSha256 ?: JSONObject.NULL)
            put("phase", phase)
            put("scene_load_requests", sceneLoadRequests)
            put("loaded_splats", stats.loadedSplatCount)
            put("manual_look_events", manualLookEvents)
            put("width_px", output.width); put("height_px", output.height)
            requestedPose?.let { p ->
                put("position", JSONArray(listOf(p.x, p.y, p.z)))
                put("yaw", p.yaw); put("pitch", p.pitch)
            }
            put("output", output.diagnostics())
        }
    }

    fun moveForLayoutCheck() {
        check(layoutChecks)
        if (released || phase != "interactive") return
        val p = requestedPose ?: return
        requestedPose = p.copy(x = p.x - sin(p.yaw) * 0.25f, z = p.z - cos(p.yaw) * 0.25f)
        output.setPose(requestedPose!!)
    }

    private val route = object : Choreographer.FrameCallback {
        override fun doFrame(frameTimeNanos: Long) {
            if (phase != "running") return
            val elapsed = SystemClock.elapsedRealtime() - routeStarted
            if (elapsed >= durationSeconds.coerceIn(1, 3600) * 1000L) {
                sample()
                finish("complete")
                return
            }
            setPose(elapsed / 1000.0)
            choreographer.postFrameCallback(this)
        }
    }

    private val sampler = object : Runnable {
        override fun run() {
            if (phase !in listOf("loading", "warmup", "running", "interactive")) return
            sample()
            publish()
            handler.postDelayed(this, 1000L)
        }
    }

    private fun sample() {
        val stats = output.readStats()
        val battery = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        samples.put(JSONObject().apply {
            put("phase", phase)
            put("since_load_ms", SystemClock.elapsedRealtime() - loadStarted)
            put("route_ms", if (routeStarted == 0L) JSONObject.NULL else SystemClock.elapsedRealtime() - routeStarted)
            if (waypoints != null) requestedPose?.let { pose ->
                put("requested_camera_position", JSONArray(listOf(pose.x, pose.y, pose.z)))
                put("requested_camera_yaw_radians", pose.yaw)
                put("requested_camera_pitch_radians", pose.pitch)
            }
            // A zero during a running route is meaningful; do not discard stalls.
            put("sdk_fps", if (stats.fps.isFinite() && stats.fps >= 0) stats.fps else JSONObject.NULL)
            put("sdk_frame_ms_derived_from_fps", if (stats.fps > 0) stats.frameMillis else JSONObject.NULL)
            put("gpu_ms_latest", if (stats.gpuMillis > 0) stats.gpuMillis else JSONObject.NULL)
            put("sort_ms_latest", if (stats.sortMillis > 0) stats.sortMillis else JSONObject.NULL)
            put("source_splats", stats.loadedSplatCount)
            put("drawn_splats", stats.drawnSplatCount)
            put("loaded_sh_degree", stats.loadedShDegree)
            put("pss_kb", Debug.getPss())
            put("thermal_status", power.currentThermalStatus)
            put("battery_temperature_tenths_c", battery?.getIntExtra("temperature", -1) ?: -1)
        })
    }

    private fun publish(error: String? = null) {
        val stats = output.readStats()
        notify(mapOf(
            "phase" to phase,
            "runId" to runId,
            "elapsedSeconds" to if (routeStarted == 0L) 0 else (SystemClock.elapsedRealtime() - routeStarted) / 1000L,
            "durationSeconds" to durationSeconds,
            "fps" to stats.fps.toDouble(),
            "gpuMs" to stats.gpuMillis.toDouble(),
            "sourceSplats" to stats.loadedSplatCount,
            "error" to error,
        ))
    }

    private fun finish(status: String, error: String? = null) {
        if (phase in listOf("complete", "failed", "interrupted") || released) return
        phase = status
        handler.removeCallbacksAndMessages(null)
        choreographer.removeFrameCallback(route)
        output.keepAwake(false)
        output.pause()
        val report = JSONObject().apply {
            put("schema_version", 1)
            put("run_id", runId)
            put("host", host)
            put("status", status)
            put("error", error ?: JSONObject.NULL)
            put("splatkit_version", "0.1.0-beta.4")
            put("device_model", Build.MODEL)
            put("android_release", Build.VERSION.RELEASE)
            put("android_api", Build.VERSION.SDK_INT)
            put("gpu_description", output.gpuDescription)
            put("case", case)
            put("scene_sha256_actual", actualSha256 ?: JSONObject.NULL)
            put("duration_seconds_requested", durationSeconds)
            put("manual_look_events", manualLookEvents)
            put("scene_load_requests", sceneLoadRequests)
            put("manual_yaw_offset_radians", manualYawOffset)
            put("viewport_width_px_actual", output.width)
            put("viewport_height_px_actual", output.height)
            put("output_diagnostics", output.diagnostics())
            put("pss_kb_before_renderer", beforeRendererPssKb)
            put("load_to_upload_ms", uploadMs ?: JSONObject.NULL)
            put("load_to_first_gpu_frame_ms", firstGpuFrameMs ?: JSONObject.NULL)
            put("memory_method", "Debug.getPss sampled at 1 Hz; observed maximum, not exact high-water")
            put("fps_method", "SplatKit Android public SDK snapshots; presentation timing flag and raw frame intervals are not exposed")
            put("gpu_method", "latest completed SDK query; null when zero/unavailable; samples may repeat")
            put("load_cache_note", "SHA256 verification reads the local file before timed loading in both hosts")
            put("samples", samples)
        }
        try {
            val directory = File(context.getExternalFilesDir(null), "results").apply { mkdirs() }
            val temporary = File(directory, "result.tmp")
            temporary.writeText(report.toString(2))
            val output = File(directory, "result.json")
            check(temporary.renameTo(output)) { "Could not publish result.json" }
            Log.i("SPLAT_BENCH", "$host $status $runId ${output.absolutePath}")
        } catch (writeError: Exception) {
            Log.e("SPLAT_BENCH", "Report write failed", writeError)
        }
        publish(error)
    }

    fun resume() {
        if (released) return
        output.resume()
        if (layoutChecks && phase in listOf("loading", "interactive")) {
            output.keepAwake(true)
            handler.removeCallbacks(sampler)
            handler.postDelayed(sampler, 1000L)
        }
    }
    fun pause() {
        if (layoutChecks) {
            handler.removeCallbacks(sampler)
            output.keepAwake(false)
            if (!released) output.pause()
            return
        }
        if (phase in listOf("verifying", "loading", "warmup", "running")) finish("interrupted", "Activity paused")
        if (!released) output.pause()
    }
    fun release() {
        if (released) return
        pause()
        handler.removeCallbacksAndMessages(null)
        choreographer.removeFrameCallback(route)
        output.listener = null
        output.release()
        released = true
    }
}
