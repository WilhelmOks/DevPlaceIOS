// Some of those values are actually adjustable in the admin page,
// but they aren't exposed by the API (afaik), so in this SDK they are constants.
public enum DevPlaceConstants {
    public static let maxPostTitleLength = 500
    public static let minPostContentLength = 10
    public static let maxPostContentLength = 125_000
    public static let minCommentContentLength = 3
    public static let maxCommentContentLength = 125_000
    public static let maxDirectMessageLength = 2_000
    public static let maxReportDetailLength = 2_000
    public static let maxAttachmentsCount = 10
    public static let maxPollOptionsCount = 6
}
