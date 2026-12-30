import Foundation
import PuddleCore
import Vision

/// Reads the words in screenshots, on this Mac, one after another so that it never takes the Mac over.
actor Reader {
    private let file: URL?
    private var reading: Reading
    private var isReading = false
    static let savesEvery = 10

    /// - Parameter file: Where the words are kept. Nothing keeps them only in memory.
    init(file: URL?) {
        self.file = file
        reading = file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Reading.self, from: $0) } ?? Reading()
    }

    /// Reads what is new, forgets what is gone, and returns the words by path. Nothing while an earlier call is still at it.
    /// - Parameter isWhole: whether these are all there are. After a look that failed, a missing one may still be there, so nothing is forgotten.
    func read(_ captures: [Capture], isWhole: Bool) async -> [String: String]? {
        guard !isReading else { return nil }
        isReading = true
        defer { isReading = false }
        let prints = captures.compactMap { capture in Self.look(capture).map { (capture, $0) } }
        var saved = reading, unsaved = 0
        if isWhole { reading.forget(allBut: Set(prints.map(\.1))) }
        for (capture, print) in prints where capture.kind == .screenshot && reading.text(of: print) == nil {
            // One that can't be read counts as read, so that it isn't tried at every look.
            reading.note(await Self.words(in: capture.url), for: print)
            unsaved += 1
            // Many at once take minutes, and somebody may quit meanwhile.
            if unsaved == Self.savesEvery { save(); (saved, unsaved) = (reading, 0) }
        }
        if reading != saved { save() }
        return Dictionary(prints.compactMap { capture, print in reading.text(of: print).map { (capture.path, $0) } }, uniquingKeysWith: { first, _ in first })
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

    nonisolated static func words(in picture: URL) async -> String {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Not `automaticallyDetectsLanguage`: it read a whole window upside down, as "daay" for "Keep".
        request.recognitionLanguages = languages(from: request.supportedRecognitionLanguages)
        // Code and names are not to be corrected into ordinary words.
        request.usesLanguageCorrection = false
        let found = (try? await request.perform(on: picture)) ?? []
        return found.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}
