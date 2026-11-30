import Foundation

public struct Notifications: Hashable, Sendable {
    public let groups: [NotificationGroup]
    public let grouping: Bool
    public let nextCursor: Date?

    public init(
        groups: [NotificationGroup],
        grouping: Bool,
        nextCursor: Date?,
    ) {
        self.groups = groups
        self.grouping = grouping
        self.nextCursor = nextCursor
    }
}

extension Notifications {
    struct CodingData: Decodable {
        let notification_groups: [NotificationGroup.CodingData]
        let grouping: Bool?
        let next_cursor: Date?
    }
}

extension Notifications.CodingData {
    var decoded: Notifications {
        .init(
            groups: notification_groups.map(\.decoded),
            grouping: grouping ?? false,
            nextCursor: next_cursor,
        )
    }
}
