import Foundation
import PuddleCore
import Vision

/// Reads the words in screenshots, on this Mac, one after another so that it never takes the Mac over.
actor Reader {
    private let file: URL?
    private var reading: Reading
    private var misses = Misses()
    private var isReading = false
    private let words: @Sendable (URL) async -> String?
    static let savesEvery = 10

    /// - Parameter file: Where the words are kept. Nothing keeps them only in memory.
    /// - Parameter words: what reads a picture. Nothing when that fails.
    init(file: URL?, words: @escaping @Sendable (URL) async -> String? = { await Reader.words(in: $0) }) {
        self.file = file
        self.words = words
        reading = file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Reading.self, from: $0) } ?? Reading()
    }

    /// Reads what is new, forgets what is gone, and returns the words by path. Nothing while an earlier call is still at it.
    /// One that couldn't be read has no words for now, and is tried again at a later look.
    /// - Parameter isWhole: whether these are all there are. After a look that failed, a missing one may still be there, so nothing is forgotten.
    func read(_ captures: [Capture], isWhole: Bool, now: Date = .now) async -> [String: String]? {
        guard !isReading else { return nil }
        isReading = true
        defer { isReading = false }
        let prints = captures.compactMap { capture in Self.look(capture).map { (capture, $0) } }
        var saved = reading, unsaved = 0
        if isWhole {
            let present = Set(prints.map(\.1))
            reading.forget(allBut: present)
            misses.forget(allBut: present)
        }
        for (capture, print) in prints where capture.kind == .screenshot && reading.text(of: print) == nil && misses.isDue(print, now: now) {
            // Not kept as a picture without words, or nothing would ever try it again.
            guard let text = await words(capture.url) else { misses.note(print, now: now); continue }
            misses.forget(print)
            reading.note(text, for: print)
            unsaved += 1
            // Many at once take minutes, and somebody may quit meanwhile.
            if unsaved == Self.savesEvery { save(); (saved, unsaved) = (reading, 0) }
        }
        if reading != saved { save() }
        // One that couldn't be read is answered with nothing in it, or a search by an agent would wait for its words each time.
        return Dictionary(prints.compactMap { capture, print in (reading.text(of: print) ?? (misses.has(print) ? "" : nil)).map { (capture.path, $0) } }, uniquingKeysWith: { first, _ in first })
    }

    private func save() {
        guard let file else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(reading), (try? data.write(to: file, options: .atomic)) != nil else { return }
        // What is on the screen can be private, so only this person may read it.
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    private nonisolated static func look(_ capture: Capture) -> Reading.Print? {
        guard let about = try? FileManager.default.attributesOfItem(atPath: capture.path), let modified = about[.modificationDate] as? Date else { return nil }
        return Reading.Print(name: capture.name, size: (about[.size] as? NSNumber)?.int64Value ?? 0, modified: modified)
    }

    /// This person's own languages, as far as Vision knows them, and English, because so many apps are in it.
    private nonisolated static func languages(from supported: [Locale.Language]) -> [Locale.Language] {
        func script(_ language: Locale.Language) -> Locale.Script? { Locale.Language(identifier: language.maximalIdentifier).script }
        var languages: [Locale.Language] = []
        for own in (Locale.preferredLanguages + ["en-US"]).map(Locale.Language.init(identifier:)) {
            let known = supported.first { $0.languageCode == own.languageCode && script($0) == script(own) }
            if let known, !languages.contains(known) { languages.append(known) }
        }
        return languages
    }

    /// Nothing when it can't be read, which is not the same as a picture without words.
    nonisolated static func words(in picture: URL) async -> String? {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Not `automaticallyDetectsLanguage`: it read a whole window upside down, as "daay" for "Keep".
        request.recognitionLanguages = languages(from: request.supportedRecognitionLanguages)
        // Code and names are not to be corrected into ordinary words.
        request.usesLanguageCorrection = false
        guard let found = try? await request.perform(on: picture) else { return nil }
        return found.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}
