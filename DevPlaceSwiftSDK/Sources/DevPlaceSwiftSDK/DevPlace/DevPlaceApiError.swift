/// Represents an error coming directly from the DevPlace API.
public struct DevPlaceApiError: Swift.Error {
    public let message: String
    public let isSpecific: Bool
}

public extension DevPlaceApiError {
    struct CodingData: Decodable, Swift.Error {
        let error: ErrorPayload
        let messages: [String]?

        enum ErrorPayload: Decodable {
            case text(String)
            case detail(Detail)

            struct Detail: Decodable {
                let status: Int?
                let message: String?
                let errors: [String]?
            }

            public init(from decoder: Decoder) throws {
                let container = try decoder.singleValueContainer()

                if let text = try? container.decode(String.self) {
                    self = .text(text)
                } else {
                    self = .detail(try container.decode(Detail.self))
                }
            }
        }
    }
}

public extension DevPlaceApiError.CodingData {
    var decoded: DevPlaceApiError {
        if let specificMessage {
            return .init(message: specificMessage, isSpecific: true)
        } else {
            return .init(message: "Something went wrong. Please try again.", isSpecific: false)
        }
    }

    private var specificMessage: String? {
        switch error {
        case .detail(let detail):
            return detail.message ?? detail.errors?.first ?? messages?.first
        case .text(let text):
            return messages?.first ?? text
        }
    }
}
