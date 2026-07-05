import CoreGraphics

enum ShelfTileLayout {
    static let width: CGFloat = 220
    static let height: CGFloat = width * 3 / 4
    static let cornerRadius: CGFloat = 16
    static let spacing: CGFloat = 12
    static let runningControlInset: CGFloat = 8
    static let completedControlInset: CGFloat = 10

    static func shelfContentSize(for slotCount: Int) -> CGSize {
        switch slotCount {
        case 2:
            return CGSize(width: width * 1.7, height: height)
        case 4:
            return CGSize(width: width * 1.7, height: height)
        default:
            return CGSize(width: width, height: height)
        }
    }
}
