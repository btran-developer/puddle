import PuddleCore
import QuickLookThumbnailing
import SwiftUI

struct PanelView: View {
    let state: AppState
    let agents: AgentDesk?
    var updates = Updates.shared
    enum Tab { case puddle, kept, packs }
    @State private var tab: Tab
    @State private var openedPack: String?
    @State private var query: String
    /// Asked at the start, because without it catching ends when the Mac restarts, and nobody notices.
    @State private var opensAtLogin = true

    init(state: AppState, agents: AgentDesk? = nil, query: String = "", tab: Tab = .puddle, openedPack: String? = nil) {
        self.state = state
        self.agents = agents
        _query = State(initialValue: query)
        _tab = State(initialValue: tab)
        _openedPack = State(initialValue: openedPack)
    }

    private var isSearching: Bool { !query.allSatisfy(\.isWhitespace) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if let message = state.message { Notice(text: message.text, button: "OK", isProblem: message.isProblem) { state.say(nil) } }
            if let version = updates.ready { Notice(text: "Puddle \(version) is here.", button: "Restart Puddle") { updates.restart() } }
            if let answer = updates.answer { Notice(text: answer.text, button: answer.isOver ? "OK" : nil, isProblem: answer.isProblem) { updates.forgetAnswer() } }
            if state.turnedOn == nil { welcome } else { list }
            if let last = agents?.last {
                Text(last).font(.caption).foregroundStyle(.secondary).lineLimit(2).padding(.horizontal, 14).padding(.bottom, 8).help(last)
            }
            Divider()
            if let last = state.undoable {
                UndoLine(text: last.text) { state.undo() }.padding(.horizontal, 12).padding(.vertical, 8)
                Divider()
            }
            footer
        }
        .frame(width: 360)
        .background(TipsAlways())
        .onChange(of: state.warningClicks, initial: true) { if state.warningClicks > 0 { (tab, query) = (.puddle, "") } }
    }

    private var header: some View {
        HStack(spacing: 12) {
            PondView(scenery: state.scenery)
            VStack(alignment: .leading, spacing: 3) {
                Text(state.greeting).font(.headline).fixedSize(horizontal: false, vertical: true)
                if state.isPaused { Text("Paused. New captures stay in \(state.sourceName).").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Puddle picks up your new screenshots and recordings from \(state.sourceName).")
            Text("Unkept ones go to the Trash after \(Drying.days) days, with a day's warning. Press Keep on any you need for longer.")
                .foregroundStyle(.secondary)
            Text("They live in Pictures, in a folder called Puddle. What is already in \(state.sourceName) stays there until you say so.")
                .foregroundStyle(.secondary)
            Text("Puddle is the frog in the menu bar. Can't see it there? Open Puddle again, and this window comes back.")
                .foregroundStyle(.secondary)
            Toggle("Open at Login", isOn: $opensAtLogin).help("Without it, Puddle catches nothing after a restart until you open it")
            Button("Start Catching") {
                state.turnOn()
                if opensAtLogin != state.startsAtLogin { state.setStartsAtLogin(opensAtLogin) }
            }
            .buttonStyle(.borderedProminent).tint(Look.frog)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding([.horizontal, .bottom], 14)
    }

    @ViewBuilder private var list: some View {
        ForEach(state.look.problems, id: \.self) { Notice(text: $0, button: nil, isProblem: true) {} }
        if state.look.isLockedOut {
            Notice(text: "macOS doesn't let Puddle read \(state.sourceName), so new captures stay there.", button: "Open Settings", isProblem: true) { state.openPrivacy() }
        }
        if !state.look.older.isEmpty {
            Notice(text: Voice.tidy(state.look.older.count, folder: state.sourceName), button: "Move into Puddle") { state.tidy() }
                .help("They get the full \(Drying.days) days from now.")
        }
        if let fix = state.fixes.first {
            let more = state.fixes.count - 1
            Notice(text: "An agent has a fix for “\(fix.before.name)”." + (more == 0 ? "" : " \(more) more after it."), button: "Compare") { state.compare(fix) }
        }
        if let pack = state.collecting {
            Notice(text: "New captures go into “\(pack.name)”.", button: "Finish") { state.finishPack() }
        }
        Picker("Show", selection: $tab) {
            Text("In the puddle").tag(Tab.puddle)
            Text("Kept").tag(Tab.kept)
            Text("Packs").tag(Tab.packs)
        }
        .pickerStyle(.segmented).labelsHidden().padding(.horizontal, 12).padding(.bottom, 8)
        VStack(alignment: .leading, spacing: 0) {
            if tab != .packs || !state.look.packs.contains(where: { $0.path == openedPack }) {
                TextField("Search names and the text inside", text: $query)
                    .textFieldStyle(.roundedBorder).padding(.horizontal, 12).padding(.bottom, 8)
            }
            if tab == .packs { PacksView(state: state, query: query, opened: $openedPack) } else { captureList }
        }
        .frame(height: ListRoom.height(puddle: loose(kept: false), lastDay: state.nearlyDry, kept: loose(kept: true), hasPacks: !state.look.packs.isEmpty), alignment: .top)
        .task(id: firstOnes) { await Thumbnail.prepare(firstOnes) }
    }

    /// Without those in packs, which these two lists don't show.
    private func loose(kept isKept: Bool) -> Int { state.look.captures.count { $0.isKept == isKept && $0.pack == nil } }

    /// What each tab shows first, so that its pictures are there when somebody goes to it.
    private var firstOnes: [Capture] {
        [false, true].flatMap { isKept in state.look.captures.lazy.filter { $0.isKept == isKept && $0.pack == nil }.prefix(8) } + state.look.packs.prefix(8).compactMap(\.captures.first)
    }

    @ViewBuilder private var captureList: some View {
        let captures = state.captures(kept: tab == .kept, matching: query), now = Date.now
        // What goes first comes first. A search has its own order.
        let soon = isSearching || tab == .kept ? [] : captures.filter { $0.isOnLastDay(now: now) }
        let others = soon.isEmpty ? captures : captures.filter { !$0.isOnLastDay(now: now) }
        if captures.isEmpty {
            Text(isSearching ? nothingFound : tab == .kept ? "Captures you keep show up here." : "New captures show up here.")
                .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 2) {
                    if !soon.isEmpty {
                        title(soon.count == 1 ? "Goes to the Trash within a day" : "Go to the Trash within a day")
                        rows(soon)
                        if !others.isEmpty { title("Later") }
                    }
                    rows(others)
                }
                .padding(.horizontal, 6).padding(.bottom, 6)
            }
        }
    }

    private func rows(_ captures: [Capture]) -> some View {
        ForEach(captures) { Row(capture: $0, state: state, query: isSearching ? query : "") }
    }

    private func title(_ text: String) -> some View {
        Text(text).font(.caption).fontWeight(.semibold).foregroundStyle(.secondary).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 22, maxHeight: 22, alignment: .leading).accessibilityAddTraits(.isHeader)
    }

    private var nothingFound: String {
        let captures = state.captures(kept: tab != .kept, matching: query).count, packs = state.packs(matching: query).count
        let places = [
            captures == 0 ? nil : "\(captures) " + (tab == .kept ? "in the puddle" : "among the kept ones"), packs == 0 ? nil : packs == 1 ? "1 pack" : "\(packs) packs",
        ].compactMap(\.self)
        return places.isEmpty ? "Nothing has these words." : "Nothing here, but \(places.joined(separator: " and "))."
    }

    private var footer: some View {
        HStack {
            Button("Open Folder") { state.openFolder() }
            Spacer()
            Menu {
                if state.turnedOn != nil {
                    Button(state.isPaused ? "Resume Catching" : "Pause Catching") { state.setPaused(!state.isPaused) }
                }
                Toggle("Open at Login", isOn: Binding { state.startsAtLogin } set: { state.setStartsAtLogin($0) })
                if let agents { AgentsMenu(desk: agents) }
                if updates.isPossible {
                    Divider()
                    Toggle("Keep Puddle Up to Date", isOn: Binding { updates.isOn } set: { updates.isOn = $0 })
                    Button("Check for Updates…") { updates.check() }
                }
                Divider()
                Button("Read the Manual") { state.openManual() }
                Button("About Puddle \(Build.current.name)") { AboutWindow.shared.show() }
                Button("Quit Puddle") { NSApp.terminate(nil) }.keyboardShortcut("q")
            } label: { Image(systemName: "ellipsis.circle") }
                .menuIndicator(.hidden).fixedSize().help("Pause, open at login, agents, updates, manual, version and quit").accessibilityLabel("More")
        }
        .buttonStyle(.borderless).menuStyle(.borderlessButton).padding(.horizontal, 12).padding(.vertical, 8)
    }
}

