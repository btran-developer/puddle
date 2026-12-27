import AppKit
import PuddleCore
import SwiftUI
import Synchronization

/// A folder of its own, with a Trash that is only a folder.
private struct Sandbox {
    nonisolated struct Bin: Trashing {
        let folder: String
        func trash(_ path: String) throws { try FileManager.default.moveItem(atPath: path, toPath: folder + "/" + (path as NSString).lastPathComponent) }
    }

    let root = NSTemporaryDirectory() + "puddle-" + UUID().uuidString
    let pond: Pond
    var desktop: String { root + "/Desktop" }

    init() throws {
        pond = Pond(root: root + "/Puddle", stamps: FileStamps(), trash: Bin(folder: root + "/Bin"))
        try pond.prepare()
        for folder in ["/Desktop", "/Bin"] { try FileManager.default.createDirectory(atPath: root + folder, withIntermediateDirectories: true) }
    }

    func make(_ name: String, isMarked: Bool = true, color: NSColor = .systemTeal, text: String? = nil) throws -> String {
        let path = desktop + "/" + name
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 240, pixelsHigh: 168, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        color.setFill()
        NSRect(x: 0, y: 0, width: 240, height: 168).fill()
        NSColor.white.withAlphaComponent(0.8).setFill()
        if let text {
            NSRect(x: 0, y: 0, width: 240, height: 168).fill()
            (text as NSString).draw(at: NSPoint(x: 12, y: 70), withAttributes: [.font: NSFont.systemFont(ofSize: 26), .foregroundColor: NSColor.black])
        } else { for line in 0..<4 { NSRect(x: 24, y: 30 + line * 28, width: 190 - line * 30, height: 12).fill() } }
        NSGraphicsContext.restoreGraphicsState()
        try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
        if isMarked { _ = Attribute.write(Data([1]), Attribute.screenshot, on: path) }
        return path
    }

    func remove() { try? FileManager.default.removeItem(atPath: root) }
}

/// What the unit tests can't see: real extended attributes on a real Mac disk.
enum SelfCheck {
    /// Vision answers on other threads, so the main one waits for it here.
    private static func words(in path: String) -> String {
        let done = DispatchSemaphore(value: 0), found = Mutex("")
        Task.detached {
            let words = await Reader.words(in: URL(fileURLWithPath: path))
            found.withLock { $0 = words }
            done.signal()
        }
        done.wait()
        return found.withLock { $0 }
    }

    static func run() -> Bool {
        var failed = 0, passed = 0
        func check(_ what: String, _ isTrue: Bool) {
            if isTrue { passed += 1 } else { failed += 1 }
            print(isTrue ? "PASS  \(what)" : "FAIL  \(what)")
        }
        do {
            let box = try Sandbox()
            defer { box.remove() }
            let day = Drying.day
            // Whole seconds: a stamp loses less than a millionth of one when it is written, and these checks ask at the exact second.
            let start = Date(timeIntervalSinceReferenceDate: Date().timeIntervalSinceReferenceDate.rounded())
            let shot = try box.make("Screenshot.png")
            _ = try box.make("holiday.png", isMarked: false)
            let isMarked = { (path: String) in Attribute.isCapture(path) }
            check("finds only the marked picture", try box.pond.found(in: box.desktop, isMarked: isMarked).map(\.path) == [shot])
            let caught = try box.pond.add(shot, now: start)
            check("a stamp is read back as written", abs(FileStamps().stamp(of: caught)!.arrived.timeIntervalSince(start)) < 0.001)
            check("warns on the last day", try box.pond.tend(now: start + 6 * day).warned == ["Screenshot.png"])
            check("the warning is remembered", FileStamps().stamp(of: caught)?.warned != nil)
            check("not dry an hour early", try box.pond.tend(now: start + 7 * day - 3600) == .init())
            let copy = box.desktop + "/copy.png"
            try FileManager.default.copyItem(atPath: caught, toPath: copy)
            check("a copy dragged out is not caught again", try box.pond.found(in: box.desktop, isMarked: isMarked).isEmpty)
            let kept = try box.pond.keep(caught)
            check("a kept one has no stamp, but was here", FileStamps().stamp(of: kept) == nil && FileStamps().wasHere(kept))
            check("a kept one stays", try box.pond.tend(now: start + 99 * day) == .init() && FileManager.default.fileExists(atPath: kept))
            try box.pond.letGo(kept, now: start)
            _ = try box.pond.tend(now: start + 6 * day)
            let sign = try box.make("sign.png", isMarked: false, text: "Payment declined")
            check("reads the words in a picture", Search.matches("payment declined", name: "", text: words(in: sign)))
            let film = box.desktop + "/Screen Recording.mov"
            try Data([1]).write(to: URL(fileURLWithPath: film))
            check("a recording without the note is left alone", try box.pond.found(in: box.desktop, isMarked: isMarked).isEmpty)
            _ = Attribute.write(Data([1]), Attribute.recording, on: film)
            check("finds a recording by its own note", try box.pond.found(in: box.desktop, isMarked: isMarked).map(\.kind) == [.recording])
            check("goes when it is dry", try box.pond.tend(now: start + 7 * day).dried == ["Screenshot.png"])
        } catch { check("no error: \(error)", false) }
        print("\(passed) passed, \(failed) failed")
        return failed == 0 && passed == 12
    }
}

/// A picture of the window with made-up captures, without showing it.
enum Picture {
    static func take(to path: String, isDark: Bool, isNew: Bool, isEmpty: Bool, query: String) -> Bool {
        NSApplication.shared.setActivationPolicy(.prohibited)
        guard let box = try? Sandbox(), let settings = UserDefaults(suiteName: "dev.btran.puddle.picture") else { return false }
        defer { box.remove(); settings.removePersistentDomain(forName: "dev.btran.puddle.picture") }
        let samples: [(String, Double, NSColor)] = [
            ("Screenshot 2026-12-27 at 10.15.30.png", 0, .systemTeal), ("Checkout error with a rather long name that has to be shortened.png", 2.2, .systemOrange),
            ("Screenshot 2026-12-22 at 18.40.02.png", 4.5, .systemIndigo), ("Screenshot 2026-12-20 at 09.12.44.png", 6.2, .systemPink),
        ]
        // Somebody new has nothing in the puddle yet.
        for (name, age, color) in isNew || isEmpty ? [] : samples {
            guard let made = try? box.make(name, color: color) else { return false }
            try? FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -age * Drying.day)], ofItemAtPath: made)
            _ = try? box.pond.add(made, now: Date(timeIntervalSinceNow: -age * Drying.day))
        }
        if !isNew { settings.set(Date.now, forKey: "turnedOn"); settings.set(true, forKey: "paused") }
        let state = AppState(pond: box.pond, settings: settings, notices: nil)
        // Never looks at the real folder that captures are saved in.
        let captures = (try? box.pond.look(now: .now)) ?? []
        state.showSample(captures, words: Dictionary(uniqueKeysWithValues: captures.map { ($0.path, $0.hasDefaultName ? "Settings" : "Checkout\nPayment declined. Try another card.") }))
        let view = NSHostingView(rootView: PanelView(state: state, query: query).background(Color(nsColor: .windowBackgroundColor)).environment(\.controlActiveState, .key))
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.contentView = view
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        window.setContentSize(view.fittingSize)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 2))
        guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return false }
        view.cacheDisplay(in: view.bounds, to: image)
        return (try? image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))) != nil
    }
}
