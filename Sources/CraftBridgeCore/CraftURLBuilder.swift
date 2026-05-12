import Foundation

public enum DailyTarget: String, Sendable {
    case yesterday
    case today
    case tomorrow
}

public enum CraftURLBuilder {
    public static func open(blockID: String, spaceID: String) -> String {
        "craftdocs://open?spaceId=\(encode(spaceID))&blockId=\(encode(blockID))"
    }

    public static func openSearch(query: String, spaceID: String) -> String {
        "craftdocs://opensearch?spaceId=\(encode(spaceID))&query=\(encode(query))"
    }

    public static func daily(_ target: DailyTarget, spaceID: String) -> String {
        "craftdocs://openByQuery?query=\(target.rawValue)&spaceId=\(encode(spaceID))"
    }

    public static func createDocument(title: String, content: String = "", spaceID: String, folderID: String = "") -> String {
        "craftdocs://createdocument?spaceId=\(encode(spaceID))&title=\(encode(title))&content=\(encode(content))&folderId=\(encode(folderID))"
    }

    public static func createBlock(content: String, parentBlockID: String, spaceID: String, index: Int = 999_999) -> String {
        "craftdocs://createblock?parentBlockId=\(encode(parentBlockID))&spaceId=\(encode(spaceID))&content=\(encode(content))&index=\(index)"
    }

    public static func encode(_ value: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: ":#[]@!$&'()*+,;=/?%")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }
}
