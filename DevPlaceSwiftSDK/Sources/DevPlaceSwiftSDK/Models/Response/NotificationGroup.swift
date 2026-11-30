public struct NotificationGroup: Hashable, Sendable {
    public let label: String
    public let entries: [Notification]
    public let eventEntries: [NotificationEventEntry]

    public init(
        label: String,
        entries: [Notification],
        eventEntries: [NotificationEventEntry],
    ) {
        self.label = label
        self.entries = entries
        self.eventEntries = eventEntries
    }
}

extension NotificationGroup {
    struct CodingData: Decodable {
        let label: String
        let entries: [Notification.CodingData]?
        let event_entries: [NotificationEventEntry.CodingData]?
    }
}

extension NotificationGroup.CodingData {
    var decoded: NotificationGroup {
        .init(
            label: label,
            entries: (entries ?? []).map(\.decoded),
            eventEntries: (event_entries ?? []).map(\.decoded),
        )
    }
}
