import AppKit
import Foundation
import TenderAdapters
import TenderApplication
import TenderDomain

let foldUnfolded = DisplayGeometry(widthPoints: 1092, heightPoints: 984, scale: 2)

struct RecordOptions {
    var seconds: TimeInterval = 5
    var output = URL(fileURLWithPath: "tender-capture.h264")

    init(arguments: [String]) {
        var remaining = arguments.makeIterator()
        while let argument = remaining.next() {
            switch argument {
            case "--seconds":
                seconds = remaining.next().flatMap(TimeInterval.init) ?? seconds
            case "--output":
                output = remaining.next().map { URL(fileURLWithPath: $0) } ?? output
            default:
                continue
            }
        }
    }
}

struct StreamOptions {
    var host = "127.0.0.1"
    var port: UInt16 = 7420
    var seconds: TimeInterval?
    var motionTickInterval: TimeInterval?
    var traces = false

    init(arguments: [String]) {
        var remaining = arguments.makeIterator()
        while let argument = remaining.next() {
            switch argument {
            case "--host":
                host = remaining.next() ?? host
            case "--port":
                port = remaining.next().flatMap(UInt16.init) ?? port
            case "--seconds":
                seconds = remaining.next().flatMap(TimeInterval.init)
            case "--motion":
                motionTickInterval = 1.0 / 60.0
            case "--typing":
                motionTickInterval = 0.3
            case "--trace":
                traces = true
            default:
                continue
            }
        }
    }
}

func reportMissingAccessibility() {
    guard !AccessibilityPermission.isGranted(promptingIfMissing: true) else {
        return
    }
    print("Accessibility permission is missing: touch input and window moves are ignored until this terminal app is allowed in System Settings > Privacy & Security > Accessibility. Streaming continues.")
}

@MainActor
func makeWindowShuttle() -> (WindowShuttle, CarbonHotkeys) {
    let shuttle = WindowShuttle(arranger: AXWindowArranger(), layout: ScreenDisplayLayout())
    let hotkeys = CarbonHotkeys()
    do {
        try shuttle.bindShortcuts(to: hotkeys)
        print("control+option+command+right sends the focused window to Tender, control+option+command+left brings it back")
    } catch {
        print("window shortcuts unavailable: \(error)")
    }
    return (shuttle, hotkeys)
}

func stream(_ options: StreamOptions) async -> Int32 {
    do {
        reportMissingAccessibility()
        let (windows, hotkeys) = await makeWindowShuttle()
        let link = try TCPViewerLink(host: options.host, port: options.port)
        let session = ViewerSession(
            display: CGVirtualDisplayAdapter(),
            source: ScreenCaptureFrameSource(),
            link: options.traces ? TracingViewerLink(wrapping: link) : link,
            clock: HostClock(),
            latencyObserver: PrintingLatencyObserver(),
            injector: CGEventInputInjector(),
            windows: windows
        )
        print("connecting to \(options.host):\(options.port)")
        let run = Task { try await session.run(displayName: "Tender") }
        if let tickInterval = options.motionTickInterval {
            Task { @MainActor in
                await MotionTestWindow.showWhenDisplayAppears(named: "Tender", tickInterval: tickInterval)
            }
        }
        let interrupt = InterruptHandler { run.cancel() }
        if let seconds = options.seconds {
            Task {
                try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                run.cancel()
            }
        }
        try await run.value
        withExtendedLifetime((interrupt, hotkeys)) {}
        print("viewer disconnected")
        return 0
    } catch {
        print("error=\(error)")
        return 1
    }
}

@MainActor
func record(_ options: RecordOptions) async -> Int32 {
    do {
        let sink = try AnnexBFileSink(url: options.output)
        let session = MirroringSession(
            display: CGVirtualDisplayAdapter(),
            source: ScreenCaptureFrameSource(),
            sink: sink
        )
        let displayID = try await session.start(named: "Tender", geometry: foldUnfolded)
        EventPump.run(for: 1)
        let motion = MotionTestWindow(on: displayID, tickInterval: 1.0 / 60.0)
        motion?.show()
        EventPump.run(for: options.seconds)
        motion?.close()
        try await session.stop()
        let summary = sink.summary
        print("display=\(displayID.rawValue) motionWindow=\(motion != nil)")
        print("frames=\(summary.frames) keyframes=\(summary.keyframes) bytes=\(summary.bytes)")
        print("output=\(options.output.path)")
        return summary.frames > 0 ? 0 : 1
    } catch {
        print("error=\(error)")
        return 1
    }
}

NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.finishLaunching()

let arguments = Array(CommandLine.arguments.dropFirst())
let commandArguments = Array(arguments.dropFirst())
switch arguments.first {
case "record":
    exit(await record(RecordOptions(arguments: commandArguments)))
case "stream":
    let options = StreamOptions(arguments: commandArguments)
    Task.detached {
        let code = await stream(options)
        DispatchQueue.main.async { exit(code) }
    }
    NSApplication.shared.run()
default:
    print("usage: tender-cli record [--seconds N] [--output path.h264]")
    print("       tender-cli stream [--host IP] [--port 7420] [--seconds N] [--motion | --typing] [--trace]")
    exit(2)
}
