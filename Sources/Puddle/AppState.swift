import AppKit
import Observation
import PuddleCore
import ServiceManagement
import SwiftUI

@Observable
final class AppState {
    /// What is there, without what is on its way to the Trash.
    var look: Keeper.Look { onItsWay.isEmpty ? found : found.without(onItsWay) }
    private var found = Keeper.Look()
    /// The last thing somebody did, while it can be taken back.
    private(set) var undoable: Undoable?
    /// Paths that look gone already. A few at most: the one that can be taken back, and one that is just going.
    private var onItsWay: Set<String> = []
    /// What came of the last thing somebody did, when that needs words.
    private(set) var message: Message?
    /// The path of the capture that was just copied, for a moment.
    private(set) var copied: String?
    private(set) var turnedOn: Date?
    private(set) var isPaused: Bool
    private(set) var startsAtLogin = false
    /// The words in each capture, by path.
    private(set) var words: [String: String] = [:]
    /// The path of the pack that new captures go into.
    private(set) var collectingPath: String?
    /// Counts how often somebody clicked the warning, so that the window shows what it is about.
    private(set) var warningClicks = 0
    /// While a report or a text for an agent is being made.
    var isHandingOver = false

    let pond: Pond
    @ObservationIgnored let keeper: Keeper
    @ObservationIgnored let scratch: Scratch
    @ObservationIgnored private let pinWindows = PinWindows()
    @ObservationIgnored private let compareWindows = CompareWindows()
    @ObservationIgnored private let stillsWindows = StillsWindows()
    @ObservationIgnored private let reader: Reader
    @ObservationIgnored private var index = Search.Index()
    @ObservationIgnored private let settings: UserDefaults
    @ObservationIgnored private let notices: Notices?
    @ObservationIgnored private var watches: [String: FolderWatch] = [:]
    @ObservationIgnored private var isLooking = false
    @ObservationIgnored private var looksAgain = false
    @ObservationIgnored private var soon: Task<Void, Never>?
    @ObservationIgnored private var secondLook: Task<Void, Never>?
    @ObservationIgnored private var messageGoes: Task<Void, Never>?
    @ObservationIgnored private var undoableGoes: Task<Void, Never>?
    private struct UnsavedNote { let id = UUID(), text: String, path: String, was: String? }
    /// Notes in packs that are on their way to the disk, in order.
    @ObservationIgnored private var unsavedNotes: [UnsavedNote] = []

    /// - Parameter source: where captures are looked for. Nothing for the folder that macOS saves them in.
    init(pond: Pond, settings: UserDefaults, notices: Notices?, words: URL? = nil, scratch: Scratch = Scratch(), source: String? = nil) {
        self.pond = pond
        self.settings = settings
        self.notices = notices
        self.scratch = scratch
        keeper = Keeper(pond: pond, source: source)
        reader = Reader(file: words)
        turnedOn = settings.object(forKey: "turnedOn") as? Date
        isPaused = settings.bool(forKey: "paused")
        collectingPath = settings.string(forKey: "collecting")
    }

