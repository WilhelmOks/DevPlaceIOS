public struct ReportReason: Hashable, Sendable, Identifiable {
    public let key: String
    public let label: String

    public var id: String { key }

    public init(
        key: String,
        label: String,
    ) {
        self.key = key
        self.label = label
    }
}

extension ReportReason {
    struct CodingData: Decodable {
        let key: String
        let label: String
    }

    struct ListCodingData: Decodable {
        let reasons: [ReportReason.CodingData]
    }
}

extension ReportReason.CodingData {
    var decoded: ReportReason {
        .init(
            key: key,
            label: label,
        )
    }
}
