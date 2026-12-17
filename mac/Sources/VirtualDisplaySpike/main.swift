import AppKit
import CGVirtualDisplayBridge

struct Posture {
    let name: String
    let width: UInt
    let height: UInt
}

let unfolded = Posture(name: "unfolded", width: 1092, height: 984)
let cover = Posture(name: "cover", width: 1260, height: 540)

func makeDisplay() -> CGVirtualDisplay? {
    let descriptor = CGVirtualDisplayDescriptor()
    descriptor.queue = DispatchQueue.main
    descriptor.name = "Tender"
    descriptor.maxPixelsWide = 4096
    descriptor.maxPixelsHigh = 4096
    descriptor.sizeInMillimeters = CGSize(width: 160, height: 145)
    descriptor.vendorID = 0x7E4D
    descriptor.productID = 0x0001
    descriptor.serialNum = 0x0001
    descriptor.terminationHandler = { _, _ in print("terminated by system") }
    return CGVirtualDisplay(descriptor: descriptor)
}

func configure(_ postures: [Posture], to display: CGVirtualDisplay) -> Bool {
    let settings = CGVirtualDisplaySettings()
    settings.hiDPI = ProcessInfo.processInfo.environment["TENDER_HIDPI"] == "0" ? 0 : 1
    settings.modes = postures.map { CGVirtualDisplayMode(width: $0.width, height: $0.height, refreshRate: 60) }
    return display.apply(settings)
}

func onlineDisplayIDs() -> [CGDirectDisplayID] {
    var count: UInt32 = 0
    CGGetOnlineDisplayList(0, nil, &count)
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
    CGGetOnlineDisplayList(count, &ids, &count)
    return ids
}

func screen(for id: CGDirectDisplayID) -> NSScreen? {
    NSScreen.screens.first {
        ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id
    }
}

func report(_ label: String, _ id: CGDirectDisplayID) -> Bool {
    let online = onlineDisplayIDs().contains(id)
    let mode = CGDisplayCopyDisplayMode(id)
    let points = "\(mode?.width ?? 0)x\(mode?.height ?? 0)"
    let pixels = "\(mode?.pixelWidth ?? 0)x\(mode?.pixelHeight ?? 0)"
    let nsScreen = screen(for: id)
    let modeCount = (CGDisplayCopyAllDisplayModes(id, nil) as? [CGDisplayMode])?.count ?? 0
    print("[\(label)] cgPixels=\(CGDisplayPixelsWide(id))x\(CGDisplayPixelsHigh(id))")
    print("[\(label)] active=\(CGDisplayIsActive(id)) bounds=\(CGDisplayBounds(id)) modes=\(modeCount) screens=\(NSScreen.screens.count)")
    print("[\(label)] online=\(online) points=\(points) pixels=\(pixels) screen=\(nsScreen?.localizedName ?? "none") scale=\(nsScreen?.backingScaleFactor ?? 0)")
    return online && nsScreen != nil
}

func windowLands(on id: CGDirectDisplayID) -> Bool {
    guard let target = screen(for: id) else { return false }
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
        styleMask: [.titled],
        backing: .buffered,
        defer: false
    )
    window.title = "Tender spike"
    window.setFrameOrigin(NSPoint(x: target.frame.midX - 200, y: target.frame.midY - 150))
    window.orderFrontRegardless()
    wait(1)
    let landed = window.screen == target
    print("[window] landed=\(landed) on=\(window.screen?.localizedName ?? "none")")
    window.close()
    return landed
}

func wait(_ seconds: TimeInterval) {
    let deadline = Date().addingTimeInterval(seconds)
    while Date() < deadline {
        if let event = NSApp.nextEvent(matching: .any, until: Date().addingTimeInterval(0.05), inMode: .default, dequeue: true) {
            NSApp.sendEvent(event)
        }
    }
}

NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.finishLaunching()

guard let display = makeDisplay() else {
    print("FAIL: CGVirtualDisplay init returned nil")
    exit(1)
}
let id = display.displayID
print("created displayID=\(id)")

guard configure([unfolded, cover], to: display) else {
    print("FAIL: applySettings returned false")
    exit(1)
}
wait(4)
let created = report(unfolded.name, id)
let windowOK = windowLands(on: id)

let switched = configure([cover], to: display)
wait(Double(ProcessInfo.processInfo.environment["TENDER_HOLD"] ?? "2") ?? 2)
let afterSwitch = report(cover.name, id)

let passed = created && windowOK && switched && afterSwitch
print(passed ? "PASS" : "FAIL")
exit(passed ? 0 : 1)
