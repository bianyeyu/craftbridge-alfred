import Foundation

public struct LocalSearchIndexProvider: SearchProviding {
    public struct SpaceIndex: Sendable, Equatable {
        public var spaceID: String
        public var path: String
    }

    public init() {}

    public func search(query: String, config: Config) throws -> [SearchResult] {
        let indexes = discoverIndexes(config: config)
        guard !indexes.isEmpty else {
            throw SearchError("No Craft local SearchIndex_*.sqlite files found")
        }

        var results: [SearchResult] = []
        var seenIDs: Set<String> = []
        for index in indexes {
            let remaining = config.maxResults - results.count
            if remaining <= 0 { break }

            let rows = try searchRows(query: query, index: index, limit: remaining)
            let documentNames = try backfillDocumentNames(rows: rows, index: index)

            for row in rows {
                guard let id = row["id"]?.nilIfBlank,
                      let content = row["content"]?.nilIfBlank else {
                    continue
                }
                let uniqueID = "local:\(index.spaceID):\(id)"
                guard !seenIDs.contains(uniqueID) else { continue }
                seenIDs.insert(uniqueID)

                let entityType = row["entityType"]?.nilIfBlank ?? "result"
                let documentID = row["documentId"]?.nilIfBlank
                let docName = documentID.flatMap { documentNames[$0] }
                let subtitle: String
                if entityType == "document" || entityType == "page" {
                    subtitle = "[\(entityType)] local Craft index"
                } else if let docName {
                    subtitle = "[block] \(docName)"
                } else {
                    subtitle = "[\(entityType)] local Craft index"
                }

                results.append(SearchResult(
                    id: uniqueID,
                    blockID: id,
                    documentID: documentID,
                    spaceID: index.spaceID,
                    title: content.singleLine.truncated(to: 120),
                    subtitle: subtitle.singleLine.truncated(to: 120),
                    snippet: content.singleLine,
                    entityType: entityType,
                    source: .local
                ))
            }
        }
        return results
    }

    public func discoverIndexes(config: Config) -> [SpaceIndex] {
        let dir = expandingTilde(config.localIndexDir ?? defaultIndexDir())
        guard let entries = try? FileManager.default.contentsOfDirectory(atPath: dir) else {
            return []
        }

        return entries.compactMap { name in
            guard name.hasPrefix("SearchIndex_"), name.hasSuffix(".sqlite") else { return nil }
            let rawID = String(name.dropFirst("SearchIndex_".count).dropLast(".sqlite".count))
            let spaceID = rawID.components(separatedBy: "||").last ?? rawID
            return SpaceIndex(spaceID: spaceID, path: "\(dir)/\(name)")
        }
        .sorted { $0.path < $1.path }
    }

    public func buildMatchQuery(query: String) -> String {
        let terms = query
            .split(whereSeparator: { $0.isWhitespace })
            .map { String($0).replacingOccurrences(of: "\"", with: " ") }
            .compactMap(\.nilIfBlank)
            .prefix(6)

        guard !terms.isEmpty else { return "" }
        let quoted = terms.map { "\"\($0)\"" }
        let phrase = quoted.joined(separator: " ") + "*"
        return "{content exactMatchContent} : (\(phrase))"
    }

    public func preferredIndex(config: Config) -> SpaceIndex? {
        let indexes = discoverIndexes(config: config)
        if let spaceID = config.spaceID,
           let exact = indexes.first(where: { $0.spaceID == spaceID }) {
            return exact
        }

        return indexes.max { left, right in
            countRows(in: left.path) < countRows(in: right.path)
        }
    }