private struct AgentsMenu: View {
    let desk: AgentDesk

    var body: some View {
        Menu("Agents") {
            if desk.isSetUp {
                Button("Remove Puddle from Your Agents") { desk.remove() }
            } else {
                Button("Tell Your Agents About Puddle") { desk.setUp() }
            }
            if !desk.allowed.isEmpty {
                Section("May see your captures") {
                    ForEach(desk.allowed, id: \.self) { project in
                        Button("Stop Allowing “\((project as NSString).lastPathComponent)”") { desk.stopAllowing(project) }
                    }
                }
            }
        }
    }
}

/// Shows tooltips also while another app is in front, which is the usual state for a menu bar window. macOS leaves them out otherwise.
struct TipsAlways: NSViewRepresentable {
    final class Finder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.allowsToolTipsWhenApplicationIsInactive = true
        }
    }

    func makeNSView(context: Context) -> Finder { Finder() }
    func updateNSView(_ view: Finder, context: Context) {}
}

struct Notice: View {
    let text: String
    let button: String?
    /// Something is wrong: a sign and a border, so that it doesn't pass for good news. Never the color alone.
    var isProblem = false
    let action: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            if isProblem { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Look.warm).accessibilityLabel("Problem") }
            Text(text).font(.callout).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let button { Button(button, action: action).controlSize(.small) }
        }
        .padding(8)
        .background(isProblem ? AnyShapeStyle(Look.warm.opacity(0.12)) : AnyShapeStyle(.quaternary.opacity(0.6)), in: .rect(cornerRadius: 8))
        .overlay { if isProblem { RoundedRectangle(cornerRadius: 8).strokeBorder(Look.warm.opacity(0.6)) } }
        .padding(.horizontal, 12).padding(.bottom, 8)
    }
}

