import Foundation
import DevPlaceSwiftSDK

extension Notifications {
    static var mock: Self {
        .init(
            groups: [
                .init(
                    label: "Today",
                    entries: [],
                    eventEntries: [
                        .init(
                            key: "message\u{1F}u2\u{1F}/messages?with_uid=u2",
                            count: 1,
                            unread: true,
                            actors: [.mock2],
                            latest: .init(
                                data: .init(
                                    id: "n0",
                                    type: .message,
                                    message: "null_void sent you a message",
                                    read: false,
                                    relatedId: "u2",
                                    targetUrl: "/messages?with_uid=u2",
                                    createdAt: Date().addingTimeInterval(-60 * 3),
                                ),
                                actor: .mock2,
                            ),
                        ),
                        .init(
                            key: "reply\u{1F}u1\u{1F}/posts/shipping-the-new-build-system",
                            count: 3,
                            unread: true,
                            actors: [.mock, .mock2],
                            latest: .init(
                                data: .init(
                                    id: "n1",
                                    type: .reply,
                                    message: "cheeze_on_wheels and 2 others replied to your comment",
                                    read: false,
                                    relatedId: "p1",
                                    targetUrl: "/posts/shipping-the-new-build-system#comment-c6",
                                    createdAt: Date().addingTimeInterval(-60 * 8),
                                ),
                                actor: .mock,
                            ),
                        ),
                        .init(
                            key: "mention\u{1F}u1\u{1F}/posts/a-post-with-several-attachments",
                            count: 1,
                            unread: false,
                            actors: [.mock],
                            latest: .init(
                                data: .init(
                                    id: "n2",
                                    type: .mention,
                                    message: "cheeze_on_wheels mentioned you",
                                    read: true,
                                    relatedId: "c6",
                                    targetUrl: "/posts/a-post-with-several-attachments#comment-c6",
                                    createdAt: Date().addingTimeInterval(-60 * 47),
                                ),
                                actor: .mock,
                            ),
                        ),
                    ],
                ),
                .init(
                    label: "Earlier",
                    entries: [
                        .init(
                            data: .init(
                                id: "n3",
                                type: nil,
                                message: "null_void started following you",
                                read: true,
                                relatedId: "u2",
                                targetUrl: "/users/null_void",
                                createdAt: Date().addingTimeInterval(-60 * 60 * 26),
                            ),
                            actor: .mock2,
                        ),
                        .init(
                            data: .init(
                                id: "n4",
                                type: .vote,
                                message: "cheeze_on_wheels upvoted your comment",
                                read: true,
                                relatedId: "c1",
                                targetUrl: "/posts/late-night-refactor",
                                createdAt: Date().addingTimeInterval(-60 * 60 * 24 * 4),
                            ),
                            actor: .mock,
                        ),
                    ],
                    eventEntries: [],
                ),
            ],
            grouping: true,
            nextCursor: nil,
        )
    }
}
