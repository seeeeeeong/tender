struct FrameGate {
    enum Admission: Equatable {
        case send
        case drop
    }

    struct Completion: Equatable {
        let requestKeyframe: Bool
        let droppedFrames: Int
    }

    private let maxInFlight: Int
    private var inFlight = 0
    private var awaitingKeyframe = false
    private var keyframeRequested = false
    private var droppedSinceRequest = 0

    init(maxInFlight: Int) {
        self.maxInFlight = maxInFlight
    }

    mutating func admit(isKeyframe: Bool) -> Admission {
        if inFlight >= maxInFlight {
            awaitingKeyframe = true
            keyframeRequested = false
            droppedSinceRequest += 1
            return .drop
        }
        if awaitingKeyframe && !isKeyframe {
            droppedSinceRequest += 1
            return .drop
        }
        if isKeyframe {
            awaitingKeyframe = false
        }
        inFlight += 1
        return .send
    }

    mutating func complete() -> Completion {
        inFlight = max(0, inFlight - 1)
        guard awaitingKeyframe, inFlight == 0, !keyframeRequested else {
            return Completion(requestKeyframe: false, droppedFrames: 0)
        }
        keyframeRequested = true
        defer { droppedSinceRequest = 0 }
        return Completion(requestKeyframe: true, droppedFrames: droppedSinceRequest)
    }
}