private struct Row: View {
    let capture: Capture
    let state: AppState
    let query: String
    @State private var isHovered = false

    /// macOS's own names all begin alike and get cut where they differ, so those show the time instead.
    private var title: String {
        capture.hasDefaultName ? capture.taken.formatted(.dateTime.month(.abbreviated).day().hour().minute().second()) : capture.name
    }

    private var isCopied: Bool { state.copied == capture.path }

    var body: some View {
        HStack(spacing: 10) {
            Thumbnail(capture: capture)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).lineLimit(1).truncationMode(.middle).help(capture.name)
                if isCopied {
                    Text("Copied").font(.caption)
                } else if let line = Search.line(query, in: state.words[capture.path]) {
                    Text("“\(line)”").font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.tail).help(line)
                } else { HStack(spacing: 6) {
                    if let days = capture.daysLeft(now: .now) {
                        PuddleMark(daysLeft: days)
                        Text(Voice.daysLeft(days))
                    } else {
                        Text(capture.isKept ? "Kept" : "Stays, because it can't be marked")
                    }
                    if let pins = capture.pins {
                        Text(pins.summary)
                    } else {
                        Text(capture.taken, format: .relative(presentation: .named)).foregroundStyle(.tertiary)
                    }
                }
                .font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 0)
            if capture.takesPins {
                Button { state.pin(capture) } label: { Image(systemName: "mappin.and.ellipse") }
                    .buttonStyle(.borderless).help("Pin notes to this screenshot").accessibilityLabel("Pin notes to \(capture.name)")
                    .opacity(isHovered || capture.pins != nil ? 1 : 0.35)
            }
            if capture.kind == .recording {
                Button { state.showStills(capture) } label: { Image(systemName: "film.stack") }
                    .buttonStyle(.borderless).help("Turn this recording into stills").accessibilityLabel("Stills from \(capture.name)")
                    .opacity(isHovered ? 1 : 0.35)
            }
            Button { state.copy(capture) } label: { Image(systemName: isCopied ? "checkmark" : "doc.on.doc").frame(width: 16) }
                .buttonStyle(.borderless).help(capture.kind == .screenshot ? "Copy this screenshot" : "Copy this recording").accessibilityLabel("Copy \(capture.name)")
                .opacity(isHovered || isCopied ? 1 : 0.35)
            if !capture.isKept { Button("Keep") { state.keep(capture) }.controlSize(.small).accessibilityLabel("Keep \(capture.name)") }
        }
        .padding(6).frame(height: 56)
        .background(isHovered ? AnyShapeStyle(.quaternary.opacity(0.6)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { state.open(capture) }
        .onDrag { NSItemProvider(contentsOf: capture.url) ?? NSItemProvider() }
        .contextMenu {
            Button("Open") { state.open(capture) }
            if capture.takesPins { Button("Pin Notes…") { state.pin(capture) } }
            if capture.kind == .recording { Button("Turn into Stills…") { state.showStills(capture) } }
            if let fix = state.fix(for: capture) { Button("Compare Before and After…") { state.compare(fix) } }
            Button("Copy") { state.copy(capture) }
            Button("Show in Finder") { state.reveal(capture) }
            Divider()
            if capture.isKept { Button("Put Back in the Puddle") { state.letGo(capture) } } else { Button("Keep") { state.keep(capture) } }
            if !state.look.packs.isEmpty {
                Menu("Add to Pack") { ForEach(state.look.packs.prefix(10)) { pack in Button(pack.name) { state.add(capture, to: pack) } } }
            }
            Button("Move to Trash") { state.discard(capture) }
        }
    }
}

