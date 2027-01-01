import AppKit
import PuddleCore
import SwiftUI

/// Which Puddle this is. The menu says the version already, and this says the rest.
struct AboutView: View {
    let build: Build
    /// Where the app is, because several builds can have the same version.
    let place: String

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72).accessibilityHidden(true)
            VStack(spacing: 4) {
                Text("Puddle \(build.version)").font(.title2).fontWeight(.semibold)
                Text(build.isRelease ? "Release" : "Test Build").font(.headline)
                Text(build.meaning).font(.callout).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 6) {
                if let source = build.source { row("Commit", source) }
                if let made = build.made { row("Made", made.formatted(date: .abbreviated, time: .shortened)) }
                row("Opened from", place)
            }
            .font(.callout)
        }
        .textSelection(.enabled)
        .padding(20).frame(width: 340)
    }

    private func row(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(.primary.opacity(0.7)).gridColumnAlignment(.trailing)
            Text(value).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension Build {
    static let current = Build(info: Bundle.main.infoDictionary ?? [:])
}

final class AboutWindow {
    static let shared = AboutWindow()
    private var window: NSWindow?

    func show() {
        let window = window ?? make()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // In front even when macOS doesn't let Puddle become the active app.
        window.orderFrontRegardless()
    }

    private func make() -> NSWindow {
        let place = (Bundle.main.bundlePath as NSString).abbreviatingWithTildeInPath
        let host = NSHostingController(rootView: AboutView(build: .current, place: place))
        host.sizingOptions = [.preferredContentSize]
        let window = PictureWindow(contentViewController: host)
        window.styleMask = [.titled, .closable]
        window.title = "About Puddle"
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}
