import Foundation

public struct APIClient: SearchProviding {
    public init() {}

    public func search(query: String, config: Config) throws -> [SearchResult] {
        guard let apiURL = config.apiURL, let base = URL(string: apiURL) else {
            throw SearchError("Missing CRAFTBRIDGE_API_URL")
        }

        let searchURL = try buildSearchURL(base: base, query: query)
        var request = URLRequest(url: searchURL)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        for (name, value) in config.authHeaders() {
            request.setValue(value, forHTTPHeaderField: name)
        }

        let (data, response, error) = Self.syncRequest(request)
        if let error {
            throw SearchError("Craft API request failed: \(error.localizedDescription)")
        }
        guard let response = response as? HTTPURLResponse else {
            throw SearchError("Craft API did not return an HTTP response")
        }
        guard (200..<300).contains(response.statusCode) else {
            let body = String(data: data ?? Data(), encoding: .utf8) ?? ""
            throw SearchError("Craft API returned HTTP \(response.statusCode)\(body.isEmpty ? "" : ": \(body.prefix(160))")")
        }
        guard let data else {
            throw SearchError("Craft API returned an empty response")
        }

        return try parseSearchResults(data: data, fallbackSpaceID: config.spaceID)
    }

    private func buildSearchURL(base: URL, query: String) throws -> URL {
        let normalizedBase = base.absoluteString.hasSuffix("/") ? base : base.appendingPathComponent("")
        guard let url = URL(string: "documents/search", relativeTo: normalizedBase) else {
            throw SearchError("Could not build Craft search URL")
        }
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
            throw SearchError("Could not build Craft search URL components")
        }
        components.queryItems = [
            URLQueryItem(name: "include", value: query),
            URLQueryItem(name: "fetchMetadata", value: "true")
        ]
        guard let finalURL = components.url else {
            throw SearchError("Could not build Craft search URL")
        }
        return finalURL
    }

    private func parseSearchResults(data: Data, fallbackSpaceID: String?) throws -> [SearchResult] {
        let object = try JSONSerialization.jsonObject(with: data)
        let root = object as? [String: Any]
        let rawItems = root?["items"] as? [Any] ?? (object as? [Any]) ?? []

        return rawItems.compactMap { item in
            guard let dict = item as? [String: Any] else { return nil }
            let blockID = findString(in: dict, keys: ["blockId", "blockID", "id", "documentId", "documentID"]) ?? UUID().uuidString
            let documentID = findString(in: dict, keys: ["documentId", "documentID"])
            let spaceID = findString(in: dict, keys: ["spaceId", "spaceID"]) ?? fallbackSpaceID
            let title = findString(in: dict, keys: ["title", "documentTitle", "documentName", "name"])
                ?? findString(in: dict, keys: ["content", "text", "snippet", "match"])
                ?? "Craft result"
            let snippet = findString(in: dict, keys: ["snippet", "content", "text", "match"])
            let entityType = findString(in: dict, keys: ["entityType", "type"]) ?? "result"
            let subtitlePieces = [
                documentID.map { "doc \($0.prefix(8))" },
                snippet?.singleLine.truncated(to: 90)
            ].compactMap { $0 }
            let subtitle = subtitlePieces.isEmpty ? "Craft API result" : subtitlePieces.joined(separator: " - ")

            return SearchResult(
                id: "api:\(blockID)",
                blockID: blockID,
                documentID: documentID,
                spaceID: spaceID,
                title: title.singleLine.truncated(to: 120),
                subtitle: subtitle,
                snippet: snippet?.singleLine,
                entityType: entityType,
                source: .api
            )
        }
    }

    private static func syncRequest(_ request: URLRequest) -> (Data?, URLResponse?, Error?) {
        let semaphore = DispatchSemaphore(value: 0)
        final class Box: @unchecked Sendable {
            var data: Data?
            var response: URLResponse?
            var error: Error?
        }
        let box = Box()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 15
        let session = URLSession(configuration: configuration)
        let task = session.dataTask(with: request) { data, response, error in
            box.data = data
            box.response = response
            box.error = error
            semaphore.signal()
        }
        task.resume()
        if semaphore.wait(timeout: .now() + 12) == .timedOut {
            task.cancel()
            return (nil, nil, URLError(.timedOut))
        }
        return (box.data, box.response, box.error)
    }
}

func findString(in value: Any, keys: Set<String>) -> String? {
    if let dict = value as? [String: Any] {
        for (key, nestedValue) in dict {
            if keys.contains(key), let string = nestedValue as? String, let normalized = string.nilIfBlank {
                return normalized
            }
        }
        for nestedValue in dict.values {
            if let match = findString(in: nestedValue, keys: keys) {
                return match
            }
        }
    } else if let array = value as? [Any] {
        for nestedValue in array {
            if let match = findString(in: nestedValue, keys: keys) {
                return match
            }
        }
    }
    return nil
}

extension String {
    var singleLine: String {
        replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func truncated(to maxLength: Int) -> String {
        guard count > maxLength else { return self }
        let end = index(startIndex, offsetBy: max(0, maxLength - 1))
        return String(self[..<end]) + "…"
    }
}
