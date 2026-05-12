import Foundation

public enum ResultSource: String, Sendable {
    case api
    case local
}

public struct SearchResult: Sendable, Equatable {
    public var id: String
    public var blockID: String
    public var documentID: String?
    public var spaceID: String?
    public var title: String
    public var subtitle: String
    public var snippet: String?
    public var entityType: String
    public var source: ResultSource

    public init(
        id: String,
        blockID: String,
        documentID: String? = nil,
        spaceID: String? = nil,
        title: String,
        subtitle: String,
        snippet: String? = nil,
        entityType: String,
        source: ResultSource
    ) {
        self.id = id
        self.blockID = blockID
        self.documentID = documentID
        self.spaceID = spaceID
        self.title = title
        self.subtitle = subtitle
        self.snippet = snippet
        self.entityType = entityType
        self.source = source
    }
}

public protocol SearchProviding {
    func search(query: String, config: Config) throws -> [SearchResult]
}

public struct SearchError: Error, CustomStringConvertible {
    public var message: String

    public init(_ message: String) {
        self.message = message
    }

    public var description: String { message }
}
