import AppKit
import Observation
import PuddleCore

/// Answers the `puddle` command, after asking once for each project. This guides agents that behave. It is no lock, because the captures are ordinary files.
@Observable
final class AgentDesk {
    private(set) var allowed: [String]
    private(set) var isSetUp = false
    /// What an agent got last, for the person to see.
    private(set) var last: String?

    @ObservationIgnored private let state: AppState
    @ObservationIgnored private let settings: UserDefaults
    @ObservationIgnored private let box: Mailbox
    /// Asks the person about a project, by its folder.
    @ObservationIgnored private let ask: @MainActor (String) async -> Bool
    @ObservationIgnored private var watch: FolderWatch?
    @ObservationIgnored private var isAnswering = false
    @ObservationIgnored private var isAsking = false
    @ObservationIgnored private var desk = Desk()
    @ObservationIgnored private var refused: [String: Date] = [:]
    @ObservationIgnored private let skill = AgentSkill(
        home: TestCopy.current?.home ?? NSHomeDirectory(), command: AgentDesk.command)
    static var command: String { Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/puddle").path }

    init(state: AppState, settings: UserDefaults, box: Mailbox = Mailbox(), ask: @escaping @MainActor (String) async -> Bool = { await AgentDesk.ask($0) }) {
        self.state = state
        self.box = box
        self.ask = ask
        self.settings = settings
        allowed = settings.stringArray(forKey: "allowedProjects") ?? []
    }

    func start() {
        skill.refresh()
        isSetUp = skill.isInstalled
        openBox()
    }

    func openBox() {
        guard (try? box.open()) != nil else { return }
        // macOS tidies its temporary folder now and then, also this one.
        watch = FolderWatch(box.folder) { [weak self] in
            guard let self else { return }
            if watch?.isAlive == false { openBox() }
            answerAll()
        }
        answerAll()
    }

    // MARK: Setting up

    func setUp() {
        let problem = skill.install()
        isSetUp = skill.isInstalled
        if let problem { state.tellProblem(problem) } else { state.say("Your agents know about Puddle from their next session on.") }
    }

    func remove() {
        let problem = skill.uninstall()
        isSetUp = skill.isInstalled
        state.tellProblem(problem)
    }

    func stopAllowing(_ project: String) { setAllowed(allowed.filter { $0 != project }) }

    private func setAllowed(_ projects: [String]) {
        allowed = projects
        settings.set(projects, forKey: "allowedProjects")
    }

    // MARK: Answering

    private func answerAll() {
        // Taken at once, also while a question is open: to the command, a request that nobody takes means that Puddle is closed.
        desk.take(box.take(), standing: standing)
        answerReady()
        askNext()
    }

    /// One after another, also while a question about another project is open.
    private func answerReady() {
        guard !isAnswering else { return }
        isAnswering = true
        Task {
            while let request = desk.next() { box.answer(request, with: await answer(request)) }
            isAnswering = false
        }
    }

    /// One after another, so there is never more than one question on the screen.
    private func askNext() {
        guard !isAsking else { return }
        isAsking = true
        Task {
            while let project = desk.question {
                if await ask(project) { setAllowed(allowed.filter { $0 != project } + [project]) } else { refused[project] = .now }
                desk.settle(project)
                answerReady()
            }
            isAsking = false
        }
    }

    private func standing(_ project: String) -> Desk.Standing {
        if allowed.contains(project) { return .allowed }
        // An agent that asks again and again doesn't get another question at once.
        if let no = refused[project], Date.now.timeIntervalSince(no) < 600 { return .refused }
        return .unknown
    }

    private func answer(_ request: Mailbox.Request) async -> Mailbox.Answer {
        // Looked up again, because somebody can take a yes back meanwhile.
        guard standing(request.project) == .allowed else { return .init(problem: "the user didn't allow it") }
        let project = (request.project as NSString).lastPathComponent
        if case .add(let path) = request.call {
            do {
                let new = try await state.addCopy(of: path)
                note("“\(project)” added \((new as NSString).lastPathComponent)")
                return .init(lines: [new])
            } catch { return .init(problem: "could not add \(path). It has to be a picture or a movie that Puddle may read") }
        }
        if case .addToPack(let path, let note) = request.call {
            do {
                guard let new = try await state.addProof(path, note: note) else { return .init(problem: "the user isn't collecting a pack now. Only they can start one, in Puddle") }
                self.note("“\(project)” added \((new as NSString).lastPathComponent) to your pack")
                return .init(lines: [new])
            } catch { return .init(problem: "could not add \(path). It has to be a picture or a movie that Puddle may read") }
        }
        if case .pack(let words) = request.call {
            _ = await state.settled(needsWords: request.call.needsWords)
            guard let pack = AgentCall.pick(words, from: state.look.packs, collecting: state.collectingPath) else { return .init(problem: "no such pack") }
            self.note("“\(project)” got the pack \(pack.name)")
            return .init(lines: [await state.text(of: pack)])
        }
        if case .addFix(let path, let before, let words) = request.call {
            do {
                let new = try await state.addFix(path, for: before, note: words)
                note("“\(project)” has a fix for \((before as NSString).lastPathComponent)")
                return .init(lines: [new])
            } catch Pond.FixProblem.noBefore {
                return .init(problem: "\(before) isn't a picture in Puddle. It may have moved: `puddle notes` prints where it is now")
            } catch { return .init(problem: "could not add \(path). It has to be a picture that Puddle may read") }
        }
        if case .answer(let words) = request.call {
            guard let fix = AgentCall.pick(words, from: Fix.all(in: await state.settled(needsWords: request.call.needsWords))) else { return .init(problem: "no such fix") }
            return .init(lines: fix.lines())
        }
        if case .stills = request.call {
            guard let recording = request.call.pick(from: await state.settled(needsWords: request.call.needsWords), words: [:]).first else { return .init(problem: "no such recording. Recordings are found only by their name") }
            let steps = await state.scratch.steps(of: recording)
            guard !steps.isEmpty else { return .init(problem: "can't read the recording at \(recording.path)") }
            note("“\(project)” got \(steps.count) stills from \(recording.name)")
            return .init(lines: [recording.stepText(steps)])
        }
        if case .notes = request.call {
            let found = request.call.pick(from: await state.settled(needsWords: request.call.needsWords), words: state.words)
            guard let first = found.first else { return .init(problem: "nothing is pinned to a picture with these words. The user pins notes in Puddle, with Pin Notes") }
            note("“\(project)” got your notes on \(first.name)")
            var lines = [await state.pinText(of: first)]
            if found.count > 1 { lines.append("\nOther pictures with notes, newest first: " + found.dropFirst().prefix(AgentCall.most).map(\.name).joined(separator: ", ")) }
            return .init(lines: lines)
        }
        let found = request.call.pick(from: await state.settled(needsWords: request.call.needsWords), words: state.words)
        guard let first = found.first else { return .init(problem: "nothing found") }
        note(found.count == 1 ? "“\(project)” got \(first.name)" : "“\(project)” got \(found.count) captures")
        return .init(lines: found.map(\.path))
    }

    private func note(_ text: String) { last = text + ", " + Date.now.formatted(date: .omitted, time: .shortened) }

    /// From the run loop, not straight from the task: a task holds the main queue, and then Puddle catches nothing while the question is open.
    private static func ask(_ project: String) async -> Bool {
        await withCheckedContinuation { answered in
            RunLoop.main.perform(inModes: [.common]) { MainActor.assumeIsolated { answered.resume(returning: askNow(project)) } }
        }
    }

    private static func askNow(_ project: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Let agents in “\((project as NSString).lastPathComponent)” use your captures?"
        alert.informativeText = "An agent working in \((project as NSString).abbreviatingWithTildeInPath) wants to use Puddle. It could then look at any capture in it, and add new ones. You can take this back in Puddle's menu, under Agents."
        // First, so that Return means no: the question can come up while somebody is typing.
        alert.addButton(withTitle: "Don't Allow")
        alert.addButton(withTitle: "Allow")
        NSApp.activate()
        let patience = Timer(timeInterval: 120, repeats: false) { _ in MainActor.assumeIsolated { NSApp.abortModal() } }
        RunLoop.main.add(patience, forMode: .common)
        defer { patience.invalidate() }
        return alert.runModal() == .alertSecondButtonReturn
    }
}
