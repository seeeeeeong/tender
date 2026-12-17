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
        let motion = MotionTestWindow(on: displayID)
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
guard arguments.first == "record" else {
    print("usage: tender-cli record [--seconds N] [--output path.h264]")
    exit(2)
}
exit(await record(RecordOptions(arguments: Array(arguments.dropFirst()))))
