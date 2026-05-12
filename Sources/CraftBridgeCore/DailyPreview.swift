import Foundation

public struct DailyPreview: Sendable, Equatable {
    public var dateTitle: String
    public var spaceID: String
    public var dailyURL: String
    public var dailyBlockID: String?
    public var dailyDocumentID: String?
    public var items: [DailyPreviewItem]

    public init(
        dateTitle: String,
        spaceID: String,
        dailyURL: String,
        dailyBlockID: String? = nil,
        dailyDocumentID: String? = nil,
        items: [DailyPreviewItem] = []
    ) {
        self.dateTitle = dateTitle
        self.spaceID = spaceID
        self.dailyURL = dailyURL
        self.dailyBlockID = dailyBlockID
        self.dailyDocumentID = dailyDocumentID
        self.items = items
    }
}

public struct DailyPreviewItem: Sendable, Equatable {
    public var id: String
    public var blockID: String
    public var documentID: String?
    public var spaceID: String
    public var title: String
    public var context: String
    public var status: String
    public var isTodo: Bool

    public init(
        id: String,
        blockID: String,
        documentID: String? = nil,
        spaceID: String,
        title: String,
        context: String,
        status: String,
        isTodo: Bool
    ) {
        self.id = id
        self.blockID = blockID
        self.documentID = documentID
        self.spaceID = spaceID
        self.title = title
        self.context = context
        self.status = status
        self.isTodo = isTodo
    }
}
