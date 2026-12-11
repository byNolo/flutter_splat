package dev.bynolo.splat_native

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.view.WindowInsets
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import dev.bynolo.feasibility.SplatRun
import java.util.UUID

class MainActivity : Activity() {
    private lateinit var run: SplatRun
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setBackgroundColor(Color.BLACK)
        }
        if (android.os.Build.VERSION.SDK_INT >= 30) {
            root.setOnApplyWindowInsetsListener { view, insets ->
                val bars = insets.getInsets(WindowInsets.Type.systemBars())
                view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
                insets
            }
        }
        val title = TextView(this).apply { text = "Splat Native Baseline"; textSize = 20f; setTextColor(Color.WHITE) }
        root.addView(title, LinearLayout.LayoutParams(-1, (56 * resources.displayMetrics.density).toInt()))
        val status = TextView(this).apply { text = "Ready — same SPZ, viewport and settings as Flutter"; setTextColor(Color.WHITE) }
        run = SplatRun(this, "native-release", intent.getIntExtra("duration_seconds", 600),
            intent.getStringExtra("run_id") ?: UUID.randomUUID().toString(),
            viewportWidthPx = intent.getIntExtra("viewport_width", 960),
            viewportHeightPx = intent.getIntExtra("viewport_height", 640),
            benchmarkCase = intent.getStringExtra("benchmark_case") ?: "apartment",
            inspectionPose = intent.getStringExtra("inspection_pose")?.split(',')?.map { it.toDouble() }?.toDoubleArray()) { state ->
            status.text = "${state["phase"]}  ${state["elapsedSeconds"]}/${state["durationSeconds"]} s\n" +
                "SDK FPS ${state["fps"]}  GPU ${state["gpuMs"]} ms\n${state["error"] ?: ""}"
        }
        root.addView(run.view, LinearLayout.LayoutParams(
            run.case.getInt("viewport_width_px"), run.case.getInt("viewport_height_px")))
        root.addView(status, LinearLayout.LayoutParams(-1, -2))
        root.addView(Button(this).apply { text = "Run"; setOnClickListener { run.start() } })
        setContentView(root)
        getExternalFilesDir("scenes")?.mkdirs()
        if (intent.getBooleanExtra("autorun", false)) run.view.post { run.start() }
    }
    override fun onResume() { super.onResume(); if (::run.isInitialized) run.resume() }
    override fun onPause() { if (::run.isInitialized) run.pause(); super.onPause() }
    override fun onDestroy() { if (::run.isInitialized) run.release(); super.onDestroy() }
}
