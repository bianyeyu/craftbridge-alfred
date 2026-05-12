import Foundation

public enum ProviderMode: String, Sendable {
    case auto
    case api
    case local
}

public struct Config: Sendable {
    public var apiURL: String?
    public var apiKey: String?
    public var authHeaderName: String
    public var authHeaderPrefix: String
    public var spaceID: String?
    public var defaultFolderID: String
    public var provider: ProviderMode
    public var localIndexDir: String?
    public var maxResults: Int

    public init(
        apiURL: String? = nil,
        apiKey: String? = nil,
        authHeaderName: String = "Authorization",
        authHeaderPrefix: String = "Bearer ",
        spaceID: String? = nil,
        defaultFolderID: String = "",
        provider: ProviderMode = .auto,
        localIndexDir: String? = nil,
        maxResults: Int = 20
    ) {
        self.apiURL = apiURL?.nilIfBlank
        self.apiKey = apiKey?.nilIfBlank
        self.authHeaderName = authHeaderName
        self.authHeaderPrefix = authHeaderPrefix
        self.spaceID = spaceID?.nilIfBlank
        self.defaultFolderID = defaultFolderID
        self.provider = provider
        self.localIndexDir = localIndexDir?.nilIfBlank
        self.maxResults = max(1, min(maxResults, 40))
    }

    public static func load(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        fileManager: FileManager = .default
    ) -> Config {
        var values: [String: String] = [:]

        if let path = environment["CRAFTBRIDGE_CONFIG"]?.nilIfBlank ?? defaultConfigPath(environment: environment) {
            values.merge(readJSONConfig(path: expandingTilde(path), fileManager: fileManager)) { _, new in new }
        }

        let mapping: [(String, String)] = [
            ("CRAFTBRIDGE_API_URL", "api_url"),
            ("CRAFTBRIDGE_API_KEY", "api_key"),
            ("CRAFTBRIDGE_AUTH_HEADER", "auth_header"),
            ("CRAFTBRIDGE_AUTH_PREFIX", "auth_prefix"),
            ("CRAFTBRIDGE_SPACE_ID", "space_id"),
            ("CRAFTBRIDGE_DEFAULT_FOLDER_ID", "default_folder_id"),
            ("CRAFTBRIDGE_PROVIDER", "provider"),
            ("CRAFTBRIDGE_LOCAL_INDEX_DIR", "local_index_dir"),
            ("CRAFTBRIDGE_MAX_RESULTS", "max_results")
        ]

        for (envKey, configKey) in mapping {
            if let value = environment[envKey]?.nilIfBlank {
                values[configKey] = value
            }
        }

        return Config(
            apiURL: values["api_url"],
            apiKey: values["api_key"],
            authHeaderName: values["auth_header"]?.nilIfBlank ?? "Authorization",
            authHeaderPrefix: values["auth_prefix"] ?? "Bearer ",
            spaceID: values["space_id"],
            defaultFolderID: values["default_folder_id"] ?? "",
            provider: ProviderMode(rawValue: (values["provider"] ?? "auto").lowercased()) ?? .auto,
            localIndexDir: values["local_index_dir"],
            maxResults: Int(values["max_results"] ?? "") ?? 20
        )
    }

    public var hasAPI: Bool {
        apiURL != nil
    }

    public var hasSpaceID: Bool {
        spaceID != nil
    }

    public func authHeaders() -> [String: String] {
        guard let apiKey else { return [:] }
        return [authHeaderName: authHeaderPrefix + apiKey]
    }

    private static func defaultConfigPath(environment: [String: String]) -> String? {
        guard let home = environment["HOME"]?.nilIfBlank else { return nil }
        return "\(home)/.config/craftbridge/config.json"
    }

    private static func readJSONConfig(path: String, fileManager: FileManager) -> [String: String] {
        guard fileManager.fileExists(atPath: path),
              let data = fileManager.contents(atPath: path),
              let object = try? JSONSerialization.jsonObject(with: data),
              let dict = object as? [String: Any] else {
            return [:]
        }

        var values: [String: String] = [:]
        for (key, value) in dict {
            if let value = value as? String {
                values[key] = value
            } else if let value = value as? Int {
                values[key] = String(value)
            } else if let value = value as? Bool {
                values[key] = value ? "true" : "false"
            }
        }
        return values
    }
}

public func expandingTilde(_ path: String) -> String {
    guard path == "~" || path.hasPrefix("~/") else { return path }
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    if path == "~" { return home }
    return home + path.dropFirst()
}

extension String {
    public var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
