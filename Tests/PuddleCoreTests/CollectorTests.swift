import Foundation
import Testing
@testable import PuddleCore

@Suite struct CollectorTests {
    @Test func movesOnlyWhatMacOSMadeAsACapture() {
        #expect(CaptureSign.made(name: "Screenshot 2026-12-27 at 10.15.30.png", isMarked: true) == .screenshot)
        #expect(CaptureSign.made(name: "renamed.png", isMarked: true) == .screenshot)
        #expect(CaptureSign.made(name: "Screenshot 2026-12-27 at 10.15.30.png", isMarked: false) == nil)
        #expect(CaptureSign.made(name: "holiday.png", isMarked: false) == nil)
        #expect(CaptureSign.made(name: "Screen Recording 2026-12-27 at 10.15.30\u{202F}AM.mov", isMarked: true) == .recording)
        #expect(CaptureSign.made(name: "Screen Recording 2026-12-27 at 10.15.30\u{202F}AM.mov", isMarked: false) == nil)
        #expect(CaptureSign.made(name: "notes.txt", isMarked: true) == nil)
    }

    @Test func tellsAGivenNameFromMacOSs() {
        func isDefault(_ name: String) -> Bool { Capture(path: "/d/" + name, kind: .screenshot, isKept: false, taken: start, stamp: nil).hasDefaultName }
        #expect(isDefault("Screenshot 2026-12-26 at 7.54.05\u{202F}PM (2).png"))
        #expect(isDefault("Screen Recording 2026-12-26 at 7.54.25\u{202F}PM.mov"))
        for name in ["Checkout error.png", "Screenshot of the bug.png", "Screenshot 2026-12-26.png", "Bug 2026-12-26 at 7.png"] { #expect(!isDefault(name), "\(name)") }
    }

    private func file(_ name: String, made: Date = start, size: Int64 = 10, modified: Date = start) -> Found {
        Found(path: "/d/" + name, kind: .recording, made: made, modified: modified, size: size)
    }

    @Test func waitsUntilAFileStopsChanging() {
        var collector = Collector()
        let on = after(days: -1)
        func look(_ size: Int64, at seconds: Double) -> Collector.Answer {
            collector.look(at: [file("a.mov", size: size)], turnedOn: on, now: start.addingTimeInterval(seconds))
        }
        #expect(look(10, at: 0).isWaiting)
        #expect(look(20, at: 2).ready.isEmpty)
        #expect(look(20, at: 3).ready.isEmpty)
        let done = look(20, at: 4)
        #expect(done.ready.count == 1 && !done.isWaiting)
    }

    @Test func anEmptyFileIsNotReady() {
        var collector = Collector()
        for second in [0.0, 5, 10] {
            #expect(collector.look(at: [file("a.mov", size: 0)], turnedOn: start, now: start.addingTimeInterval(second)).ready.isEmpty)
        }
    }

    @Test func anEmptyFileDoesNotKeepPuddleLooking() {
        var collector = Collector()
        func look(_ size: Int64, at seconds: Double) -> Collector.Answer {
            collector.look(at: [file("a.mov", size: size)], turnedOn: start, now: start.addingTimeInterval(seconds))
        }
        #expect(look(0, at: 0).isWaiting && look(0, at: 59).isWaiting)
        #expect(!look(0, at: 60).isWaiting && !look(0, at: 900).isWaiting)
        // It fills up after all.
        #expect(look(10, at: 1800).isWaiting)
        #expect(look(10, at: 1802).ready.count == 1)
    }

    @Test func leavesOlderOnesUntilAsked() {
        var collector = Collector()
        let old = file("old.mov", made: after(days: -2))
        for second in [0.0, 5] {
            let answer = collector.look(at: [old], turnedOn: start, now: start.addingTimeInterval(second))
            #expect(answer.older == [old] && answer.ready.isEmpty && !answer.isWaiting)
        }
    }

    @Test func findsTheFolderMacOSSavesTo() throws {
        let world = try World()
        defer { world.remove() }
        #expect(SaveFolder.path(setting: nil, home: world.root) == world.desktop)
        #expect(SaveFolder.path(setting: "", home: world.root) == world.desktop)
        #expect(SaveFolder.path(setting: world.root + "/gone", home: world.root) == world.desktop)
        #expect(SaveFolder.path(setting: "~/Bin/", home: world.root) == world.bin)
    }
}
