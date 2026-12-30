import AppKit
import PuddleCore

/// What somebody does with packs.
extension AppState {
    /// The pack that new captures go into.
    var collecting: Pack? { look.packs.first { $0.path == collectingPath } }

    func packs(matching query: String) -> [Pack] {
        if query.allSatisfy(\.isWhitespace) { return look.packs }
        return look.packs.filter { pack in
            Search.matches(query, name: pack.name, text: pack.items.map { item in
                switch item {
                case .capture(let capture, let note): ([capture.name, note?.text ?? "", words[capture.path] ?? ""] + (capture.pins?.list.map(\.text) ?? [])).joined(separator: "\n")
                case .note(let note): note.text
                }
            }.joined(separator: "\n"))
        }
    }

    // MARK: Collecting

    /// Returns the path of the new pack, once it is there.
    func startPack(_ name: String) async -> String? {
        do {
            let path = try await keeper.startPack(name)
            say(nil)
            collect(in: path)
            return path
        } catch {
            tellProblem(error.localizedDescription)
            return nil
        }
    }

    func collect(in pack: String) { setCollecting(pack) }
    func finishPack() { setCollecting(nil) }

    // MARK: Changing

    func add(_ capture: Capture, to pack: Pack) { change([capture.path]) { try $0.add($1, toPack: pack.path) } }
    func takeOut(_ capture: Capture) { letGo(capture) }
    func discardFromPack(_ path: String) { change([path]) { try $0.discardFromPack($1) } }
    func discardPack(_ pack: Pack) {
        if collectingPath == pack.path { finishPack() }
        change([pack.path]) { try $0.discardPack($1) }
    }

    func addNote(_ text: String, to pack: Pack) { change([pack.path]) { try $0.addNote(text, toPack: $1) } }

    /// For agents: only into the pack that is being collected.
    func addProof(_ path: String, note: String?) async throws -> String? {
        guard let pack = collecting else { return nil }
        defer { refresh() }
        return try await keeper.addCopy(of: path, toPack: pack.path, note: note)
    }

    // MARK: Handing over

    func text(of pack: Pack) async -> String { pack.text(stills: await scratch.stills(of: pack.captures), marked: await scratch.marked(pack.captures)) }

    func copyForAgent(_ pack: Pack) {
        handOver(pack) { state in
            let text = await state.text(of: pack)
            NSPasteboard.general.clearContents()
            return NSPasteboard.general.setString(text, forType: .string) ? "Copied. Paste it to your agent." : nil
        }
    }

    func copyReport(_ pack: Pack) {
        handOver(pack) { state in
            guard let file = await state.report(pack) else { return nil }
            NSPasteboard.general.clearContents()
            return NSPasteboard.general.writeObjects([file as NSURL]) ? "Copied a PDF. Paste it into a message or a folder." : nil
        }
    }

    func saveReport(_ pack: Pack) {
        handOver(pack) { state in
            guard let file = await state.report(pack), let data = try? Data(contentsOf: file) else { return nil }
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.pdf]
            panel.nameFieldStringValue = pack.name + ".pdf"
            NSApp.activate()
            guard await panel.begin() == .OK, let place = panel.url else { return "" }
            // Puddle's own window has closed by now, so Finder shows it, and an alert says what went wrong.
            do {
                try data.write(to: place, options: .atomic)
                NSWorkspace.shared.activateFileViewerSelecting([place])
            } catch { state.alert("Could not save “\(place.lastPathComponent)”.", error.localizedDescription) }
            return ""
        }
    }

    private func report(_ pack: Pack) async -> URL? {
        guard let file = try? await scratch.report(named: pack.name) else { return nil }
        return await PackReport.write(pack, stills: await scratch.stills(of: pack.captures), to: file) ? file : nil
    }

    /// One at a time. `work` returns what to say, and nothing when it went wrong.
    private func handOver(_ pack: Pack, _ work: @escaping (AppState) async -> String?) {
        guard !isHandingOver else { return }
        isHandingOver = true
        Task {
            let said = await work(self)
            isHandingOver = false
            if let said { say(said.isEmpty ? nil : said) } else { tellProblem("Could not make this from “\(pack.name)”.") }
        }
    }
}
