import Foundation

public struct SearchService {
    public var apiClient: SearchProviding
    public var localProvider: LocalSearchIndexProvider

    public init(apiClient: SearchProviding = APIClient(), localProvider: LocalSearchIndexProvider = LocalSearchIndexProvider()) {
        self.apiClient = apiClient
        self.localProvider = localProvider
    }

    public func search(query: String, config: Config) throws -> [SearchResult] {
        switch config.provider {
        case .api:
            return try apiClient.search(query: query, config: config)
        case .local:
            return try localProvider.search(query: query, config: config)
        case .auto:
            if config.hasAPI {
                do {
                    return try apiClient.search(query: query, config: config)
                } catch {
                    let localIndexes = localProvider.discoverIndexes(config: config)
                    if !localIndexes.isEmpty {
                        return try localProvider.search(query: query, config: config)
                    }
                    throw error
                }
            }
            return try localProvider.search(query: query, config: config)
        }
    }
}

public enum AlfredRenderer {
    public static func searchResponse(query: String, results: [SearchResult], config: Config) -> AlfredResponse {
        var items = results.map { result in
            item(for: result, query: query, config: config)
        }

        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let spaceID = config.spaceID ?? results.first?.spaceID {
            let createURL = CraftURLBuilder.createDocument(
                title: query,
                spaceID: spaceID,
                folderID: config.defaultFolderID
            )
            let createItem = AlfredItem(
                uid: "create:\(query)",
                title: "Create \"\(query)\"",
                subtitle: config.defaultFolderID.isEmpty ? "Create a new Craft document" : "Create in configured folder",
                arg: createURL,
                valid: true,
                autocomplete: query,
                mods: [
                    "cmd": AlfredMod(valid: true, arg: createURL, subtitle: "Copy Craft create-document URL", variables: ["craftbridge_action": "copy"])
                ],
                text: AlfredText(copy: createURL)
            )
            items.append(createItem)
        }

        if items.isEmpty {
            items.append(AlfredItem(
                title: "No Craft results",
                subtitle: "Enter opens nothing; configure API or local index if this looks wrong",
                valid: false
            ))
        }

        return AlfredResponse(items: items, cache: AlfredCache(seconds: 5, loosereload: true))
    }

    public static func missingConfigResponse(error: Error? = nil) -> AlfredResponse {
        let details = error.map { String(describing: $0).singleLine.truncated(to: 120) }
        return AlfredResponse(items: [
            AlfredItem(
                title: "Configure CraftBridge",
                subtitle: details ?? "Set Craft API variables or enable the local Craft SearchIndex fallback",
                valid: false,
                autocomplete: "cconfig"
            ),
            AlfredItem(
                title: "Open README",
                subtitle: "Read setup instructions in the workflow folder",
                arg: "README.md",
                valid: true,
                mods: ["cmd": AlfredMod(valid: true, arg: "README.md", subtitle: "Copy README path", variables: ["craftbridge_action": "copy"])],
                text: AlfredText(copy: "README.md")
            )
        ])
    }

    public static func dailyResponse(preview: DailyPreview) -> AlfredResponse {
        var items: [AlfredItem] = [
            AlfredItem(
                uid: "daily:\(preview.spaceID):open",
                title: "Open today's Craft Daily Note",
                subtitle: "\(preview.dateTitle) - \(preview.items.count) today items visible",
                arg: preview.dailyURL,
                valid: true,
                mods: [
                    "cmd": AlfredMod(valid: true, arg: preview.dailyURL, subtitle: "Copy Daily Note URL", variables: ["craftbridge_action": "copy"])
                ],
                text: AlfredText(copy: preview.dailyURL, largetype: preview.dateTitle)
            )
        ]

        if preview.items.isEmpty {
            items.append(AlfredItem(
                uid: "daily:\(preview.spaceID):empty",
                title: "No today tasks found in Craft index",
                subtitle: "Enter opens the Daily Note above; local index may refresh after Craft syncs",
                valid: false
            ))
        } else {
            items.append(contentsOf: preview.items.map(dailyItem))
        }

        return AlfredResponse(items: items, cache: AlfredCache(seconds: 10, loosereload: true))
    }

