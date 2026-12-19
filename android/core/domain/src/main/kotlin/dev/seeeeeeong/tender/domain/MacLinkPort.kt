package dev.seeeeeeong.tender.domain

interface MacLinkPort {
    fun open(events: MacLinkEvents)
    fun close()
    fun sendHello(screen: ScreenSize)
    fun sendScreenChanged(screen: ScreenSize)
    fun sendDeviceName(name: String)
    fun sendAddresses(addresses: List<NetworkAddress>)
    fun sendFrameRendered(presentationTimeMicros: Long)
    fun sendKeyframeRequest()
    fun sendInput(event: InputEvent)
}

interface MacLinkEvents {
    fun onConnected()
    fun onStreamStart(format: StreamFormat)
    fun onFrame(frame: EncodedFrame)
    fun onDisconnected()
}
