import CryptoKit
import Foundation

public enum SealingDirection: UInt8, Sendable {
    case macToPhone = 0x01
    case phoneToMac = 0x02
}

public enum SealedChannelError: Error, Equatable {
    case unexpectedCounter(expected: UInt64, received: UInt64)
    case authenticationFailed
    case notSealed
    case counterExhausted
}

public struct MessageSealer: Sendable {
    private let key: SymmetricKey
    private let direction: SealingDirection
    private var counter: UInt64

    public init(key: Data, direction: SealingDirection, counter: UInt64 = 0) {
        self.key = SymmetricKey(data: key)
        self.direction = direction
        self.counter = counter
    }

    public mutating func seal(_ message: TenderMessage) throws -> TenderMessage {
        guard counter < UInt64.max else {
            throw SealedChannelError.counterExhausted
        }
        let nonce = try SealedNonce.make(direction: direction, counter: counter)
        let box = try AES.GCM.seal(MessageEncoder.encode(message), using: key, nonce: nonce)
        defer { counter += 1 }
        return .sealed(counter: counter, ciphertext: box.ciphertext, tag: box.tag)
    }
}

public struct MessageOpener: Sendable {
    private let key: SymmetricKey
    private let direction: SealingDirection
    private var counter: UInt64

    public init(key: Data, direction: SealingDirection, counter: UInt64 = 0) {
        self.key = SymmetricKey(data: key)
        self.direction = direction
        self.counter = counter
    }

    public mutating func open(_ message: TenderMessage) throws -> TenderMessage? {
        guard case let .sealed(received, ciphertext, tag) = message else {
            throw SealedChannelError.notSealed
        }
        guard received == counter, counter < UInt64.max else {
            throw SealedChannelError.unexpectedCounter(expected: counter, received: received)
        }
        let plaintext: Data
        do {
            let box = try AES.GCM.SealedBox(
                nonce: SealedNonce.make(direction: direction, counter: received),
                ciphertext: ciphertext,
                tag: tag
            )
            plaintext = try AES.GCM.open(box, using: key)
        } catch {
            throw SealedChannelError.authenticationFailed
        }
        counter += 1
        return try MessageDecoder.decodeSingle(plaintext)
    }
}

enum SealedNonce {
    static func make(direction: SealingDirection, counter: UInt64) throws -> AES.GCM.Nonce {
        var writer = ByteWriter()
        writer.write(direction.rawValue)
        writer.write(Data([0, 0, 0]))
        writer.write(counter)
        return try AES.GCM.Nonce(data: writer.data)
    }
}
