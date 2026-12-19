package dev.seeeeeeong.tender.domain

sealed interface Posture {
    data object Flat : Posture

    data class Tabletop(val hinge: PixelBounds) : Posture
}
