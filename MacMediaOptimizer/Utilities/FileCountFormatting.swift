import Foundation

enum FileCountFormatting {
    static func files(_ count: Int) -> String {
        count == 1 ? "1 file" : "\(count) files"
    }

    static func filesProcessed(_ count: Int) -> String {
        count == 1 ? "1 file processed" : "\(count) files processed"
    }
}
