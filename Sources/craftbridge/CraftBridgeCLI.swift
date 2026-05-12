import CraftBridgeCore
import Foundation

@main
struct CraftBridgeCLI {
    private static let version = "0.1.0"

    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        let environment = ProcessInfo.processInfo.environment
        let config = Config.load(environment: environment)

        do {
            guard let command = args.first else {
                printHelp()
                return
            }

            switch command {
            case "alfred-search":
                let query = args.dropFirst().joined(separator: " ")
                try printAlfredSearch(query: query, config: config)
            case "alfred-today":
                try printAlfredToday(config: config)
            case "alfred-url":
                try printAlfredURL(args: Array(args.dropFirst()))
            case "url":
                try printURL(args: Array(args.dropFirst()), config: config)
            case "perform":
                try perform(argument: args.dropFirst().joined(separator: " "), environment: environment)
            case "config-check":
                printConfigCheck(config: config)
            case "version", "--version", "-v":
                print(version)
            case "help", "--help", "-h":
                printHelp()
            default:
                throw CLIError("Unknown command: \(command)")
            }
        } catch {
            fputs("craftbridge: \(error)\n", stderr)
            exit(1)
        }
    }

    private static func printAlfredSearch(query: String, config: Config) throws {
        let trimmed = normalizedAlfredSearchQuery(query)
        if trimmed.isEmpty {
            let item = AlfredItem(
                title: "Search Craft",
                subtitle: "Type a document title, block text, or Daily Note phrase",
                valid: false
            )
            print(try AlfredJSON.encode(AlfredResponse(items: [item])))
            return
        }

        do {
            let results = try SearchService().search(query: trimmed, config: config)
            let response = AlfredRenderer.searchResponse(query: trimmed, results: results, config: config)
            print(try AlfredJSON.encode(response))
        } catch {
            let response = AlfredRenderer.missingConfigResponse(error: error)
            print(try AlfredJSON.encode(response))
        }
    }

    private static func normalizedAlfredSearchQuery(_ query: String) -> String {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowercased = trimmed.lowercased()
        let knownPrefixes = ["cr ", "cs "]
        guard let prefix = knownPrefixes.first(where: { lowercased.hasPrefix($0) }) else {
            return trimmed
        }
        return String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func printAlfredToday(config: Config) throws {
        let spaceID = try requireSpaceID(config)
        do {
            let preview = try LocalSearchIndexProvider().dailyPreview(config: config)
            print(try AlfredJSON.encode(AlfredRenderer.dailyResponse(preview: preview)))
        } catch {
            print(try AlfredJSON.encode(AlfredRenderer.dailyFallbackResponse(spaceID: spaceID, error: error)))
        }
    }

    private static func printAlfredURL(args: [String]) throws {
        guard args.count >= 3 else {
            throw CLIError("Use: craftbridge alfred-url <title> <subtitle> <url>")
        }

        let title = args[0]
        let subtitle = args[1]
        let url = args[2]
        let item = AlfredItem(
            title: title,
            subtitle: subtitle,
            arg: url,
            valid: true,
            mods: [
                "cmd": AlfredMod(valid: true, arg: url, subtitle: "Copy Craft URL", variables: ["craftbridge_action": "copy"])
            ],
            text: AlfredText(copy: url, largetype: title)
        )
        print(try AlfredJSON.encode(AlfredResponse(items: [item])))
    }

    private static func printURL(args: [String], config: Config) throws {
        guard let kind = args.first else {
            throw CLIError("Missing URL command")
        }

        switch kind {
        case "daily":
            guard let targetValue = args.dropFirst().first,
                  let target = DailyTarget(rawValue: targetValue) else {
                throw CLIError("Use: craftbridge url daily yesterday|today|tomorrow")
            }
            print(CraftURLBuilder.daily(target, spaceID: try requireSpaceID(config)))
        case "new":
            let title = args.dropFirst().joined(separator: " ").nilIfBlank ?? "Untitled"
            print(CraftURLBuilder.createDocument(
                title: title,
                spaceID: try requireSpaceID(config),
                folderID: config.defaultFolderID
            ))
        case "search":
            let query = args.dropFirst().joined(separator: " ")
            print(CraftURLBuilder.openSearch(query: query, spaceID: try requireSpaceID(config)))
        default:
            throw CLIError("Unknown URL command: \(kind)")
        }
    }

    private static func perform(argument: String, environment: [String: String]) throws {
        let action = environment["craftbridge_action"] ?? environment["CRAFTBRIDGE_ACTION"] ?? "open"
        if action == "copy" {
            try writeToPasteboard(argument)
            return
        }

        let value = argument.nilIfBlank ?? "."
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = [value]
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            throw CLIError("open failed for \(value)")
        }
    }

    private static func printConfigCheck(config: Config) {
        let localCount = LocalSearchIndexProvider().discoverIndexes(config: config).count
        let lines = [
            "CraftBridge \(version)",
            "provider=\(config.provider.rawValue)",
            "api=\(config.hasAPI ? "configured" : "missing")",
            "space_id=\(config.spaceID ?? inferredSpaceID(config).map { "inferred:\($0)" } ?? "missing")",
            "local_indexes=\(localCount)"
        ]
        print(lines.joined(separator: "\n"))
    }

    private static func requireSpaceID(_ config: Config) throws -> String {
        if let spaceID = config.spaceID {
            return spaceID
        }
        if let inferred = inferredSpaceID(config) {
            return inferred
        }
        throw CLIError("Set CRAFTBRIDGE_SPACE_ID first")
    }

    private static func inferredSpaceID(_ config: Config) -> String? {
        LocalSearchIndexProvider()
            .discoverIndexes(config: config)
            .max { left, right in
                countBlocks(in: left.path) < countBlocks(in: right.path)
            }?
            .spaceID
    }

    private static func countBlocks(in sqlitePath: String) -> Int {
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

    private static func writeToPasteboard(_ text: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pbcopy")
        let input = Pipe()
        process.standardInput = input
        try process.run()
        input.fileHandleForWriting.write(text.data(using: .utf8) ?? Data())
        input.fileHandleForWriting.closeFile()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            throw CLIError("pbcopy failed")
        }
    }

    private static func printHelp() {
        print("""
        craftbridge \(version)

        Commands:
          alfred-search <query>       Print Alfred Script Filter JSON.
          alfred-today                Print Alfred Daily Note preview JSON.
          alfred-url <title> <subtitle> <url>
                                      Print Alfred JSON for a single URL.
          url daily <target>          Print Craft daily-note URL for yesterday, today, or tomorrow.
          url new <title>             Print Craft create-document URL.
          url search <query>          Print Craft in-app search URL.
          perform <arg>               Open arg, or copy it when craftbridge_action=copy.
          config-check                Print current configuration summary.
          version                     Print version.

        Core environment:
          CRAFTBRIDGE_API_URL
          CRAFTBRIDGE_API_KEY
          CRAFTBRIDGE_SPACE_ID
          CRAFTBRIDGE_PROVIDER=auto|api|local
        """)
    }
}

struct CLIError: Error, CustomStringConvertible {
    var message: String

    init(_ message: String) {
        self.message = message
    }

    var description: String { message }
}
