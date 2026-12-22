import Foundation

public struct AppSearch {
    private let keys: [String]

    public init(name: String, id: String) {
        let latin = name.applyingTransform(.mandarinToLatin, reverse: false) ?? name
        let words = latin.split { !$0.isLetter && !$0.isNumber }
        keys = [name, id, latin, String(words.compactMap(\.first))].map(Self.normalize)
    }

    public func matches(_ query: String) -> Bool {
        let key = Self.normalize(query)
        return key.isEmpty || keys.contains { $0.contains(key) }
    }

    private static func normalize(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .filter { !$0.isWhitespace }
    }
}
