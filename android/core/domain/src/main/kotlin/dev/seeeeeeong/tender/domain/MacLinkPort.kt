package dev.seeeeeeong.tender.domain

interface MacLinkPort {
    fun open(events: MacLinkEvents)
    fun close()
    fun sendHello(screen: ScreenSize)
    fun sendScreenChanged(screen: ScreenSize)
}

interface MacLinkEvents {
    fun onConnected()
    fun onStreamStart(format: StreamFormat)
    fun onFrame(frame: EncodedFrame)
    fun onDisconnected()
}
