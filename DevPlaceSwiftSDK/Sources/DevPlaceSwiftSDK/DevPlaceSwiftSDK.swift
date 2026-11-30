import Foundation
import KreeRequest

public struct DevPlaceRequest: Sendable {
    let request: KreeRequest
    let backend = DevPlaceBackend()
    let ignoreCertificateErrors: Bool

    enum ContentTypeKind {
        case urlEncoded
        case jsonBody
        case multipartFormData(boundary: String)
    }

    public init(requestLogger: Logger, ignoreCertificateErrors: Bool = false) {
        self.ignoreCertificateErrors = ignoreCertificateErrors
        self.request = KreeRequest(encoder: .devPlace, decoder: .devPlace, logger: requestLogger)
    }

    private func makeConfig(
        _ method: KreeRequest.Method,
        path: String,
        urlParameters: [String: String] = [:],
        headers: [String: String] = [:],
        contentType: ContentTypeKind = .urlEncoded,
        token: AuthToken? = nil
    ) -> KreeRequest.Config {
        var urlParameters = urlParameters

        var headers = headers

        if let token {
            headers["Authorization"] = "Bearer \(token.accessToken)"
        }

        headers["Accept"] = "application/json"

        switch contentType {
        case .urlEncoded:
            headers["Content-Type"] = "application/x-www-form-urlencoded"
        case .jsonBody:
            headers["Content-Type"] = "application/json"
        case .multipartFormData(let boundary):
            headers["Content-Type"] = "multipart/form-data; boundary=\(boundary)"
        }

        return .init(
            method: method,
            backend: backend,
            path: path,
            urlParameters: urlParameters,
            headers: headers,
            ignoreCertificateErrors: ignoreCertificateErrors
        )
    }
}

public extension DevPlaceRequest {
    private typealias ApiError = DevPlaceApiError.CodingData

    // MARK: - Auth

    func getAuthToken(email: String, password: String) async throws -> AuthToken {
        struct Body: Encodable {
            let email: String
            let password: String
        }

        let config = makeConfig(.post, path: "auth/token", contentType: .jsonBody)
        let body = Body(email: email, password: password)
        let response: AuthToken.CodingData = try await request.requestJson(config: config, json: body, apiError: ApiError.self)
        return response.decoded
    }

