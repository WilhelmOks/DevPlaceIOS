import Foundation
import Observation
import DevPlaceSwiftSDK

struct NotificationSection: Identifiable {
    let label: String
    let items: [NotificationItem]

    var id: String { label }
}

struct NotificationItem: Identifiable {
    let id: String
    let notification: DevPlaceSwiftSDK.Notification
    let count: Int
    let unread: Bool
    let actors: [User]
}

extension NotificationsView {
    @Observable final class ViewModel {
        let api: DevPlaceApi

        var notifications: Notifications?
        var alertMessage: AlertMessage = .none()
        var isLoadingMore = false

        init(api: DevPlaceApi) {
            self.api = api
        }

        var groups: [NotificationGroup] {
            notifications?.groups ?? []
        }

        var sections: [NotificationSection] {
            groups
                .map { group in
                    NotificationSection(label: group.label, items: items(for: group))
                }
                .filter { !$0.items.isEmpty }
        }

        private func items(for group: NotificationGroup) -> [NotificationItem] {
            let eventItems = group.eventEntries.map { event in
                NotificationItem(
                    id: event.id,
                    notification: event.latest,
                    count: event.count,
                    unread: event.unread,
                    actors: event.actors,
                )
            }
            let entryItems = group.entries.map { entry in
                NotificationItem(
                    id: entry.id,
                    notification: entry,
                    count: 1,
                    unread: !entry.data.read,
                    actors: entry.actor.map { [$0] } ?? [],
                )
            }
            return eventItems + entryItems
        }

        func load() async {
            guard AppState.shared.isLoggedIn else {
                notifications = nil
                return
            }
            do {
                notifications = try await api.notifications()
            } catch {
                alertMessage = .presentedError(error)
            }
        }

        func refresh() async {
            guard AppState.shared.isLoggedIn else {
                notifications = nil
                return
            }
            do {
                notifications = try await api.notifications()
                await refreshUnreadCount()
            } catch {
                alertMessage = .presentedError(error)
            }
        }

        func refreshUnreadCount() async {
            await AppState.shared.loadUnreadNotificationCount(api: api)
        }

        func loadMore() async {
            guard !isLoadingMore, let cursor = notifications?.nextCursor else { return }
            isLoadingMore = true
            defer { isLoadingMore = false }
            do {
                let older = try await api.notifications(before: cursor)
                if let existing = notifications {
                    notifications = merged(existing, with: older)
                } else {
                    notifications = older
                }
            } catch {
                alertMessage = .presentedError(error)
            }
        }

        func open(notification: DevPlaceSwiftSDK.Notification) async -> NotificationRoute? {
            do {
                let result = try await api.openNotification(uid: notification.data.id)
                let route = route(for: notification, redirect: result.redirect)
                await load()
                await refreshUnreadCount()
                return route
            } catch {
                alertMessage = .presentedError(error)
                return nil
            }
        }

        private func route(for notification: DevPlaceSwiftSDK.Notification, redirect: String) -> NotificationRoute? {
            if notification.data.type == .message, let otherUser = notification.actor {
                return .conversation(otherUser)
            }
            if notification.data.type == .badge {
                return .ownProfile
            }
            if notification.data.type == .issue {
                if let url = URL(string: "https://devplace.net/issues/\(notification.data.relatedId)") {
                    return .web(url)
                }
                return nil
            }
            if let destination = postDestination(fromRedirect: redirect) {
                return .post(destination)
            }
            return nil
        }

        private func postDestination(fromRedirect redirect: String) -> PostDestination? {
            guard let slug = postSlug(from: redirect) else {
                return nil
            }
            let scrollToCommentId = commentUid(from: redirect).map { "comment:" + $0 }
            return PostDestination(slug: slug, scrollToCommentId: scrollToCommentId)
        }

        private func postSlug(from url: String) -> String? {
            guard let components = URLComponents(string: url) else { return nil }
            let segments = components.path.split(separator: "/").map(String.init)
            guard let postsIndex = segments.firstIndex(of: "posts"),
                  postsIndex + 1 < segments.count else {
                return nil
            }
            return segments[postsIndex + 1]
        }