    public func dailyPreview(date: Date = Date(), config: Config) throws -> DailyPreview {
        guard let index = preferredIndex(config: config) else {
            throw SearchError("No Craft local SearchIndex_*.sqlite files found")
        }

        let dateTitle = Self.dailyTitle(for: date)
        let dailyRows = try dailyDocumentRows(date: date, index: index)
        let dailyRow = dailyRows.first
        let dailyBlockID = dailyRow?["id"]?.nilIfBlank
        let dailyDocumentID = dailyRow?["documentId"]?.nilIfBlank
        let dailyURL = CraftURLBuilder.daily(.today, spaceID: index.spaceID)

        let rows = try dailyItemRows(
            date: date,
            dailyDocumentID: dailyDocumentID,
            dailyBlockID: dailyBlockID,
            index: index,
            limit: min(20, max(1, config.maxResults))
        )
        let documentNames = try backfillDocumentNames(rows: rows, index: index)
        var seenIDs: Set<String> = []
        let items = rows.compactMap { row -> DailyPreviewItem? in
            guard let blockID = row["id"]?.nilIfBlank,
                  let rawTitle = row["content"]?.nilIfBlank else {
                return nil
            }
            guard !seenIDs.contains(blockID) else { return nil }
            seenIDs.insert(blockID)

            let documentID = row["documentId"]?.nilIfBlank
            let isTodo = row["isTodo"] == "1"
            let context: String
            if documentID == dailyDocumentID {
                context = "Daily Note"
            } else if let documentID, let name = documentNames[documentID]?.nilIfBlank {
                context = name
            } else {
                context = "Craft"
            }

            return DailyPreviewItem(
                id: "daily:\(index.spaceID):\(blockID)",
                blockID: blockID,
                documentID: documentID,
                spaceID: index.spaceID,
                title: cleanDailyTitle(rawTitle),
                context: context.singleLine.truncated(to: 80),
                status: todoStatus(row["isTodoChecked"]),
                isTodo: isTodo
            )
        }

        return DailyPreview(
            dateTitle: dateTitle,
            spaceID: index.spaceID,
            dailyURL: dailyURL,
            dailyBlockID: dailyBlockID,
            dailyDocumentID: dailyDocumentID,
            items: items
        )
    }

