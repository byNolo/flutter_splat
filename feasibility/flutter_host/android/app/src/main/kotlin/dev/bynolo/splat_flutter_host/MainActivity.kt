package dev.bynolo.splat_flutter_host

import android.content.Context
import android.util.Log
import android.view.View
import dev.bynolo.feasibility.SplatRun
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.UUID
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import android.os.Debug
import android.os.SystemClock
import android.os.Build

class MainActivity : FlutterActivity() {
    private var run: SplatRun? = null
    private var textureOutput: FlutterTextureOutput? = null
    private var resumed = false
    private val layoutEvents = JSONArray()
    private var creates = 0
    private var disposals = 0
    private val layoutChecks get() = intent.getBooleanExtra("layout_checks", false)
    private val textureBackend get() = intent.getStringExtra("texture_backend") ?: "image-reader"
    private fun layoutEvent(label: String, ui: Map<*, *>? = null) {
        if (!layoutChecks) return
        layoutEvents.put(JSONObject().apply {
            put("event", label); put("elapsed_ms", SystemClock.elapsedRealtime())
            put("creates", creates); put("disposals", disposals)
            put("pss_kb", Debug.getPss())
            put("session", run?.layoutSnapshot() ?: JSONObject.NULL)
            if (ui != null) put("ui", JSONObject(ui))
        })
        val directory = File(getExternalFilesDir(null), "results").apply { mkdirs() }
        val temporary = File(directory, "layout-checks.tmp")
        temporary.writeText(JSONObject().apply {
            put("run_id", intent.getStringExtra("run_id") ?: "manual-layout-check")
            put("functional_only", true); put("device_model", Build.MODEL)
            put("android_api", Build.VERSION.SDK_INT); put("events", layoutEvents)
        }.toString(2))
        check(temporary.renameTo(File(directory, "layout-checks.json")))
        Log.i("SPLAT_LAYOUT", "$label creates=$creates disposals=$disposals")
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Timed benchmarks remain portrait; only the functional harness rotates.
        if (layoutChecks) requestedOrientation = android.content.pm.ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.bynolo/feasibility")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "launchConfig" -> result.success(mapOf(
                    "autorun" to intent.getBooleanExtra("autorun", false),
                    "durationSeconds" to intent.getIntExtra("duration_seconds", 600),
                    "memoryProbe" to intent.getStringExtra("memory_probe"),
                    "hcpp" to flutterEngine.platformViewsControllerDelegator.isHcppEnabled(),
                    "flutterFirst" to intent.getBooleanExtra("flutter_first", false),
                    "overlay" to intent.getBooleanExtra("overlay", false),
                    "viewportWidth" to intent.getIntExtra("viewport_width", 960),
                    "viewportHeight" to intent.getIntExtra("viewport_height", 640),
                    "texture" to intent.getBooleanExtra("texture", false),
                    "textureBackend" to textureBackend,
                    "textureChecks" to intent.getBooleanExtra("texture_checks", false),
                    "layoutChecks" to layoutChecks,
                ))
                "createTexture" -> {
                    if (run != null) {
                        result.error("already-loaded", "Only one loaded viewer is supported", null)
                    } else {
                        try {
                            val width = intent.getIntExtra("viewport_width", 960)
                            val height = intent.getIntExtra("viewport_height", 640)
                            val overlay = if (intent.getBooleanExtra("overlay", false)) "-overlay" else ""
                            require(textureBackend in setOf("image-reader", "surface-texture"))
                            val backend = if (textureBackend == "surface-texture") "-surface-texture" else ""
                            val session = SplatRun(this, "flutter-release-texture$backend$overlay", intent.getIntExtra("duration_seconds", 600),
                                intent.getStringExtra("run_id") ?: UUID.randomUUID().toString(), width, height,
                                benchmarkCase = intent.getStringExtra("benchmark_case") ?: "apartment",
                                layoutChecks = layoutChecks,
                                inspectionPose = if (layoutChecks) doubleArrayOf(5.0, 1.5, -3.0, 1.57, 0.0) else null,
                                outputFactory = {
                                    (if (textureBackend == "surface-texture")
                                        SurfaceTextureSplatOutput(this, flutterEngine.renderer, width, height)
                                    else TextureSplatOutput(this, flutterEngine.renderer, width, height))
                                        .also { textureOutput = it }
                                }) {
                                state -> channel.invokeMethod("status", state)
                            }
                            run = session
                            if (layoutChecks) { creates++; layoutEvent("created") }
                            if (resumed) session.resume()
                            result.success(textureOutput!!.textureId)
                        } catch (error: Exception) {
                            run?.release(); run = null
                            textureOutput?.release(); textureOutput = null
                            result.error("texture-create", error.toString(), null)
                        }
                    }
                }
                "resizeTexture" -> {
                    val width = call.argument<Int>("width") ?: 960
                    val height = call.argument<Int>("height") ?: 640
                    textureOutput?.resize(width, height)
                    result.success(null)
                }
                "disposeTexture" -> {
                    layoutEvent("before-dispose")
                    run?.release(); run = null; textureOutput = null
                    if (layoutChecks) { disposals++; layoutEvent("disposed") }
                    result.success(null)
                }
                "layoutEvent" -> {
                    layoutEvent(call.argument<String>("label") ?: "snapshot", call.arguments as? Map<*, *>)
                    result.success(null)
                }
                "lookBy" -> {
                    check(layoutChecks)
                    run?.lookForLayoutCheck(call.argument<Double>("yaw") ?: 0.0, call.argument<Double>("pitch") ?: 0.0)
                    result.success(null)
                }
                "moveStep" -> { check(layoutChecks); run?.moveForLayoutCheck(); result.success(null) }
                "start" -> { run?.start(); result.success(null) }
                "look" -> { run?.lookFromOverlay(0.2); result.success(null) }
                else -> result.notImplemented()
            }
        }
        flutterEngine.platformViewsController.registry.registerViewFactory("splat-feasibility", object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
                val surfaceControl = flutterEngine.platformViewsControllerDelegator.isHcppEnabled()
                Log.i("SPLAT_MEMORY", "probe=${intent.getStringExtra("memory_probe") ?: "splat"} surface_control=$surfaceControl")
                // A plain native view isolates composition costs without initializing SplatKit.
                if (intent.getStringExtra("memory_probe") == "placeholder") {
                    val placeholder = View(context).apply { setBackgroundColor(android.graphics.Color.DKGRAY) }
                    return object : PlatformView {
                        override fun getView(): View = placeholder
                        override fun dispose() {}
                    }
                }
                val composition = if (surfaceControl) "hcpp" else "hybrid"
                val paintOrder = if (intent.getBooleanExtra("flutter_first", false)) "-ui-first" else ""
                val overlay = if (intent.getBooleanExtra("overlay", false)) "-overlay" else ""
                val session = SplatRun(context, "flutter-release-$composition$paintOrder$overlay", intent.getIntExtra("duration_seconds", 600),
                    intent.getStringExtra("run_id") ?: UUID.randomUUID().toString(),
                    viewportWidthPx = intent.getIntExtra("viewport_width", 960),
                    benchmarkCase = intent.getStringExtra("benchmark_case") ?: "apartment",
                    viewportHeightPx = intent.getIntExtra("viewport_height", 640)) {
                    state -> channel.invokeMethod("status", state)
                }
                run = session
                if (resumed) session.resume()
                return object : PlatformView {
                    override fun getView(): View = session.view
                    override fun dispose() { session.release(); if (run === session) run = null }
                }
            }
        })
        getExternalFilesDir("scenes")?.mkdirs()
    }
    override fun onResume() { super.onResume(); resumed = true; run?.resume(); layoutEvent("activity-resumed") }
    override fun onPause() { layoutEvent("activity-pausing"); resumed = false; run?.pause(); layoutEvent("activity-paused"); super.onPause() }
    override fun onDestroy() { run?.release(); run = null; textureOutput = null; super.onDestroy() }
}
