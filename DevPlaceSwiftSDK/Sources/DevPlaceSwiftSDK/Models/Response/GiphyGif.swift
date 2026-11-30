import Foundation

public struct GiphyGif: Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let previewUrl: String
    public let originalUrl: String

    public init(
        id: String,
        title: String,
        previewUrl: String,
        originalUrl: String,
    ) {
        self.id = id
        self.title = title
        self.previewUrl = previewUrl
        self.originalUrl = originalUrl
    }
}

extension GiphyGif {
    struct CodingData: Decodable {
        let id: String
        let title: String
        let preview: Media
        let original: Media
    }

    struct Media: Decodable {
        let url: String
        let width: Int?
        let height: Int?
        let size: Int?
    }

    struct ListCodingData: Decodable {
        let results: [GiphyGif.CodingData]
    }
}

extension GiphyGif.CodingData {
    var decoded: GiphyGif {
        .init(
            id: id,
            title: title,
            previewUrl: preview.url,
            originalUrl: original.url,
        )
    }
}
