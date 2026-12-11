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

class MainActivity : FlutterActivity() {
    private var run: SplatRun? = null
    private var textureOutput: TextureSplatOutput? = null
    private var resumed = false
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
                    "textureChecks" to intent.getBooleanExtra("texture_checks", false),
                ))
                "createTexture" -> {
                    if (run != null) {
                        result.error("already-loaded", "Only one loaded viewer is supported", null)
                    } else {
                        try {
                            val width = intent.getIntExtra("viewport_width", 960)
                            val height = intent.getIntExtra("viewport_height", 640)
                            val overlay = if (intent.getBooleanExtra("overlay", false)) "-overlay" else ""
                            val session = SplatRun(this, "flutter-release-texture$overlay", intent.getIntExtra("duration_seconds", 600),
                                intent.getStringExtra("run_id") ?: UUID.randomUUID().toString(), width, height,
                                outputFactory = { TextureSplatOutput(this, flutterEngine.renderer, width, height).also { textureOutput = it } }) {
                                state -> channel.invokeMethod("status", state)
                            }
                            run = session
                            if (resumed) session.resume()
                            result.success(textureOutput!!.textureId)
                        } catch (error: Exception) {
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
                    run?.release(); run = null; textureOutput = null
                    result.success(null)
                }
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
    override fun onResume() { super.onResume(); resumed = true; run?.resume() }
    override fun onPause() { resumed = false; run?.pause(); super.onPause() }
    override fun onDestroy() { run?.release(); run = null; textureOutput = null; super.onDestroy() }
}
