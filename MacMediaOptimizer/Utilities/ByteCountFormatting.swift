import Foundation

enum ByteCountFormatting {
    static func string(for bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func compactString(for bytes: Int64) -> String {
        string(for: bytes).replacingOccurrences(of: " ", with: "")
    }
}
