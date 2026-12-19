import CoreMedia
import Foundation
import ScreenCaptureKit
import TenderDomain

public enum ScreenCaptureError: Error, Equatable {
    case displayNotShareable(DisplayID)
}

extension ScreenCaptureError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .displayNotShareable:
            return "The Tender display cannot be captured; check the Screen Recording permission"
        }
    }
}

public final class ScreenCaptureFrameSource: NSObject, FrameSourcePort, SCStreamOutput {
    private static let displayLookupAttempts = 20
    private static let displayLookupInterval: UInt64 = 250_000_000
    private static let decoderFlushFrames = 2
    private static let idleBeforeFlush: DispatchTimeInterval = .milliseconds(20)
    private static let decoderFlushInterval: DispatchTimeInterval = .milliseconds(16)

    private let settings: H264EncoderSettings
    private let sampleQueue = DispatchQueue(label: "tender.capture.samples")
    private var stream: SCStream?
    private var encoder: VideoToolboxH264Encoder?
    private var lastPixelBuffer: CVPixelBuffer?
    private var keyframePending = false
    private var frameGeneration = 0

    public init(settings: H264EncoderSettings = .interactive) {
        self.settings = settings
    }

    public func start(
        display: DisplayID,
        geometry: DisplayGeometry,
        deliver: @escaping @Sendable (EncodedFrame) -> Void
    ) async throws {
        let shareableDisplay = try await Self.lookUp(display)
        let encoder = try VideoToolboxH264Encoder(
            width: geometry.widthPixels,
            height: geometry.heightPixels,
            settings: settings,
            deliver: deliver
        )
        let stream = SCStream(
            filter: SCContentFilter(display: shareableDisplay, excludingWindows: []),
            configuration: Self.configuration(for: geometry, frameRate: settings.expectedFrameRate),
            delegate: nil
        )
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: sampleQueue)
        sampleQueue.sync {
            self.encoder = encoder
            lastPixelBuffer = nil
            keyframePending = false
        }
        try await stream.startCapture()
        self.stream = stream
    }

    public func requestKeyframe() {
        sampleQueue.async { [self] in
            guard let encoder, let lastPixelBuffer else {
                keyframePending = true
                return
            }
            keyframePending = false
            encode(lastPixelBuffer, with: encoder, at: Self.hostTime(), forceKeyframe: true)
        }
    }

    private func encode(
        _ pixelBuffer: CVPixelBuffer,
        with encoder: VideoToolboxH264Encoder,
        at time: CMTime,
        forceKeyframe: Bool
    ) {
        lastPixelBuffer = pixelBuffer
        frameGeneration += 1
        encoder.encode(pixelBuffer, at: time, forceKeyframe: forceKeyframe, repeatsPreviousImage: false)
        scheduleDecoderFlush(after: Self.idleBeforeFlush, remaining: Self.decoderFlushFrames, generation: frameGeneration)
    }

    private func scheduleDecoderFlush(after delay: DispatchTimeInterval, remaining: Int, generation: Int) {
        guard remaining > 0 else {
            return
        }
        sampleQueue.asyncAfter(deadline: .now() + delay) { [self] in
            guard generation == frameGeneration, let encoder, let lastPixelBuffer else {
                return
            }
            encoder.encode(lastPixelBuffer, at: Self.hostTime(), forceKeyframe: false, repeatsPreviousImage: true)
            scheduleDecoderFlush(after: Self.decoderFlushInterval, remaining: remaining - 1, generation: generation)
        }
    }

    private static func hostTime() -> CMTime {
        CMClockGetTime(CMClockGetHostTimeClock())
    }

    public func stop() async {
        try? await stream?.stopCapture()
        stream = nil
        sampleQueue.sync {
            encoder?.finish()
            encoder = nil
            lastPixelBuffer = nil
        }
    }

    public func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              Self.isCompleteFrame(sampleBuffer),
              let pixelBuffer = sampleBuffer.imageBuffer else {
            return
        }
        guard let encoder else {
            return
        }
        encode(pixelBuffer, with: encoder, at: sampleBuffer.presentationTimeStamp, forceKeyframe: keyframePending)
        keyframePending = false
    }

    private static func lookUp(_ display: DisplayID) async throws -> SCDisplay {
        for _ in 0..<displayLookupAttempts {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            if let match = content.displays.first(where: { $0.displayID == display.rawValue }) {
                return match
            }
            try await Task.sleep(nanoseconds: displayLookupInterval)
        }
        throw ScreenCaptureError.displayNotShareable(display)
    }

    private static func configuration(for geometry: DisplayGeometry, frameRate: Int) -> SCStreamConfiguration {
        let configuration = SCStreamConfiguration()
        configuration.width = geometry.widthPixels
        configuration.height = geometry.heightPixels
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(frameRate))
        configuration.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        configuration.queueDepth = 4
        configuration.showsCursor = true
        return configuration
    }

    private static func isCompleteFrame(_ sampleBuffer: CMSampleBuffer) -> Bool {
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false)
            as? [[SCStreamFrameInfo: Any]],
            let rawStatus = attachments.first?[.status] as? Int,
            let status = SCFrameStatus(rawValue: rawStatus) else {
            return false
        }
        return status == .complete
    }
}