    public static func dailyTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: date)
    }

    private func searchRows(query: String, index: SpaceIndex, limit: Int) throws -> [[String: String]] {
        let sql: String
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            sql = "SELECT id, content, entityType, documentId FROM BlockSearch ORDER BY customRank LIMIT \(limit);"
        } else {
            let match = sqlString(buildMatchQuery(query: trimmed))
            sql = "SELECT id, content, entityType, documentId FROM BlockSearch WHERE BlockSearch MATCH '\(match)' ORDER BY rank + customRank LIMIT \(limit);"
        }
        return try runSQLiteJSON(path: index.path, sql: sql)
    }

    private func dailyDocumentRows(date: Date, index: SpaceIndex) throws -> [[String: String]] {
        let candidates = Self.dailyTitleCandidates(for: date)
        let quotedCandidates = candidates.map { "'\(sqlString($0))'" }.joined(separator: ",")
        let sql = """
        SELECT id, content, entityType, documentId, isTodo, isTodoChecked
        FROM BlockSearch
        WHERE entityType = 'document' AND content IN (\(quotedCandidates))
        ORDER BY customRank
        LIMIT 1;
        """
        return try runSQLiteJSON(path: index.path, sql: sql)
    }

    private func dailyItemRows(
        date: Date,
        dailyDocumentID: String?,
        dailyBlockID: String?,
        index: SpaceIndex,
        limit: Int
    ) throws -> [[String: String]] {
        let dateClauses = Self.dailyTitleCandidates(for: date).map {
            "content LIKE '%\(sqlString($0))%'"
        }
        let textClauses = (["today", "Today", "TODAY", "今天", "今日"] + dateClauses).map { clause -> String in
            if clause.hasPrefix("content LIKE") { return clause }
            return "content LIKE '%\(sqlString(clause))%'"
        }
        var clauses: [String] = [
            "isTodo = 1 AND (\(textClauses.joined(separator: " OR ")))"
        ]

        if let dailyDocumentID {
            clauses.insert("documentId = '\(sqlString(dailyDocumentID))'", at: 0)
        }

        let excludedBlockClause: String
        if let dailyBlockID {
            excludedBlockClause = "AND id <> '\(sqlString(dailyBlockID))'"
        } else {
            excludedBlockClause = ""
        }

        let dailyOrder: String
        if let dailyDocumentID {
            dailyOrder = "CASE WHEN documentId = '\(sqlString(dailyDocumentID))' THEN 0 ELSE 1 END,"
        } else {
            dailyOrder = ""
        }

        let sql = """
        SELECT id, content, entityType, documentId, isTodo, isTodoChecked
        FROM BlockSearch
        WHERE (\(clauses.joined(separator: " OR ")))
          AND content IS NOT NULL
          AND length(trim(content)) > 0
          \(excludedBlockClause)
        ORDER BY
          \(dailyOrder)
          CASE CAST(isTodoChecked AS TEXT)
            WHEN '0' THEN 0
            WHEN '2' THEN 1
            WHEN '1' THEN 2
            ELSE 3
          END,
          customRank
        LIMIT \(limit);
        """
        return try runSQLiteJSON(path: index.path, sql: sql)
    }

    private func backfillDocumentNames(rows: [[String: String]], index: SpaceIndex) throws -> [String: String] {
        let documentIDs: Set<String> = Set(rows.compactMap { row in
            guard row["entityType"] != "document" else { return nil }
            return row["documentId"]?.nilIfBlank
        })
        guard !documentIDs.isEmpty else { return [:] }

        let ids = documentIDs.map { "'\(sqlString($0))'" }.joined(separator: ",")
        let sql = "SELECT documentId, content FROM BlockSearch WHERE entityType = 'document' AND documentId IN (\(ids));"
        let rows = try runSQLiteJSON(path: index.path, sql: sql)
        var names: [String: String] = [:]
        for row in rows {
            if let id = row["documentId"]?.nilIfBlank, let content = row["content"]?.nilIfBlank {
                names[id] = content
            }
        }
        return names
    }

    private func runSQLiteJSON(path: String, sql: String) throws -> [[String: String]] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = ["-json", path, sql]

        let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("craftbridge-\(UUID().uuidString).json")
        let errorURL = FileManager.default.temporaryDirectory.appendingPathComponent("craftbridge-\(UUID().uuidString).err")
        FileManager.default.createFile(atPath: outputURL.path, contents: nil)
        FileManager.default.createFile(atPath: errorURL.path, contents: nil)
        defer {
            try? FileManager.default.removeItem(at: outputURL)
            try? FileManager.default.removeItem(at: errorURL)
        }

        let outputHandle = try FileHandle(forWritingTo: outputURL)
        let errorHandle = try FileHandle(forWritingTo: errorURL)
        defer {
            try? outputHandle.close()
            try? errorHandle.close()
        }
        process.standardOutput = outputHandle
        process.standardError = errorHandle

        try process.run()
        let deadline = Date().addingTimeInterval(12)
        while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }
        if process.isRunning {
            process.terminate()
            process.waitUntilExit()
            throw SearchError("sqlite3 timed out while reading Craft SearchIndex")
        }
        process.waitUntilExit()

        let errorData = (try? Data(contentsOf: errorURL)) ?? Data()
        if process.terminationStatus != 0 {
            let message = String(data: errorData, encoding: .utf8)?.singleLine ?? "sqlite3 failed"
            throw SearchError(message)
        }

        let data = (try? Data(contentsOf: outputURL)) ?? Data()
        guard !data.isEmpty else { return [] }
        let object = try JSONSerialization.jsonObject(with: data)
        guard let array = object as? [[String: Any]] else { return [] }

        return array.map { row in
            var normalized: [String: String] = [:]
            for (key, value) in row {
                if let string = value as? String {
                    normalized[key] = string
                } else if !(value is NSNull) {
                    normalized[key] = String(describing: value)
                }
            }
            return normalized
        }
    }

    private func defaultIndexDir() -> String {
        "~/Library/Containers/com.lukilabs.lukiapp/Data/Library/Application Support/com.lukilabs.lukiapp/Search"
    }

    private func countRows(in sqlitePath: String) -> Int {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = [sqlitePath, "SELECT count(*) FROM BlockSearch;"]
        let output = Pipe()
        process.standardOutput = output

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return 0
        }

        guard process.terminationStatus == 0 else { return 0 }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let text = String(data: data, encoding: .utf8) ?? ""
        return Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    private static func dailyTitleCandidates(for date: Date) -> [String] {
        let calendar = Calendar(identifier: .gregorian)
        let components = calendar.dateComponents(in: TimeZone.current, from: date)
        guard let year = components.year,
              let month = components.month,
              let day = components.day else {
            return [dailyTitle(for: date)]
        }

        let padded = String(format: "%04d.%02d.%02d", year, month, day)
        let unpadded = "\(year).\(month).\(day)"
        let dashed = String(format: "%04d-%02d-%02d", year, month, day)
        let spaced = String(format: "%04d %02d %02d", year, month, day)
        return Array(Set([padded, unpadded, dashed, spaced])).sorted()
    }

    private func cleanDailyTitle(_ value: String) -> String {
        var text = value.singleLine
        for token in ["openmailboxwithraisedflag", "pagefacingup"] {
            text = text.replacingOccurrences(of: token, with: "", options: [.caseInsensitive])
        }

        var changed = true
        while changed {
            changed = false
            let lower = text.lowercased()
            for suffix in [" today anytime", " today", " anytime", " upcoming", " someday"] {
                if lower.hasSuffix(suffix) {
                    text = String(text.dropLast(suffix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                    changed = true
                    break
                }
            }
        }

        return text.singleLine.truncated(to: 120)
    }

    private func todoStatus(_ value: String?) -> String {
        switch value?.nilIfBlank {
        case "0":
            return "todo"
        case "1":
            return "done"
        case "2":
            return "today"
        default:
            return "item"
        }
    }

    private func sqlString(_ value: String) -> String {
        value.replacingOccurrences(of: "'", with: "''")
    }
}
