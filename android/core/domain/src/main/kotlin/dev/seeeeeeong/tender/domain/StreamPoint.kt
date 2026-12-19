package dev.seeeeeeong.tender.domain

data class StreamPoint(val x: Int, val y: Int) {
    init {
        require(x in 0..MAX && y in 0..MAX) { "Stream point ($x, $y) is outside 0..$MAX" }
    }

    companion object {
        const val MAX: Int = 65535
    }
}
