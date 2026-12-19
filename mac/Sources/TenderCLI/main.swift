import AppKit
import Foundation
import TenderAdapters
import TenderApplication
import TenderComposition
import TenderDomain
import TenderPresentation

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
    var host: String?
    var port = ViewerEndpoint.defaultPort
    var seconds: TimeInterval?
    var motionTickInterval: TimeInterval?
    var traces = false
    var preferences = StreamPreferences.standard

    private static let textSizes: [String: TextSize] = [
        "larger": .larger,
        "default": .standard,
        "more-space": .moreSpace,
    ]

    init(arguments: [String]) {
        var remaining = arguments.makeIterator()
        while let argument = remaining.next() {
            switch argument {
            case "--host":
                host = remaining.next()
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
            case "--mirror":
                preferences.mode = .mirror
            case "--text":
                preferences.textSize = remaining.next().flatMap { Self.textSizes[$0] } ?? preferences.textSize
            default:
                continue
            }
        }
    }

    var target: ConnectionTarget {
        host.map { .host(ViewerEndpoint(host: $0, port: port)) } ?? .pairedPhones
    }
}

func reportMissingAccessibility() {
    guard !AccessibilityPermission.isGranted(promptingIfMissing: true) else {
        return
    }
    print("Accessibility permission is missing: touch input and window moves are ignored until this terminal app is allowed in System Settings > Privacy & Security > Accessibility. Streaming continues.")
}

@MainActor
func bindWindowShortcuts(of assembly: TenderAssembly) {
    do {
        try assembly.bindWindowShortcuts()
        print("control+option+command+right sends the focused window to Tender, control+option+command+left brings it back")
    } catch {
        print("window shortcuts unavailable: \(error)")
    }
}

@MainActor
func stream(_ options: StreamOptions) async -> Int32 {
    reportMissingAccessibility()
    let assembly = TenderAssembly(decorateLink: options.traces ? { TracingViewerLink(wrapping: $0) } : { $0 })
    reportPairingProblem(of: assembly)
    bindWindowShortcuts(of: assembly)
    print(options.host.map { "connecting to \($0):\(options.port)" } ?? "looking for paired phones")
    let run = Task {
        let connection = try await assembly.makeConnector().connect(to: options.target)
        print("connected to \(connection.phone.name) (\(connection.phone.id.hex)) \(RouteText.text(for: connection.route).lowercased())")
        let observer = PrintingSessionObserver(pairing: assembly.pairing, phone: connection.phone.id)
        let session = assembly.makeSession(on: connection.link, preferences: options.preferences, observer: observer)
        try await session.run(connection.events, displayName: TenderAssembly.displayName)
    }
    if let tickInterval = options.motionTickInterval {
        Task {
            await MotionTestWindow.showWhenDisplayAppears(named: TenderAssembly.displayName, tickInterval: tickInterval)
        }
    }
    let interrupt = InterruptHandler { run.cancel() }
    if let seconds = options.seconds {
        Task {
            try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            run.cancel()
        }
    }
    do {
        try await run.value
        withExtendedLifetime((interrupt, assembly)) {}
        print("viewer disconnected")
        return 0
    } catch {
        print("error=\(error.localizedDescription)")
        return 1
    }
}

@MainActor
func pair() async -> Int32 {
    let assembly = TenderAssembly()
    reportPairingProblem(of: assembly)
    let invitation = assembly.pairing.beginPairing()
    QRCode(encoding: invitation.uri)?.terminalLines().forEach { print($0) }
    print(invitation.uri)
    print("Open Tender on the phone and scan the code. Waiting for the phone, press control-C to stop.")
    fflush(stdout)
    let connector = assembly.makeConnector()
    let pairing = Task { () -> PairedPhone in
        while true {
            do {
                let connection = try await connector.connect(to: .pairedPhones)
                await PhoneIntroduction.read(connection, into: assembly.pairing)
                return assembly.pairing.phone(connection.phone.id) ?? connection.phone
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                try await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }
    let interrupt = InterruptHandler { pairing.cancel() }
    do {
        let phone = try await pairing.value
        withExtendedLifetime(interrupt) {}
        print("paired with \(phone.name) (\(phone.id.hex))")
        return 0
    } catch {
        assembly.pairing.endPairing()
        print("pairing stopped")
        return 1
    }
}

@MainActor
func listPhones() -> Int32 {
    let assembly = TenderAssembly()
    reportPairingProblem(of: assembly)
    print("this mac \(assembly.pairing.macID.hex)")
    for row in PairedPhoneRow.rows(for: assembly.pairing.phones, state: .idle, now: Date()) {
        print("\(row.id.hex)  \(row.name)  \(row.detail)")
    }
    return 0
}

@MainActor
func forget(_ arguments: [String]) -> Int32 {
    let assembly = TenderAssembly()
    guard let id = arguments.first.flatMap(DeviceID.init(hex:)), assembly.pairing.phone(id) != nil else {
        print("usage: tender-cli forget <phone id from tender-cli phones>")
        return 2
    }
    assembly.pairing.forget(id)
    reportPairingProblem(of: assembly)
    print("forgot \(id.hex)")
    return 0
}

@MainActor
func reportPairingProblem(of assembly: TenderAssembly) {
    if let problem = assembly.pairing.problem {
        print(problem)
    }
}

@MainActor
func record(_ options: RecordOptions) async -> Int32 {
    do {
        let sink = try AnnexBFileSink(url: options.output)
        let session = RecordingSession(
            display: CGVirtualDisplayAdapter(),
            source: ScreenCaptureFrameSource(),
            sink: sink
        )
        let displayID = try await session.start(named: TenderAssembly.displayName, geometry: foldUnfolded)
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

func runInApplication(_ command: @escaping @MainActor () async -> Int32) -> Never {
    Task { @MainActor in
        let code = await command()
        exit(code)
    }
    NSApplication.shared.run()
    exit(0)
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
    runInApplication { await stream(options) }
case "pair":
    runInApplication { await pair() }
case "phones":
    exit(listPhones())
case "forget":
    exit(forget(commandArguments))
default:
    print("usage: tender-cli record [--seconds N] [--output path.h264]")
    print("       tender-cli stream [--host IP] [--port 7420] [--seconds N] [--motion | --typing] [--trace] [--mirror] [--text larger | default | more-space]")
    print("       tender-cli pair")
    print("       tender-cli phones")
    print("       tender-cli forget <phone id>")
    exit(2)
}
