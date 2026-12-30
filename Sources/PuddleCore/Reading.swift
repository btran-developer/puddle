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

    private var texts: [Print: String] = [:]

    public init() {}

    public func text(of print: Print) -> String? { texts[print] }

    public mutating func note(_ text: String, for print: Print) { texts[print] = text }

    /// Forgets the words of captures that are gone, so that nothing readable outlives its file.
    public mutating func forget(allBut present: Set<Print>) {
        // Mostly nothing is gone, and then there is nothing to copy.
        for print in texts.keys.filter({ !present.contains($0) }) { texts[print] = nil }
    }

    // MARK: On the disk

    /// A list there, as from the first version on, so that an older or newer Puddle can read it, too.
    private struct Entry: Codable { let print: Print, text: String }
    private enum CodingKeys: CodingKey { case entries }

    public init(from decoder: any Decoder) throws {
        let entries = try decoder.container(keyedBy: CodingKeys.self).decode([Entry].self, forKey: .entries)
        texts = Dictionary(entries.map { ($0.print, $0.text) }) { $1 }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(texts.map(Entry.init), forKey: .entries)
    }
}

/// Captures whose words couldn't be read, and when to try them again. Kept only while Puddle runs, so each new start tries at once.
public struct Misses: Sendable {
    /// Longer after each miss, so that a broken picture doesn't keep the Mac busy. The last one goes on.
    static let waits: [TimeInterval] = [60, 600, 3600]

    private var all: [Reading.Print: (count: Int, last: Date)] = [:]

    public init() {}

    public mutating func note(_ print: Reading.Print, now: Date) { all[print] = ((all[print]?.count ?? 0) + 1, now) }

    /// Whether to read it now: yes for one that never failed.
    public func isDue(_ print: Reading.Print, now: Date) -> Bool {
        guard let miss = all[print] else { return true }
        let waited = now.timeIntervalSince(miss.last)
        // The clock can be set back, and that must not make it wait for longer.
        return waited < 0 || waited >= Self.waits[min(miss.count, Self.waits.count) - 1]
    }

    public func has(_ print: Reading.Print) -> Bool { all[print] != nil }

    public mutating func forget(_ print: Reading.Print) { all[print] = nil }

    public mutating func forget(allBut present: Set<Reading.Print>) { all = all.filter { present.contains($0.key) } }
}

public enum Search {
    /// Every word has to be somewhere in the name or the text, in any order. Case and accents don't matter.
    public static func matches(_ query: String, name: String, text: String?) -> Bool {
        let words = words(query)
        // Nothing typed is the usual case, and folding every text for it would be slow.
        return words.isEmpty || has(words, in: fold(name + "\n" + (text ?? "")))
    }

    private static func words(_ query: String) -> [Substring] { fold(query).split(whereSeparator: \.isWhitespace) }
    private static func has(_ words: [Substring], in folded: String) -> Bool { words.allSatisfy { folded.contains($0) } }

    /// Searches many captures at each key. Folding their texts takes most of the time, so it keeps them folded.
    public struct Index: Sendable {
        private struct Entry { let text: String?, folded: String }
        private var entries: [String: Entry] = [:]

        public init() {}

        var count: Int { entries.count }

        /// The same ones as `Search.matches`, in their order.
        /// - Parameter texts: the words in each capture, by path.
        public mutating func matching(_ query: String, in captures: [Capture], texts: [String: String]) -> [Capture] {
            let words = Search.words(query)
            guard !words.isEmpty else { return captures }
            return captures.filter { capture in
                let text = texts[capture.path]
                if let known = entries[capture.path], known.text == text { return Search.has(words, in: known.folded) }
                let folded = Search.fold(capture.name + "\n" + (text ?? ""))
                entries[capture.path] = Entry(text: text, folded: folded)
                return Search.has(words, in: folded)
            }
        }

        /// Forgets captures that are gone, so that nothing readable outlives its file.
        public mutating func forget(allBut present: [Capture]) {
            guard !entries.isEmpty else { return }
            let paths = Set(present.map(\.path))
            entries = entries.filter { paths.contains($0.key) }
        }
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
