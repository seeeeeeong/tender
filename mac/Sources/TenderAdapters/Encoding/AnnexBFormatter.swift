import Foundation

enum AnnexBFormatterError: Error, Equatable {
    case truncatedLengthPrefix(offset: Int)
    case truncatedUnit(offset: Int, declaredLength: Int)
}

enum AnnexBFormatter {
    static let startCode = Data([0x00, 0x00, 0x00, 0x01])

    static func format(lengthPrefixed units: Data, parameterSets: [Data], lengthSize: Int = 4) throws -> Data {
        var output = Data()
        for parameterSet in parameterSets {
            output.append(startCode)
            output.append(parameterSet)
        }
        let bytes = [UInt8](units)
        var offset = 0
        while offset < bytes.count {
            guard offset + lengthSize <= bytes.count else {
                throw AnnexBFormatterError.truncatedLengthPrefix(offset: offset)
            }
            let length = bytes[offset..<offset + lengthSize].reduce(0) { ($0 << 8) | Int($1) }
            let unitStart = offset + lengthSize
            guard unitStart + length <= bytes.count else {
                throw AnnexBFormatterError.truncatedUnit(offset: offset, declaredLength: length)
            }
            output.append(startCode)
            output.append(contentsOf: bytes[unitStart..<unitStart + length])
            offset = unitStart + length
        }
        return output
    }
}
