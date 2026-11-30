import Foundation

public struct GiphyStatus: Hashable, Sendable {
    public let configured: Bool

    public init(configured: Bool) {
        self.configured = configured
    }
}

extension GiphyStatus {
    struct CodingData: Decodable {
        let configured: Bool
    }
}

extension GiphyStatus.CodingData {
    var decoded: GiphyStatus {
        .init(configured: configured)
    }
}
