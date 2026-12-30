import Foundation

/// The words read in each capture, so that they can be searched. Only a convenience: lose it, and Puddle reads the captures again.
public struct Reading: Codable, Equatable, Sendable {
    /// Another file can take a name, and a file can change. Then what was read counts no more.
    public struct Print: Codable, Hashable, Sendable {
        public let name: String
        public let size: Int64
        public let modified: Double

        public init(name: String, size: Int64, modified: Date) {
            self.name = name
            self.size = size
            // Whole milliseconds, because dates lose a sliver when they are written.
            self.modified = (modified.timeIntervalSince1970 * 1000).rounded()
        }
    }

    private struct Entry: Codable, Equatable { let print: Print, text: String }
    private var entries: [Entry] = []

    public init() {}

    public var count: Int { entries.count }

    public func text(of print: Print) -> String? { entries.first { $0.print == print }?.text }

    public mutating func note(_ text: String, for print: Print) {
        entries.removeAll { $0.print == print }
        entries.append(Entry(print: print, text: text))
    }

    /// Forgets the words of captures that are gone, so that nothing readable outlives its file.
    public mutating func forget(allBut present: Set<Print>) { entries.removeAll { !present.contains($0.print) } }
}

public enum Search {
    /// Every word has to be somewhere in the name or the text, in any order. Case and accents don't matter.
    public static func matches(_ query: String, name: String, text: String?) -> Bool {
        let there = fold(name + "\n" + (text ?? ""))
        return fold(query).split(whereSeparator: \.isWhitespace).allSatisfy { there.contains($0) }
    }

    private static func fold(_ text: String) -> String { text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil) }

    /// The line that holds the first word found, to show why a capture is there. Nothing when only the name has it.
    public static func line(_ query: String, in text: String?) -> String? {
        let words = fold(query).split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty, let text else { return nil }
        return text.split(separator: "\n").first { line in
            let line = fold(String(line))
            return words.contains { line.contains($0) }
        }.map { $0.trimmingCharacters(in: .whitespaces) }
    }
}
