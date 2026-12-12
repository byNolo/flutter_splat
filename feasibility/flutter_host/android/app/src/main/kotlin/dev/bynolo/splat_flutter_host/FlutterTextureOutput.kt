package dev.bynolo.splat_flutter_host

import dev.bynolo.feasibility.SplatOutput

/** Harness output seam, not a package API or automatic backend selector. */
interface FlutterTextureOutput : SplatOutput {
    val textureId: Long
    fun resize(width: Int, height: Int)
}
