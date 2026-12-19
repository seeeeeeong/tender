import CoreFoundation

enum UnicodeChunks {
    static let maxUTF16Length = 20

    static func split(_ text: String, maxUTF16Length: Int = maxUTF16Length) -> [[UniChar]] {
        var chunks: [[UniChar]] = []
        var current: [UniChar] = []
        for character in text {
            let units = Array(String(character).utf16)
            if !current.isEmpty && current.count + units.count > maxUTF16Length {
                chunks.append(current)
                current = []
            }
            current.append(contentsOf: units)
        }
        if !current.isEmpty {
            chunks.append(current)
        }
        return chunks
    }
}
