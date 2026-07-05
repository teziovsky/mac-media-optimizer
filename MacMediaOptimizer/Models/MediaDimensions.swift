import Foundation

struct MediaDimensions: Equatable, Codable, Sendable {
    let width: Int
    let height: Int

    var displayString: String {
        "\(width)×\(height)"
    }
}
