import AppKit
import SwiftUI

@main
enum Main {
    static func main() {
        let arguments = CommandLine.arguments
        // Neither touches your captures, settings or Trash.
        if arguments.contains("--check") { exit(SelfCheck.run() ? 0 : 1) }
        if let index = arguments.firstIndex(of: "--picture"), arguments.indices.contains(index + 1) {
            let search = arguments.firstIndex(of: "--search").flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
            exit(Picture.take(to: arguments[index + 1], isDark: arguments.contains("--dark"), isNew: arguments.contains("--new"), isEmpty: arguments.contains("--empty"), update: arguments.contains("--update"), latest: arguments.contains("--latest"), recording: arguments.contains("--recording"), results: arguments.contains("--results"), undo: arguments.contains("--undo"), packs: arguments.contains("--packs") ? .list : arguments.contains("--pack") ? .inside : .none, query: search ?? "") ? 0 : 1)
        }
        if let index = arguments.firstIndex(of: "--pins"), arguments.indices.contains(index + 1) { exit(Picture.pins(to: arguments[index + 1], isDark: arguments.contains("--dark"), undo: arguments.contains("--undo")) ? 0 : 1) }
        if let index = arguments.firstIndex(of: "--about"), arguments.indices.contains(index + 1) { exit(Picture.about(to: arguments[index + 1], isDark: arguments.contains("--dark")) ? 0 : 1) }
        if let index = arguments.firstIndex(of: "--compare"), arguments.indices.contains(index + 1) { exit(Picture.compare(to: arguments[index + 1], isDark: arguments.contains("--dark"), results: arguments.contains("--results")) ? 0 : 1) }
        if let index = arguments.firstIndex(of: "--stills"), arguments.indices.contains(index + 1) { exit(Picture.stills(to: arguments[index + 1], isDark: arguments.contains("--dark")) ? 0 : 1) }
        if let index = arguments.firstIndex(of: "--menu-bar"), arguments.indices.contains(index + 1) { exit(Picture.menuBar(to: arguments[index + 1], isDark: arguments.contains("--dark")) ? 0 : 1) }
        if let index = arguments.firstIndex(of: "--tabs"), arguments.indices.contains(index + 1) { exit(Picture.tabs(to: arguments[index + 1], isDark: arguments.contains("--dark")) ? 0 : 1) }
        if let index = arguments.firstIndex(of: "--film"), arguments.indices.contains(index + 1) { exit(Picture.film(to: arguments[index + 1]) ? 0 : 1) }
        if let index = arguments.firstIndex(of: "--report"), arguments.indices.contains(index + 1) { exit(Picture.report(to: arguments[index + 1], hasTall: arguments.contains("--tall")) ? 0 : 1) }
        if let first = arguments.dropFirst().first, TestTools.options.contains(first) { exit(TestTools.run(Array(arguments.dropFirst()))) }
        // A mistyped option must not start the app with the real folder.
        if let unknown = arguments.dropFirst().first(where: { $0.hasPrefix("--") }) {
            FileHandle.standardError.write(Data("unknown option: \(unknown)\n".utf8))
            exit(2)
        }
        PuddleApp.main()
    }
}

struct PuddleApp: App {
    @NSApplicationDelegateAdaptor(Doorman.self) private var doorman
    @State private var state: AppState
    @State private var agents: AgentDesk

    init() {
        let state = AppState.real(), agents = AgentDesk(state: state, settings: .standard)
        _state = State(initialValue: state)
        _agents = State(initialValue: agents)
        MainWindow.shared.prepare(state: state, agents: agents)
        state.start()
        agents.start()
        Updates.shared.begin()
    }

    var body: some Scene {
        MenuBarExtra {
            PanelView(state: state, agents: agents).onAppear { state.refresh() }
        } label: {
            Image(nsImage: MenuBarFrog.image(water: state.scenery.water, detour: state.detour))
            if state.nearlyDry > 0 { Text(String(state.nearlyDry)) }
        }
        .menuBarExtraStyle(.window)
    }
}