        private func commentUid(from url: String) -> String? {
            guard let components = URLComponents(string: url) else { return nil }

            if let fragment = components.fragment, let uid = commentUid(fromToken: fragment) {
                return uid
            }

            let commentQueryNames = ["comment", "comment_id", "commentId", "comment_uid"]
            if let value = components.queryItems?.first(where: { commentQueryNames.contains($0.name) })?.value,
               !value.isEmpty {
                return value
            }

            let segments = components.path.split(separator: "/").map(String.init)
            if let commentsIndex = segments.firstIndex(of: "comments"), commentsIndex + 1 < segments.count {
                return segments[commentsIndex + 1]
            }

            return nil
        }

        private func commentUid(fromToken token: String) -> String? {
            let prefixes = ["comment-", "comment_", "comment:", "comment"]
            for prefix in prefixes where token.hasPrefix(prefix) {
                let uid = String(token.dropFirst(prefix.count))
                return uid.isEmpty ? nil : uid
            }
            return nil
        }

        func markRead(uid: String) async {
            notifications = applyingRead(uids: [uid])
            do {
                try await api.markNotificationRead(uid: uid)
                await refreshUnreadCount()
            } catch {
                alertMessage = .presentedError(error)
                await load()
            }
        }

        func markAllRead() async {
            let entryUids = groups.flatMap { $0.entries }.map { $0.data.id }
            let eventUids = groups.flatMap { $0.eventEntries }.map { $0.latest.data.id }
            let allUids = Set(entryUids + eventUids)
            notifications = applyingRead(uids: allUids)
            do {
                try await api.markAllNotificationsRead()
                await refreshUnreadCount()
            } catch {
                alertMessage = .presentedError(error)
                await load()
            }
        }

        private func merged(_ existing: Notifications, with older: Notifications) -> Notifications {
            var groups = existing.groups
            for group in older.groups {
                if let index = groups.firstIndex(where: { $0.label == group.label }) {
                    groups[index] = NotificationGroup(
                        label: group.label,
                        entries: groups[index].entries + group.entries,
                        eventEntries: groups[index].eventEntries + group.eventEntries,
                    )
                } else {
                    groups.append(group)
                }
            }
            return deduplicated(Notifications(groups: groups, grouping: existing.grouping, nextCursor: older.nextCursor))
        }

        private func deduplicated(_ notifications: Notifications) -> Notifications {
            var seenIds: Set<String> = []
            var seenKeys: Set<String> = []
            var duplicateIds: [String] = []
            let groups = notifications.groups.map { group in
                let uniqueEntries = group.entries.filter { entry in
                    let id = entry.data.id
                    guard seenIds.insert(id).inserted else {
                        duplicateIds.append(id)
                        return false
                    }
                    return true
                }
                let uniqueEventEntries = group.eventEntries.filter { event in
                    seenKeys.insert(event.key).inserted
                }
                return NotificationGroup(
                    label: group.label,
                    entries: uniqueEntries,
                    eventEntries: uniqueEventEntries,
                )
            }
            if !duplicateIds.isEmpty {
                dlog("Dropped duplicate notification IDs while loading more (backend pagination bug — report to backend team): \(duplicateIds.joined(separator: ", "))")
            }
            return Notifications(
                groups: groups.filter { !($0.entries.isEmpty && $0.eventEntries.isEmpty) },
                grouping: notifications.grouping,
                nextCursor: notifications.nextCursor,
            )
        }

        private func applyingRead(uids: Set<String>) -> Notifications? {
            guard let notifications else { return nil }
            let groups = notifications.groups.map { group in
                NotificationGroup(
                    label: group.label,
                    entries: group.entries.map { markingRead($0, uids: uids) },
                    eventEntries: group.eventEntries.map { event in
                        guard uids.contains(event.latest.data.id), event.unread else {
                            return event
                        }
                        return NotificationEventEntry(
                            key: event.key,
                            count: event.count,
                            unread: false,
                            actors: event.actors,
                            latest: markingRead(event.latest, uids: uids),
                        )
                    },
                )
            }
            return Notifications(groups: groups, grouping: notifications.grouping, nextCursor: notifications.nextCursor)
        }

        private func markingRead(_ notification: DevPlaceSwiftSDK.Notification, uids: Set<String>) -> DevPlaceSwiftSDK.Notification {
            guard uids.contains(notification.data.id), !notification.data.read else {
                return notification
            }
            return DevPlaceSwiftSDK.Notification(
                data: .init(
                    id: notification.data.id,
                    type: notification.data.type,
                    message: notification.data.message,
                    read: true,
                    relatedId: notification.data.relatedId,
                    targetUrl: notification.data.targetUrl,
                    createdAt: notification.data.createdAt,
                ),
                actor: notification.actor,
            )
        }
    }
}
