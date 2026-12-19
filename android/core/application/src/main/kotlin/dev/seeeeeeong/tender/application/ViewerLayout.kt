package dev.seeeeeeong.tender.application

import dev.seeeeeeong.tender.domain.PixelBounds
import dev.seeeeeeong.tender.domain.Posture

data class ViewerLayout(val stream: PixelBounds, val trackpad: PixelBounds?) {
    val hasTrackpad: Boolean get() = trackpad != null

    companion object {
        fun of(width: Int, height: Int, posture: Posture, trackpadEnabled: Boolean): ViewerLayout {
            val full = ViewerLayout(PixelBounds(0, 0, width, height), trackpad = null)
            if (!trackpadEnabled || posture !is Posture.Tabletop) return full
            val hinge = posture.hinge
            if (hinge.top <= 0 || hinge.bottom >= height || hinge.bottom < hinge.top) return full
            return ViewerLayout(PixelBounds(0, 0, width, hinge.top), PixelBounds(0, hinge.bottom, width, height))
        }
    }
}
