import Foundation

public struct AlfredResponse: Codable, Sendable {
    public var items: [AlfredItem]
    public var cache: AlfredCache?

    public init(items: [AlfredItem], cache: AlfredCache? = nil) {
        self.items = items
        self.cache = cache
    }
}

public struct AlfredCache: Codable, Sendable {
    public var seconds: Int
    public var loosereload: Bool?

    public init(seconds: Int, loosereload: Bool? = nil) {
        self.seconds = seconds
        self.loosereload = loosereload
    }
}

public struct AlfredItem: Codable, Sendable {
    public var uid: String?
    public var title: String
    public var subtitle: String?
    public var arg: String?
    public var valid: Bool?
    public var autocomplete: String?
    public var match: String?
    public var mods: [String: AlfredMod]?
    public var text: AlfredText?
    public var icon: AlfredIcon?
    public var quicklookurl: String?

    public init(
        uid: String? = nil,
        title: String,
        subtitle: String? = nil,
        arg: String? = nil,
        valid: Bool? = nil,
        autocomplete: String? = nil,
        match: String? = nil,
        mods: [String: AlfredMod]? = nil,
        text: AlfredText? = nil,
        icon: AlfredIcon? = nil,
        quicklookurl: String? = nil
    ) {
        self.uid = uid
        self.title = title
        self.subtitle = subtitle
        self.arg = arg
        self.valid = valid
        self.autocomplete = autocomplete
        self.match = match
        self.mods = mods
        self.text = text
        self.icon = icon
        self.quicklookurl = quicklookurl
    }
}

public struct AlfredMod: Codable, Sendable {
    public var valid: Bool?
    public var arg: String?
    public var subtitle: String?
    public var variables: [String: String]?

    public init(valid: Bool? = nil, arg: String? = nil, subtitle: String? = nil, variables: [String: String]? = nil) {
        self.valid = valid
        self.arg = arg
        self.subtitle = subtitle
        self.variables = variables
    }
}

public struct AlfredText: Codable, Sendable {
    public var copy: String?
    public var largetype: String?

    public init(copy: String? = nil, largetype: String? = nil) {
        self.copy = copy
        self.largetype = largetype
    }
}

public struct AlfredIcon: Codable, Sendable {
    public var path: String

    public init(path: String) {
        self.path = path
    }
}

public enum AlfredJSON {
    public static func encode(_ response: AlfredResponse) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        let data = try encoder.encode(response)
        return String(decoding: data, as: UTF8.self)
    }

    public static func warning(title: String, subtitle: String) -> String {
        let response = AlfredResponse(items: [
            AlfredItem(title: title, subtitle: subtitle, valid: false)
        ])
        return (try? encode(response)) ?? #"{"items":[{"title":"CraftBridge error","valid":false}]}"#
    }
}
