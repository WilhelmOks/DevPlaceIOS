import Foundation

public struct NotificationEventEntry: Hashable, Sendable, Identifiable {
    public var id: String { "notification_event:" + key }
    public let key: String
    public let count: Int
    public let unread: Bool
    public let actors: [User]
    public let latest: Notification

    public init(
        key: String,
        count: Int,
        unread: Bool,
        actors: [User],
        latest: Notification,
    ) {
        self.key = key
        self.count = count
        self.unread = unread
        self.actors = actors
        self.latest = latest
    }
}

extension NotificationEventEntry {
    struct CodingData: Decodable {
        let key: String
        let count: Int
        let unread: Bool
        let actors: [User.CodingData]
        let latest: Notification.CodingData
    }
}

extension NotificationEventEntry.CodingData {
    var decoded: NotificationEventEntry {
        .init(
            key: key,
            count: count,
            unread: unread,
            actors: actors.map(\.decoded),
            latest: latest.decoded,
        )
    }
}
