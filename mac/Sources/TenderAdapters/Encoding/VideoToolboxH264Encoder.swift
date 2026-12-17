import CoreMedia
import Foundation
import TenderDomain
import VideoToolbox

public enum H264EncoderError: Error, Equatable {
    case sessionCreationFailed(OSStatus)
    case propertyRejected(String, OSStatus)
}

final class VideoToolboxH264Encoder {
    private let session: VTCompressionSession
    private let deliver: @Sendable (EncodedFrame) -> Void

    init(
        width: Int,
        height: Int,
        settings: H264EncoderSettings,
        deliver: @escaping @Sendable (EncodedFrame) -> Void
    ) throws {
        var created: VTCompressionSession?
        let specification = [kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true] as CFDictionary
        let status = VTCompressionSessionCreate(
            allocator: nil,
            width: Int32(width),
            height: Int32(height),
            codecType: kCMVideoCodecType_H264,
            encoderSpecification: specification,
            imageBufferAttributes: nil,
            compressedDataAllocator: nil,
            outputCallback: nil,
            refcon: nil,
            compressionSessionOut: &created
        )
        guard status == noErr, let created else {
            throw H264EncoderError.sessionCreationFailed(status)
        }
        session = created
        self.deliver = deliver
        try configure(settings)
        VTCompressionSessionPrepareToEncodeFrames(session)
    }

    func encode(_ pixelBuffer: CVPixelBuffer, at time: CMTime, forceKeyframe: Bool, repeatsPreviousImage: Bool) {
        let properties = forceKeyframe ? [kVTEncodeFrameOptionKey_ForceKeyFrame: kCFBooleanTrue] as CFDictionary : nil
        VTCompressionSessionEncodeFrame(
            session,
            imageBuffer: pixelBuffer,
            presentationTimeStamp: time,
            duration: .invalid,
            frameProperties: properties,
            infoFlagsOut: nil
        ) { [deliver] status, _, sampleBuffer in
            guard status == noErr,
                  let sampleBuffer,
                  let frame = Self.encodedFrame(from: sampleBuffer, repeatsPreviousImage: repeatsPreviousImage) else {
                return
            }
            deliver(frame)
        }
    }

    func finish() {
        VTCompressionSessionCompleteFrames(session, untilPresentationTimeStamp: .invalid)
        VTCompressionSessionInvalidate(session)
    }

    private func configure(_ settings: H264EncoderSettings) throws {
        let properties: [(CFString, CFTypeRef)] = [
            (kVTCompressionPropertyKey_RealTime, kCFBooleanTrue),
            (kVTCompressionPropertyKey_ProfileLevel, kVTProfileLevel_H264_ConstrainedHigh_AutoLevel),
            (kVTCompressionPropertyKey_AllowFrameReordering, kCFBooleanFalse),
            (kVTCompressionPropertyKey_AverageBitRate, settings.averageBitRate as CFNumber),
            (kVTCompressionPropertyKey_ExpectedFrameRate, settings.expectedFrameRate as CFNumber),
            (kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration, settings.maxKeyframeIntervalSeconds as CFNumber),
        ]
        for (key, value) in properties {
            let status = VTSessionSetProperty(session, key: key, value: value)
            guard status == noErr else {
                throw H264EncoderError.propertyRejected(key as String, status)
            }
        }
    }

    private static func encodedFrame(from sampleBuffer: CMSampleBuffer, repeatsPreviousImage: Bool) -> EncodedFrame? {
        guard let dataBuffer = sampleBuffer.dataBuffer,
              let units = try? dataBuffer.dataBytes() else {
            return nil
        }
        let isKeyframe = isSyncSample(sampleBuffer)
        let parameterSets = isKeyframe ? parameterSets(of: sampleBuffer) : []
        guard let payload = try? AnnexBFormatter.format(lengthPrefixed: units, parameterSets: parameterSets) else {
            return nil
        }
        return EncodedFrame(
            payload: payload,
            isKeyframe: isKeyframe,
            presentationTime: sampleBuffer.presentationTimeStamp.seconds,
            repeatsPreviousImage: repeatsPreviousImage
        )
    }

    private static func isSyncSample(_ sampleBuffer: CMSampleBuffer) -> Bool {
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false)
            as? [[CFString: Any]],
            let first = attachments.first else {
            return true
        }
        return (first[kCMSampleAttachmentKey_NotSync] as? Bool) != true
    }

    private static func parameterSets(of sampleBuffer: CMSampleBuffer) -> [Data] {
        guard let format = sampleBuffer.formatDescription else {
            return []
        }
        var count = 0
        CMVideoFormatDescriptionGetH264ParameterSetAtIndex(
            format,
            parameterSetIndex: 0,
            parameterSetPointerOut: nil,
            parameterSetSizeOut: nil,
            parameterSetCountOut: &count,
            nalUnitHeaderLengthOut: nil
        )
        return (0..<count).compactMap { index in
            var pointer: UnsafePointer<UInt8>?
            var size = 0
            let status = CMVideoFormatDescriptionGetH264ParameterSetAtIndex(
                format,
                parameterSetIndex: index,
                parameterSetPointerOut: &pointer,
                parameterSetSizeOut: &size,
                parameterSetCountOut: nil,
                nalUnitHeaderLengthOut: nil
            )
            guard status == noErr, let pointer else {
                return nil
            }
            return Data(bytes: pointer, count: size)
        }
    }
}