    func signUp(
        username: String,
        email: String,
        password: String,
        confirmPassword: String,
        birthDate: Date,
        acceptTerms: Bool
    ) async throws {
        struct Body: Encodable {
            let username: String
            let email: String
            let password: String
            let confirm_password: String
            let birth_date: String
            let accept_terms: String
        }

        let config = makeConfig(.post, path: "auth/signup", contentType: .jsonBody)
        let body = Body(
            username: username,
            email: email,
            password: password,
            confirm_password: confirmPassword,
            birth_date: DateFormatter.devPlaceBirthDate.string(from: birthDate),
            accept_terms: acceptTerms ? "on" : "off"
        )
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    func forgotPassword(email: String) async throws {
        struct Body: Encodable {
            let email: String
        }

        let config = makeConfig(.post, path: "auth/forgot-password", contentType: .jsonBody)
        let body = Body(email: email)
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    func resetPassword(resetToken: String, password: String, confirmPassword: String) async throws {
        struct Body: Encodable {
            let password: String
            let confirm_password: String
        }

        let config = makeConfig(.post, path: "auth/reset-password/\(resetToken)", contentType: .jsonBody)
        let body = Body(password: password, confirm_password: confirmPassword)
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    // MARK: - Feed

    func getFeed(
        tab: String? = nil,
        topic: String? = nil,
        search: String? = nil,
        before: Date? = nil,
        token: AuthToken?
    ) async throws -> Feed {
        var parameters: [String: String] = [:]
        if let tab { parameters["tab"] = tab }
        if let topic { parameters["topic"] = topic }
        if let search { parameters["search"] = search }
        if let before { parameters["before"] = before.formatted(.iso8601) }
        let config = makeConfig(.get, path: "feed", urlParameters: parameters, token: token)
        let response: Feed.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    // MARK: - Posts

    func getPost(slug: String, token: AuthToken?) async throws -> PostDetail {
        let config = makeConfig(.get, path: "posts/\(slug)", token: token)
        let response: PostDetail.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func createPost(
        title: String?,
        topic: PostTopic?,
        content: String,
        attachments: [UploadResponse] = [],
        pollQuestion: String? = nil,
        pollOptions: [String] = [],
        projectLink: String? = nil,
        token: AuthToken
    ) async throws {
        struct Body: Encodable {
            let title: String?
            let topic: String?
            let content: String
            let attachment_uids: [String]
            let poll_question: String?
            let poll_options: [String]
            let project_uid: String?
        }

        let config = makeConfig(.post, path: "posts/create", contentType: .jsonBody, token: token)
        let body = Body(
            title: title,
            topic: topic?.rawValue,
            content: content,
            attachment_uids: attachments.map(\.id),
            poll_question: pollQuestion,
            poll_options: pollOptions,
            project_uid: projectLink,
        )
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    func editPost(
        slug: String,
        title: String,
        topic: PostTopic,
        content: String,
        projectLink: String,
        token: AuthToken
    ) async throws {
        struct Body: Encodable {
            let title: String
            let topic: String
            let content: String
            let project_uid: String
        }

        let config = makeConfig(.post, path: "posts/edit/\(slug)", contentType: .jsonBody, token: token)
        let body = Body(
            title: title,
            topic: topic.rawValue,
            content: content,
            project_uid: projectLink,
        )
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    func deletePost(slug: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "posts/delete/\(slug)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    // MARK: - Comments

    func createComment(targetType: TargetType, targetId: String, content: String, parentId: String?, attachments: [UploadResponse] = [], token: AuthToken) async throws {
        struct Body: Encodable {
            let target_type: String
            let target_uid: String
            let content: String
            let parent_uid: String?
            let attachment_uids: [String]
        }

        let config = makeConfig(.post, path: "comments/create", contentType: .jsonBody, token: token)
        let body = Body(
            target_type: targetType.rawValue,
            target_uid: targetId,
            content: content,
            parent_uid: parentId,
            attachment_uids: attachments.map(\.id),
        )
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    func editComment(uid: String, content: String, token: AuthToken) async throws {
        struct Body: Encodable {
            let content: String
        }

        let config = makeConfig(.post, path: "comments/edit/\(uid)", contentType: .jsonBody, token: token)
        let body = Body(content: content)
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    func deleteComment(uid: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "comments/delete/\(uid)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    // MARK: - Projects

    func getProjects(
        tab: String? = nil,
        search: String? = nil,
        projectType: String? = nil,
        before: Date? = nil,
        token: AuthToken?
    ) async throws -> Projects {
        var parameters: [String: String] = [:]
        if let tab { parameters["tab"] = tab }
        if let search { parameters["search"] = search }
        if let projectType { parameters["project_type"] = projectType }
        if let before { parameters["before"] = before.formatted(.iso8601) }
        let config = makeConfig(.get, path: "projects", urlParameters: parameters, token: token)
        let response: Projects.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func getProject(slug: String, token: AuthToken?) async throws -> ProjectDetail {
        let config = makeConfig(.get, path: "projects/\(slug)", token: token)
        let response: ProjectDetail.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    // MARK: - Gists

    func getGists(
        language: String? = nil,
        userId: String? = nil,
        search: String? = nil,
        before: Date? = nil,
        token: AuthToken?
    ) async throws -> Gists {
        var parameters: [String: String] = [:]
        if let language { parameters["language"] = language }
        if let userId { parameters["user_uid"] = userId }
        if let search { parameters["search"] = search }
        if let before { parameters["before"] = before.formatted(.iso8601) }
        let config = makeConfig(.get, path: "gists", urlParameters: parameters, token: token)
        let response: Gists.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func getGist(slug: String, token: AuthToken?) async throws -> GistDetail {
        let config = makeConfig(.get, path: "gists/\(slug)", token: token)
        let response: GistDetail.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    // MARK: - News

    func getNews(before: Date? = nil, token: AuthToken?) async throws -> News {
        var parameters: [String: String] = [:]
        if let before { parameters["before"] = before.formatted(.iso8601) }
        let config = makeConfig(.get, path: "news", urlParameters: parameters, token: token)
        let response: News.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func getArticle(slug: String, token: AuthToken?) async throws -> ArticleDetail {
        let config = makeConfig(.get, path: "news/\(slug)", token: token)
        let response: ArticleDetail.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    // MARK: - Profile

    /// Fetches a user's profile.
    ///
    /// - Parameters:
    ///   - username: The username of the profile to fetch. When `nil`, the API returns the profile
    ///     of the currently logged-in user (identified by `token`).
    ///   - tab: Optional tab selector forwarded as a URL parameter.
    ///   - token: The auth token used for the request.
    func getProfile(username: String?, tab: String? = nil, token: AuthToken?) async throws -> Profile {
        var parameters: [String: String] = [:]
        if let tab { parameters["tab"] = tab }
        let path = if let username { "profile/\(username)" } else { "profile" }
        let config = makeConfig(.get, path: path, urlParameters: parameters, token: token)
        let response: Profile.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func searchProfiles(q: String) async throws -> UserSearch {
        let config = makeConfig(.get, path: "profile/search", urlParameters: ["q": q], token: nil)
        let response: UserSearch.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func deleteAccount(username: String, password: String, token: AuthToken) async throws {
        struct Body: Encodable {
            let password: String
        }

        let config = makeConfig(.post, path: "profile/\(username)/delete", contentType: .jsonBody, token: token)
        let body = Body(password: password)
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    // MARK: - Social Graph

    func getFollowers(username: String, page: Int? = nil, token: AuthToken?) async throws -> Followers {
        var parameters: [String: String] = [:]
        if let page { parameters["page"] = "\(page)" }
        let config = makeConfig(.get, path: "profile/\(username)/followers", urlParameters: parameters, token: token)
        let response: Followers.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func getFollowing(username: String, page: Int? = nil, token: AuthToken?) async throws -> Following {
        var parameters: [String: String] = [:]
        if let page { parameters["page"] = "\(page)" }
        let config = makeConfig(.get, path: "profile/\(username)/following", urlParameters: parameters, token: token)
        let response: Following.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func followUser(username: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "follow/\(username)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    func unfollowUser(username: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "follow/unfollow/\(username)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    func blockUser(username: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "block/\(username)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    func unblockUser(username: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "block/unblock/\(username)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    func muteUser(username: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "mute/\(username)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    func unmuteUser(username: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "mute/unmute/\(username)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    // MARK: - Leaderboard

    func getLeaderboard(token: AuthToken?) async throws -> Leaderboard {
        let config = makeConfig(.get, path: "leaderboard", token: token)
        let response: Leaderboard.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    // MARK: - Engagement

    /// Casts a vote on a target.
    ///
    /// The endpoint toggles rather than sets: submitting the vote value the user already holds
    /// removes it. To take away an existing upvote, send `.up` again (not `.none`); likewise
    /// send `.down` again to clear an existing downvote. There is no "set to zero" — `.none`
    /// does not clear a vote. Submitting the opposite value replaces the current vote.
    func vote(targetType: TargetType, targetId: String, vote: Vote, token: AuthToken) async throws {
        struct Body: Encodable {
            let value: Int
        }
        let config = makeConfig(.post, path: "votes/\(targetType)/\(targetId)", contentType: .jsonBody, token: token)
        let body = Body(value: vote.value)
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    /// Submits the user's choice for a poll.
    ///
    /// The endpoint toggles rather than sets: submitting the option the user already picked removes
    /// their vote. Submitting a different option replaces the previous choice. A user can only hold
    /// one choice per poll.
    func submitPollChoice(pollId: String, optionId: String, token: AuthToken) async throws {
        struct Body: Encodable {
            let option_uid: String
        }
        let config = makeConfig(.post, path: "polls/\(pollId)/vote", contentType: .jsonBody, token: token)
        let body = Body(option_uid: optionId)
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    /// Adds an emoji reaction to a target.
    ///
    /// The endpoint toggles rather than sets: submitting an emoji the user has already reacted with
    /// removes that reaction, while a new emoji adds it. Unlike votes, the user can hold multiple
    /// reactions on the same target at once.
    func react(targetType: TargetType, targetId: String, emoji: String, token: AuthToken) async throws {
        struct Body: Encodable {
            let emoji: String
        }
        let config = makeConfig(.post, path: "reactions/\(targetType)/\(targetId)", contentType: .jsonBody, token: token)
        let body = Body(emoji: emoji)
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    func toggleBookmark(targetType: TargetType, targetId: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "bookmarks/\(targetType)/\(targetId)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    func getBookmarks(before: Date? = nil, token: AuthToken) async throws -> Bookmarks {
        var parameters: [String: String] = [:]
        if let before { parameters["before"] = before.formatted(.iso8601) }
        let config = makeConfig(.get, path: "bookmarks/saved", urlParameters: parameters, token: token)
        let response: Bookmarks.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    // MARK: - Reports

    /// Fetches the list of report reasons the moderation system accepts. Public, no auth required.
    func getReportReasons() async throws -> [ReportReason] {
        let config = makeConfig(.get, path: "reports/reasons")
        let response: ReportReason.ListCodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.reasons.map(\.decoded)
    }

    /// Files a report against a target.
    ///
    /// A user cannot report their own content. Submitting a second report on the same target
    /// updates the existing open report rather than creating a duplicate.
    func report(targetType: TargetType, targetId: String, reason: String, detail: String?, token: AuthToken) async throws {
        struct Body: Encodable {
            let reason: String
            let detail: String?
        }
        let config = makeConfig(.post, path: "reports/\(targetType)/\(targetId)", contentType: .jsonBody, token: token)
        let body = Body(reason: reason, detail: detail)
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    // MARK: - Messaging

    func getMessages(withUid: String? = nil, search: String? = nil, token: AuthToken) async throws -> MessagesInbox {
        var parameters: [String: String] = [:]
        if let withUid { parameters["with_uid"] = withUid }
        if let search { parameters["search"] = search }
        let config = makeConfig(.get, path: "messages", urlParameters: parameters, token: token)
        let response: MessagesInbox.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func sendMessage(receiverId: String, content: String, attachments: [UploadResponse] = [], token: AuthToken) async throws {
        struct Body: Encodable {
            let receiver_uid: String
            let content: String
            let attachment_uids: [String]
        }
        let config = makeConfig(.post, path: "messages/send", contentType: .jsonBody, token: token)
        let body = Body(
            receiver_uid: receiverId,
            content: content,
            attachment_uids: attachments.map(\.id),
        )
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    func deleteMessage(uid: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "messages/\(uid)/delete", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    func searchMessageRecipients(q: String, token: AuthToken) async throws -> UserSearch {
        let config = makeConfig(.get, path: "messages/search", urlParameters: ["q": q], token: token)
        let response: UserSearch.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func getMessagesWebSocketTicket(token: AuthToken) async throws -> MessagesWebSocketTicket {
        let config = makeConfig(.post, path: "messages/ws-ticket", token: token)
        let response: MessagesWebSocketTicket.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func messagesWebSocketURL(ticket: String) -> URL? {
        var base = backend.baseURL
        if base.hasPrefix("https://") {
            base = "wss://" + base.dropFirst("https://".count)
        } else if base.hasPrefix("http://") {
            base = "ws://" + base.dropFirst("http://".count)
        }
        if !base.hasSuffix("/") {
            base += "/"
        }
        let encodedTicket = ticket.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ticket
        return URL(string: base + "messages/ws?ticket=" + encodedTicket)
    }

    // MARK: - Notifications

    func getNotifications(before: Date? = nil, token: AuthToken) async throws -> Notifications {
        var parameters: [String: String] = [:]
        if let before { parameters["before"] = before.formatted(.iso8601) }
        let config = makeConfig(.get, path: "notifications", urlParameters: parameters, token: token)
        let response: Notifications.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func openNotification(uid: String, token: AuthToken) async throws -> NotificationOpen {
        let config = makeConfig(.get, path: "notifications/open/\(uid)", token: token)
        let response: NotificationOpen.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func getNotificationCounts(token: AuthToken) async throws -> NotificationCounts {
        let config = makeConfig(.get, path: "notifications/counts", token: token)
        let response: NotificationCounts.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func markNotificationRead(uid: String, token: AuthToken) async throws {
        let config = makeConfig(.post, path: "notifications/mark-read/\(uid)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    func markAllNotificationsRead(token: AuthToken) async throws {
        let config = makeConfig(.post, path: "notifications/mark-all-read", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    // MARK: - Push

    func registerPushDevice(provider: PushProvider, deviceToken: String, token: AuthToken) async throws {
        struct Body: Encodable {
            let provider: String
            let token: String
        }
        let config = makeConfig(.post, path: "push.json", contentType: .jsonBody, token: token)
        let body = Body(provider: provider.rawValue, token: deviceToken)
        try await request.requestJson(config: config, json: body, apiError: ApiError.self)
    }

    // MARK: - Uploads

    func uploadFile(data: Data, filename: String, mimeType: String, token: AuthToken) async throws -> UploadResponse {
        let boundary = "Boundary-\(UUID().uuidString)"
        let lineBreak = "\r\n"
        
        var body = Data()
        body.append(Data("--\(boundary)\(lineBreak)".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\(lineBreak)".utf8))
        body.append(Data("Content-Type: \(mimeType)\(lineBreak)\(lineBreak)".utf8))
        body.append(data)
        body.append(Data("\(lineBreak)--\(boundary)--\(lineBreak)".utf8))

        let config = makeConfig(.post, path: "uploads/upload", contentType: .multipartFormData(boundary: boundary), token: token)
        let response: UploadResponse.CodingData = try await request.requestJson(config: config, data: body, apiError: ApiError.self)
        return response.decoded
    }

    func uploadFromUrl(url: String, filename: String? = nil, token: AuthToken) async throws -> UploadResponse {
        struct Body: Encodable {
            let url: String
            let filename: String?
        }
        let config = makeConfig(.post, path: "uploads/upload-url", contentType: .jsonBody, token: token)
        let body = Body(url: url, filename: filename)
        let response: UploadResponse.CodingData = try await request.requestJson(config: config, json: body, apiError: ApiError.self)
        return response.decoded
    }

    func deleteAttachment(uid: String, token: AuthToken) async throws {
        let config = makeConfig(.delete, path: "uploads/delete/\(uid)", token: token)
        try await request.requestJson(config: config, apiError: ApiError.self)
    }

    // MARK: - Giphy

    func getGiphyStatus(token: AuthToken) async throws -> GiphyStatus {
        let config = makeConfig(.get, path: "giphy/status", token: token)
        let response: GiphyStatus.CodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.decoded
    }

    func searchGiphy(query: String, limit: Int? = nil, token: AuthToken) async throws -> [GiphyGif] {
        var parameters: [String: String] = ["q": query]
        if let limit { parameters["limit"] = "\(limit)" }
        let config = makeConfig(.get, path: "giphy/search", urlParameters: parameters, token: token)
        let response: GiphyGif.ListCodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.results.map(\.decoded)
    }

    func trendingGiphy(limit: Int? = nil, token: AuthToken) async throws -> [GiphyGif] {
        var parameters: [String: String] = [:]
        if let limit { parameters["limit"] = "\(limit)" }
        let config = makeConfig(.get, path: "giphy/trending", urlParameters: parameters, token: token)
        let response: GiphyGif.ListCodingData = try await request.requestJson(config: config, apiError: ApiError.self)
        return response.results.map(\.decoded)
    }

    func attachGiphy(gifId: String, title: String? = nil, token: AuthToken) async throws -> UploadResponse {
        struct Body: Encodable {
            let gif_id: String
            let title: String?
        }
        let config = makeConfig(.post, path: "giphy/attach", contentType: .jsonBody, token: token)
        let body = Body(gif_id: gifId, title: title)
        let response: UploadResponse.CodingData = try await request.requestJson(config: config, json: body, apiError: ApiError.self)
        return response.decoded
    }
}
