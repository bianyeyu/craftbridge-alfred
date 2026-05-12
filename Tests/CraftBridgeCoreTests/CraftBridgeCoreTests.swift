import Testing
@testable import CraftBridgeCore

@Test func craftURLBuilderEncodesReservedCharacters() {
    let url = CraftURLBuilder.createDocument(
        title: "Hello & Daily?",
        content: "line one\nline two",
        spaceID: "space id",
        folderID: "folder/id"
    )

    #expect(url.contains("title=Hello%20%26%20Daily%3F"))
    #expect(url.contains("content=line%20one%0Aline%20two"))
    #expect(url.contains("spaceId=space%20id"))
    #expect(url.contains("folderId=folder%2Fid"))
}

@Test func configLoadsEnvironmentOverDefaults() {
    let config = Config.load(environment: [
        "HOME": "/tmp/home",
        "CRAFTBRIDGE_API_URL": "https://example.test/api",
        "CRAFTBRIDGE_SPACE_ID": "space-1",
        "CRAFTBRIDGE_PROVIDER": "local",
        "CRAFTBRIDGE_MAX_RESULTS": "99"
    ])

    #expect(config.apiURL == "https://example.test/api")
    #expect(config.spaceID == "space-1")
    #expect(config.provider == .local)
    #expect(config.maxResults == 40)
}

@Test func localSearchBuildsQuotedFTSQuery() {
    let query = LocalSearchIndexProvider().buildMatchQuery(query: #"daily "review" note"#)

    #expect(query == #"{content exactMatchContent} : ("daily" "review" "note"*)"#)
}

@Test func alfredRendererCreatesValidOpenAndCopyMods() throws {
    let config = Config(spaceID: "space-1")
    let result = SearchResult(
        id: "local:space-1:block-1",
        blockID: "block-1",
        documentID: "doc-1",
        spaceID: "space-1",
        title: "Daily Note",
        subtitle: "[document]",
        snippet: "Daily Note body",
        entityType: "document",
        source: .local
    )

    let response = AlfredRenderer.searchResponse(query: "daily", results: [result], config: config)
    let json = try AlfredJSON.encode(response)

    #expect(json.contains("Daily Note"))
    #expect(json.contains("craftdocs://open?spaceId=space-1&blockId=block-1"))
    #expect(json.contains("craftbridge_action"))
}

@Test func alfredRendererCreatesDailyPreviewWithTaskMods() throws {
    let preview = DailyPreview(
        dateTitle: "2026.05.12",
        spaceID: "space-1",
        dailyURL: "craftdocs://openByQuery?query=today&spaceId=space-1",
        items: [
            DailyPreviewItem(
                id: "daily:space-1:block-1",
                blockID: "block-1",
                documentID: "doc-1",
                spaceID: "space-1",
                title: "Review notes",
                context: "Daily Note",
                status: "today",
                isTodo: true
            )
        ]
    )

    let response = AlfredRenderer.dailyResponse(preview: preview)
    let json = try AlfredJSON.encode(response)

    #expect(response.items.count == 2)
    #expect(json.contains("Open today's Craft Daily Note"))
    #expect(json.contains("Review notes"))
    #expect(json.contains("Copy Markdown link"))
    #expect(json.contains("Open Craft search for this item"))
}
