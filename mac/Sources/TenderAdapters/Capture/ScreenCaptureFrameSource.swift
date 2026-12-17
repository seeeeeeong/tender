import CoreMedia
import Foundation
import ScreenCaptureKit
import TenderDomain

public enum ScreenCaptureError: Error, Equatable {
    case displayNotShareable(DisplayID)
}

public final class ScreenCaptureFrameSource: NSObject, FrameSourcePort, SCStreamOutput {
    private static let displayLookupAttempts = 20
    private static let displayLookupInterval: UInt64 = 250_000_000

    private let settings: H264EncoderSettings
    private let sampleQueue = DispatchQueue(label: "tender.capture.samples")
    private var stream: SCStream?
    private var encoder: VideoToolboxH264Encoder?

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
        sampleQueue.sync { self.encoder = encoder }
        try await stream.startCapture()
        self.stream = stream
    }

    public func stop() async {
        try? await stream?.stopCapture()
        stream = nil
        sampleQueue.sync {
            encoder?.finish()
            encoder = nil
        }
    }

    public func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              Self.isCompleteFrame(sampleBuffer),
              let pixelBuffer = sampleBuffer.imageBuffer else {
            return
        }
        encoder?.encode(pixelBuffer, at: sampleBuffer.presentationTimeStamp)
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
        configuration.queueDepth = 3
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