    public static func dailyFallbackResponse(spaceID: String, error: Error? = nil) -> AlfredResponse {
        let url = CraftURLBuilder.daily(.today, spaceID: spaceID)
        let subtitle = error.map { "Preview unavailable: \(String(describing: $0).singleLine.truncated(to: 90))" }
            ?? "Preview unavailable; Enter still opens Craft"
        return AlfredResponse(items: [
            AlfredItem(
                uid: "daily:\(spaceID):open",
                title: "Open today's Craft Daily Note",
                subtitle: subtitle,
                arg: url,
                valid: true,
                mods: [
                    "cmd": AlfredMod(valid: true, arg: url, subtitle: "Copy Daily Note URL", variables: ["craftbridge_action": "copy"])
                ],
                text: AlfredText(copy: url)
            )
        ])
    }

    private static func item(for result: SearchResult, query: String, config: Config) -> AlfredItem {
        let spaceID = result.spaceID ?? config.spaceID
        let openURL = spaceID.map { CraftURLBuilder.open(blockID: result.blockID, spaceID: $0) }
        let markdownLink = openURL.map { "[\(result.title)](\($0))" }
        let valid = openURL != nil
        let sourceLabel = result.source == .api ? "API" : "local"
        let subtitle = valid
            ? "\(result.subtitle) - \(sourceLabel)"
            : "\(result.subtitle) - Set CRAFTBRIDGE_SPACE_ID to open"

        var mods: [String: AlfredMod] = [:]
        if let openURL {
            mods["cmd"] = AlfredMod(valid: true, arg: openURL, subtitle: "Copy Craft deeplink", variables: ["craftbridge_action": "copy"])
            if let markdownLink {
                mods["alt"] = AlfredMod(valid: true, arg: markdownLink, subtitle: "Copy Markdown link", variables: ["craftbridge_action": "copy"])
            }
            if let spaceID {
                mods["ctrl"] = AlfredMod(valid: true, arg: CraftURLBuilder.openSearch(query: query, spaceID: spaceID), subtitle: "Open Craft search for this query")
            }
        }

        return AlfredItem(
            uid: result.id,
            title: result.title,
            subtitle: subtitle,
            arg: openURL,
            valid: valid,
            autocomplete: result.title,
            match: [result.title, result.subtitle, result.snippet].compactMap { $0 }.joined(separator: " "),
            mods: mods.isEmpty ? nil : mods,
            text: AlfredText(copy: openURL, largetype: result.title)
        )
    }

    private static func dailyItem(for item: DailyPreviewItem) -> AlfredItem {
        let openURL = CraftURLBuilder.open(blockID: item.blockID, spaceID: item.spaceID)
        let markdownLink = "[\(item.title)](\(openURL))"
        let subtitle = "\(item.status) - \(item.context) - Enter opens item"

        return AlfredItem(
            uid: item.id,
            title: item.title,
            subtitle: subtitle.singleLine.truncated(to: 120),
            arg: openURL,
            valid: true,
            autocomplete: item.title,
            match: [item.title, item.context, item.status].joined(separator: " "),
            mods: [
                "cmd": AlfredMod(valid: true, arg: openURL, subtitle: "Copy Craft deeplink", variables: ["craftbridge_action": "copy"]),
                "alt": AlfredMod(valid: true, arg: markdownLink, subtitle: "Copy Markdown link", variables: ["craftbridge_action": "copy"]),
                "ctrl": AlfredMod(valid: true, arg: CraftURLBuilder.openSearch(query: item.title, spaceID: item.spaceID), subtitle: "Open Craft search for this item")
            ],
            text: AlfredText(copy: openURL, largetype: item.title)
        )
    }
}