struct Thumbnail: View {
    let capture: Capture
    @State private var picture: CGImage?
    /// The last picture of each, because a row is made anew each time its tab opens, and would be gray for a moment.
    private static let made = { let cache = NSCache<NSString, CGImage>(); cache.countLimit = 300; return cache }()

    init(capture: Capture) {
        self.capture = capture
        _picture = State(initialValue: Self.made.object(forKey: capture.path as NSString))
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5).fill(.quaternary)
            if let picture { Image(decorative: picture, scale: 2).resizable().scaledToFill() }
            if capture.kind == .recording { Image(systemName: "play.circle.fill").foregroundStyle(.white, .black.opacity(0.5)) }
        }
        .frame(width: 60, height: 42).clipShape(.rect(cornerRadius: 5))
        // Also when there is one, because somebody may have changed the file.
        .task(id: capture.path) {
            let new = await Self.make(capture.url)
            guard !Task.isCancelled else { return }
            picture = new
            Self.keep(new, for: capture)
        }
    }

    /// Before anybody sees them.
    static func prepare(_ captures: [Capture]) async {
        for capture in captures where made.object(forKey: capture.path as NSString) == nil {
            if Task.isCancelled { return }
            keep(await make(capture.url), for: capture)
        }
    }

    private static func keep(_ picture: CGImage?, for capture: Capture) {
        if let picture { made.setObject(picture, forKey: capture.path as NSString) } else { made.removeObject(forKey: capture.path as NSString) }
    }

    @concurrent private nonisolated static func make(_ url: URL) async -> CGImage? {
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 60, height: 42), scale: 2, representationTypes: .thumbnail)
        return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).cgImage
    }
}