    static func real() -> AppState {
        if let copy = TestCopy.current {
            try? copy.prepare()
            return AppState(
                pond: TestTools.pond(copy), settings: .standard, notices: nil, words: URL(fileURLWithPath: copy.words), scratch: Scratch(folder: copy.scratch), source: copy.desktop)
        }
        let words = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Puddle/words.json")
        let root = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0].appendingPathComponent("Puddle").path
        return AppState(pond: Pond(root: root, stamps: FileStamps(), trash: MacTrash()), settings: .standard, notices: Notices(), words: words)
    }

    // MARK: What the window shows

    var drying: [Capture] { look.captures.filter(\.isInPuddle) }
    var kept: [Capture] { look.captures.filter(\.isKept) }
    var lastDay: [Capture] { let now = Date.now; return drying.filter { $0.isOnLastDay(now: now) } }
    var nearlyDry: Int { lastDay.count }
    var sourceName: String { FileManager.default.displayName(atPath: look.source) }
    var scenery: Scenery { turnedOn == nil ? .hello : Scenery(drying: drying.count, nearlyDry: nearlyDry) }
    var detour: Detour? { Detour(isOn: turnedOn != nil, isPaused: isPaused, isBlocked: look.isLockedOut, isCollecting: collecting != nil) }
    var greeting: String { turnedOn == nil ? Voice.hello : Voice.greeting(drying: drying.count, nearlyDry: nearlyDry, kept: kept.count) }

    func captures(kept isKept: Bool, matching query: String) -> [Capture] {
        index.matching(query, in: look.captures.filter { $0.isKept == isKept && $0.pack == nil }, texts: words)
    }

    /// For agents: what is here once everything that was just taken has come in.
    /// - Parameter needsWords: whether to wait for the words in new captures, too, or a search would miss them.
    func settled(needsWords: Bool) async -> [Capture] {
        refresh()
        for _ in 0..<50 {
            try? await Task.sleep(for: .milliseconds(200))
            if !isLooking, !look.isWaiting, !needsWords || look.captures.allSatisfy({ $0.kind == .recording || words[$0.path] != nil }) { break }
        }
        return look.captures
    }

    // MARK: Looking

    func start() {
        startsAtLogin = SMAppService.mainApp.status == .enabled
        notices?.listen(keep: { [weak self] in self?.keepWarned($0) }, open: { [weak self] in self?.showWarned() })
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { self.refresh() }
        }
        // Runs at once, on the main thread, before the app is gone.
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { _ in
            MainActor.assumeIsolated { self.saveBeforeQuitting() }
        }
        // Days pass without any file changing.
        Task {
            while !Task.isCancelled {
                refresh()
                try? await Task.sleep(for: .seconds(900))
            }
        }
    }

    func refresh() {
        guard !isLooking else { looksAgain = true; return }
        isLooking = true
        Task {
            repeat {
                looksAgain = false
                let new = await keeper.look(turnedOn: turnedOn, isPaused: isPaused, collecting: collectingPath)
                show(new)
            } while looksAgain
            isLooking = false
        }
    }

    private func show(_ new: Keeper.Look) {
        found = new
        index.forget(allBut: new.captures)
        // Only when Puddle could really look, and didn't just begin with this pack.
        if new.sawPacks, let path = collectingPath, path == new.collecting, collecting == nil {
            setCollecting(nil)
            tellProblem("The pack “\((path as NSString).lastPathComponent)” was moved or renamed, so new captures go into the puddle again.")
        }
        notices?.tell(isNew: new.warned > 0, lastDay: lastDay, dried: new.dried)
        watch([pond.captures, pond.kept, pond.packs] + (collecting.map { [$0.path] } ?? []) + (turnedOn != nil && !new.isLockedOut ? [new.source] : []))
        readWords()
        guard new.isWaiting else { return }
        soon?.cancel()
        soon = Task {
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { refresh() }
        }
    }

    private func readWords() {
        // Also what is on its way to the Trash, because it can still come back.
        let captures = found.captures, isWhole = found.isWhole
        Task {
            if isWhole { await scratch.forget(allBut: captures) }
            guard let words = await reader.read(captures, isWhole: isWhole) else { return }
            self.words = words
            // Something came while it was reading.
            if found.captures.map(\.path) != captures.map(\.path) { readWords() }
        }
    }

    /// For pictures: shows these without looking anywhere.
    func showSample(_ captures: [Capture], packs: [Pack] = [], words: [String: String]) {
        self.words = words
        found = Keeper.Look(captures: captures, packs: packs, source: "/Desktop")
        collectingPath = packs.first?.path
        isPaused = false
    }

    private func watch(_ folders: [String]) {
        for path in watches.keys where !folders.contains(path) { watches[path] = nil }
        for path in folders where watches[path]?.isAlive != true { watches[path] = FolderWatch(path) { [weak self] in self?.folderChanged() } }
    }

    /// A folder says when a file arrives, but not when macOS marks it as a capture afterwards. So this looks once more a little later.
    private func folderChanged() {
        refresh()
        secondLook?.cancel()
        secondLook = Task {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { refresh() }
        }
    }

    // MARK: Doing

    func turnOn() {
        turnedOn = .now
        settings.set(turnedOn, forKey: "turnedOn")
        setPaused(false)
        notices?.ask()
    }

    func setPaused(_ paused: Bool) {
        // Captures made during a break stay where they are, and count as older ones.
        if isPaused, !paused { turnedOn = .now; settings.set(turnedOn, forKey: "turnedOn") }
        isPaused = paused
        settings.set(paused, forKey: "paused")
        refresh()
    }

    func setStartsAtLogin(_ starts: Bool) {
        do {
            if starts { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            say(nil)
        } catch { tellProblem("Could not change this: \(error.localizedDescription)") }
        startsAtLogin = SMAppService.mainApp.status == .enabled
    }

    func setCollecting(_ pack: String?) {
        collectingPath = pack
        settings.set(pack, forKey: "collecting")
        refresh()
    }

    func tidy() { change(look.older) { try $0.add($1, now: .now) } }

    func change(_ paths: [String], _ change: @escaping @Sendable (Pond, String) throws -> Void) {
        Task {
            tellProblem(await keeper.change(paths, change))
            refresh()
        }
    }

    // MARK: Taking back

    /// One at a time, so the one before can't be taken back any more.
    func offer(_ new: Undoable) {
        finishUndoable()
        undoable = new
        if case .trash(let path, _, _) = new.kind { onItsWay.insert(path) }
        AccessibilityNotification.Announcement(new.text).post()
        undoableGoes = Task {
            try? await Task.sleep(for: .seconds(Undoable.seconds))
            if !Task.isCancelled { finishUndoable() }
        }
    }

    /// The last thing somebody did, which then doesn't happen any more.
    func takeUndoable() -> Undoable? {
        undoableGoes?.cancel()
        defer { undoable = nil }
        if case .trash(let path, _, _) = undoable?.kind { onItsWay.remove(path) }
        return undoable
    }

    /// From here on it can't be taken back.
    private func finishUndoable() {
        undoableGoes?.cancel()
        guard let last = undoable else { return }
        undoable = nil
        guard case .trash(let path, _, let change) = last.kind else { return }
        Task {
            // Somebody may have moved it meanwhile, and then it stays there.
            if FileManager.default.fileExists(atPath: path), let problem = await keeper.change([path], change) { tellProblem(problem) }
            // Only once the list knows that it is gone, or it would show up for a moment.
            show(await keeper.look(turnedOn: turnedOn, isPaused: isPaused, collecting: collectingPath))
            onItsWay.remove(path)
        }
    }

    func addCopy(of path: String) async throws -> String {
        defer { refresh() }
        return try await keeper.addCopy(of: path)
    }

    /// What came of something, for the window to show.
    struct Message: Equatable {
        let text: String
        /// Something went wrong. It looks different, and stays until somebody has seen it.
        var isProblem = false
    }

    /// Good news leaves by itself.
    func say(_ text: String?) {
        show(text.map { Message(text: $0) })
        guard text != nil else { return }
        messageGoes = Task {
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { message = nil }
        }
    }

    /// - Parameter text: nothing when it went well. An older problem stays, because nobody may have seen it yet.
    func tellProblem(_ text: String?) { if let text { show(Message(text: text, isProblem: true)) } }

    private func show(_ new: Message?) {
        messageGoes?.cancel()
        message = new
        if let new { AccessibilityNotification.Announcement(new.text).post() }
    }

    /// For where Puddle's window has closed by now, such as after a panel of macOS.
    /// From the run loop, not straight from the task: a task holds the main queue, and then Puddle catches nothing while this is open.
    func alert(_ title: String, _ text: String) {
        RunLoop.main.perform(inModes: [.common]) {
            MainActor.assumeIsolated {
                let alert = NSAlert()
                alert.messageText = title
                alert.informativeText = text
                NSApp.activate()
                alert.runModal()
            }
        }
    }

    // MARK: The warning

    /// From the notification, which can be a day old. What somebody moved or cleared meanwhile stays where it is.
    func keepWarned(_ paths: [String]) {
        let there = paths.filter { ($0 as NSString).deletingLastPathComponent == pond.captures && FileManager.default.fileExists(atPath: $0) }
        guard !there.isEmpty else { return showWarned() }
        Task {
            let problem = await keeper.change(there) { try $0.keep($1) }
            tellProblem(problem)
            refresh()
            // Without a window, nobody would see that it went wrong.
            if problem != nil { showWarned() }
        }
    }

    private func showWarned() {
        warningClicks += 1
        MainWindow.shared.show()
    }

    // MARK: Stills

    func showStills(_ recording: Capture) { stillsWindows.show(recording, state: self) }

    // MARK: Pins

    func pin(_ capture: Capture) { pinWindows.show(capture, state: self) }

    /// Returns what went wrong.
    func savePins(_ pins: [Pin], on path: String) async -> String? {
        defer { refresh() }
        return await keeper.savePins(pins, on: path)
    }

    // MARK: Quitting

    /// Says to fields with words that aren't saved yet that it is time.
    static let lastCall = Notification.Name("dev.btran.puddle.lastCall")

    /// Writes what somebody typed a moment ago. Not through `keeper`, because nothing waits for a task once the app quits.
    func saveBeforeQuitting() {
        pinWindows.saveNow()
        NotificationCenter.default.post(name: Self.lastCall, object: nil)
        // One that `keeper` wrote meanwhile is refused here, because the note no longer says what it did before.
        for note in unsavedNotes { try? pond.setNote(note.text, at: note.path, was: note.was) }
        unsavedNotes = []
        // Somebody threw these away, and there is nobody left to take it back.
        if case .trash(let path, _, let change) = undoable?.kind, FileManager.default.fileExists(atPath: path) { try? change(pond, path) }
        undoable = nil
    }

    func setNote(_ text: String, at path: String, was: String?) {
        let note = UnsavedNote(text: text, path: path, was: was)
        unsavedNotes.append(note)
        Task {
            tellProblem(await keeper.change([path]) { try $0.setNote(text, at: $1, was: was) })
            unsavedNotes.removeAll { $0.id == note.id }
            refresh()
        }
    }

    // MARK: Fixes

    /// Fixes that wait for an answer.
    var fixes: [Fix] { Fix.waiting(in: look.captures) }

    func fix(for capture: Capture) -> Fix? {
        guard capture.tie != nil else { return nil }
        return Fix.all(in: look.captures).first { $0.after.path == capture.path || $0.before.path == capture.path }
    }

    func compare(_ fix: Fix) { compareWindows.show(fix, state: self) }

    /// Returns what went wrong, for the window with the pictures to say. The one in the menu bar has closed by then.
    func answerFix(_ fix: Fix, _ verdict: Tie.Verdict) async -> String? {
        let problem = await keeper.change([fix.after.path]) { pond, _ in try pond.answer(fix, verdict) }
        refresh()
        if problem == nil, verdict == .notYet { pin(fix.after) }
        return problem
    }

    /// For agents.
    func addFix(_ path: String, for before: String, note: String?) async throws -> String {
        defer { refresh() }
        return try await keeper.addFix(path, for: before, note: note)
    }

    /// For agents, with a copy of the picture that has the numbers in it.
    func pinText(of capture: Capture) async -> String { capture.pinText(marked: await scratch.marked(capture)) }

    /// - Parameter pins: as they were just saved, because the list may not show them yet.
    func pinText(at path: String, pins: [Pin]) async -> String? {
        guard let pins = Pins(pins, changed: .now) else { return nil }
        return await pinText(of: Capture(path: path, kind: .screenshot, isKept: false, taken: .now, stamp: nil, pins: pins))
    }

    func copy(_ capture: Capture) {
        Task {
            let picture = await Self.png(capture)
            // Before the clipboard is emptied, so that what was there stays.
            guard FileManager.default.isReadableFile(atPath: capture.path) else { return tellProblem("Could not copy “\(capture.name)”. Puddle can't read the file.") }
            let item = NSPasteboardItem()
            // The file for Finder and mail, the picture for everything that takes pictures.
            item.setString(capture.url.absoluteString, forType: .fileURL)
            if let picture { item.setData(picture, forType: .png) }
            NSPasteboard.general.clearContents()
            guard NSPasteboard.general.writeObjects([item]) else { return tellProblem("Could not copy “\(capture.name)”.") }
            await showCopied(capture)
        }
    }

    /// Says so on the capture itself, for a moment.
    func showCopied(_ capture: Capture, seconds: Double = 2) async {
        copied = capture.path
        AccessibilityNotification.Announcement("Copied").post()
        try? await Task.sleep(for: .seconds(seconds))
        if copied == capture.path { copied = nil }
    }

    @concurrent private nonisolated static func png(_ capture: Capture) async -> Data? {
        guard capture.kind == .screenshot, let data = FileManager.default.contents(atPath: capture.path) else { return nil }
        if capture.url.pathExtension.lowercased() == "png" { return data }
        return NSBitmapImageRep(data: data)?.representation(using: .png, properties: [:])
    }

    func open(_ capture: Capture) { NSWorkspace.shared.open(capture.url) }
    func reveal(_ capture: Capture) { NSWorkspace.shared.activateFileViewerSelecting([capture.url]) }
    func openFolder() { NSWorkspace.shared.open(URL(fileURLWithPath: pond.root)) }
    /// In the browser, where it has its form. Only a version made to be shared has a page of its own.
    func openManual() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        NSWorkspace.shared.open(Manual.page(release: Updates.shared.isPossible ? version : nil))
    }
    func openPrivacy() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") { NSWorkspace.shared.open(url) }
    }
}

/// Says when something in a folder changes. It says nothing about files that only grow, so the app looks again by itself while one settles.
final class FolderWatch {
    private let source: any DispatchSourceFileSystemObject
    private(set) var isAlive = true

    init?(_ path: String, changed: @escaping () -> Void) {
        let folder = open(path, O_EVTONLY | O_CLOEXEC)
        guard folder >= 0 else { return nil }
        source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: folder, eventMask: [.write, .delete, .rename], queue: .main)
        source.setEventHandler { [weak self] in
            guard let self else { return }
            // Another folder can have its name by now.
            if !source.data.isDisjoint(with: [.delete, .rename]) { isAlive = false }
            changed()
        }
        source.setCancelHandler { close(folder) }
        source.activate()
    }

    isolated deinit { source.cancel() }
}
