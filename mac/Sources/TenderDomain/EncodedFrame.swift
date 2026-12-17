import Foundation

public struct EncodedFrame: Equatable, Sendable {
    public let payload: Data
    public let isKeyframe: Bool
    public let presentationTime: TimeInterval
    public let repeatsPreviousImage: Bool

    public init(payload: Data, isKeyframe: Bool, presentationTime: TimeInterval, repeatsPreviousImage: Bool = false) {
        self.payload = payload
        self.isKeyframe = isKeyframe
        self.presentationTime = presentationTime
        self.repeatsPreviousImage = repeatsPreviousImage
    }
}
