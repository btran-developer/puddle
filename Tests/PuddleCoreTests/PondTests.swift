import Foundation
import Testing
@testable import PuddleCore

@Suite struct PondTests {
    @Test func asksOnlyAboutPicturesAndMovies() throws {
        let world = try World()
        defer { world.remove() }
        for name in ["a.png", "b.MOV", "report.docx", "plain", ".hidden.png"] { try world.make(name, in: world.desktop) }
        var asked: Set<String> = []
        let found = try world.pond.found(in: world.desktop) { path in
            asked.insert((path as NSString).lastPathComponent)
            return true
        }
        #expect(asked == ["a.png", "b.MOV"] && found.count == 2)
    }

    @Test func aWeekInTheLifeOfACapture() throws {
        let world = try World()
        defer { world.remove() }
        let shot = try world.make("a.png", in: world.desktop)
        try world.pond.add(shot, now: start)
        #expect(world.names(world.desktop).isEmpty)
        #expect(try world.pond.look(now: start).map { $0.daysLeft(now: start) } == [7])
        #expect(try world.pond.tend(now: after(days: 5)) == .init())
        #expect(try world.pond.tend(now: after(days: 6)).warned == ["a.png"])
        #expect(try world.pond.tend(now: after(days: 6.5)) == .init())
        #expect(try world.pond.tend(now: after(days: 7)).dried == ["a.png"])
        #expect(world.names(world.bin) == ["a.png"])
        #expect(world.names(world.pond.captures).isEmpty)
    }

    @Test func keptOnesNeverDry() throws {
        let world = try World()
        defer { world.remove() }
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        _ = try world.pond.tend(now: after(days: 6))
        try world.pond.keep(shot)
        #expect(try world.pond.tend(now: after(days: 400)) == .init())
        #expect(world.names(world.pond.kept) == ["a.png"])
    }

    /// In Finder or FXer, without Puddle's help.
    @Test func movingAFileByHandIsKeepingIt() throws {
        let world = try World()
        defer { world.remove() }
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        let kept = world.pond.kept + "/a.png"
        try FileManager.default.moveItem(atPath: shot, toPath: kept)
        let capture = try #require(try world.pond.look(now: after(days: 6)).first)
        #expect(capture.isKept && capture.stamp == nil)
        // And moved back, it begins anew.
        try FileManager.default.moveItem(atPath: kept, toPath: shot)
        #expect(try world.pond.look(now: after(days: 20)).first?.daysLeft(now: after(days: 20)) == 7)
    }

    @Test func anOldFileGetsItsFullTime() throws {
        let world = try World()
        defer { world.remove() }
        let old = try world.make("old.png", in: world.pond.captures)
        try FileManager.default.setAttributes([.modificationDate: after(days: -300)], ofItemAtPath: old)
        #expect(try world.pond.tend(now: start) == .init())
        #expect(try world.pond.look(now: start).first?.daysLeft(now: start) == 7)
    }

    @Test func whatCannotBeMarkedStays() throws {
        let world = try World()
        defer { world.remove() }
        world.notes.refuses = true
        try world.make("a.png", in: world.pond.captures)
        for day in [0.0, 6, 7, 8, 50] { #expect(try world.pond.tend(now: after(days: day)) == .init()) }
        #expect(try world.pond.look(now: start).first?.stamp == nil)
    }

    @Test func otherFilesAreLeftAlone() throws {
        let world = try World()
        defer { world.remove() }
        try world.make("notes.txt", in: world.pond.captures)
        try world.make(".hidden.png", in: world.pond.captures)
        try FileManager.default.createDirectory(atPath: world.pond.captures + "/folder.png", withIntermediateDirectories: true)
        let outside = try world.make("mine.png", in: world.desktop)
        try FileManager.default.createSymbolicLink(atPath: world.pond.captures + "/link.png", withDestinationPath: outside)
        for day in [0.0, 6, 7, 8] { #expect(try world.pond.tend(now: after(days: day)) == .init()) }
        #expect(world.names(world.pond.captures).count == 4)
        #expect(world.text(outside) == "x")
    }

    @Test func neverOverAnotherFile() throws {
        let world = try World()
        defer { world.remove() }
        for text in ["first", "second", "third"] {
            try world.pond.add(try world.make("a.png", in: world.desktop, holding: text), now: start)
        }
        #expect(world.names(world.pond.captures) == ["a 2.png", "a 3.png", "a.png"])
        #expect(world.text(world.pond.captures + "/a.png") == "first")
        #expect(world.text(world.pond.captures + "/a 3.png") == "third")
        try world.make("a.png", in: world.pond.kept, holding: "kept")
        try world.pond.keep(world.pond.captures + "/a.png")
        #expect(world.text(world.pond.kept + "/a.png") == "kept")
        #expect(world.text(world.pond.kept + "/a 2.png") == "first")
    }

    @Test func whatWasDraggedOutIsNotCaughtAgain() throws {
        let world = try World()
        defer { world.remove() }
        try world.make("a.png", in: world.desktop)
        try world.make("plain.txt", in: world.desktop)
        func found() throws -> [String] { try world.pond.found(in: world.desktop) { _ in true }.map(\.path) }
        #expect(try found() == [world.desktop + "/a.png"])
        let kept = try world.pond.keep(try world.pond.add(world.desktop + "/a.png", now: start))
        try FileManager.default.moveItem(atPath: kept, toPath: world.desktop + "/a.png")
        #expect(try found().isEmpty)
        try world.make("b.png", in: world.pond.captures)
        #expect(try world.pond.found(in: world.pond.captures) { _ in true }.isEmpty)
    }

    @Test func aTrashThatFailsLosesNothing() throws {
        let world = try World()
        defer { world.remove() }
        try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        _ = try world.pond.tend(now: after(days: 6))
        try FileManager.default.removeItem(atPath: world.bin)
        #expect(try world.pond.tend(now: after(days: 7)).failed == ["a.png"])
        #expect(world.names(world.pond.captures) == ["a.png"])
        // Its days went on, so it goes as soon as the Trash works again.
        try FileManager.default.createDirectory(atPath: world.bin, withIntermediateDirectories: true)
        #expect(try world.pond.tend(now: after(days: 7)).dried == ["a.png"])
    }

    @Test func onePutBackFromTheTrashGetsItsDaysAgain() throws {
        let world = try World()
        defer { world.remove() }
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        _ = try world.pond.tend(now: after(days: 6))
        #expect(try world.pond.tend(now: after(days: 7)).dried == ["a.png"])
        // As Finder's Put Back does it.
        try FileManager.default.moveItem(atPath: world.bin + "/a.png", toPath: shot)
        #expect(try world.pond.tend(now: after(days: 8)) == .init())
        #expect(try world.pond.look(now: after(days: 8)).map { $0.daysLeft(now: after(days: 8)) } == [7])
        // It dries up again like any other, with a new warning.
        #expect(try world.pond.tend(now: after(days: 14)).warned == ["a.png"])
        #expect(try world.pond.tend(now: after(days: 15)).dried == ["a.png"])
    }

    @Test func oneThrownAwayByHandGetsItsDaysAgainToo() throws {
        let world = try World()
        defer { world.remove() }
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        _ = try world.pond.tend(now: after(days: 6))
        try world.pond.discard(shot)
        try FileManager.default.moveItem(atPath: world.bin + "/a.png", toPath: shot)
        #expect(try world.pond.tend(now: after(days: 20)) == .init())
        #expect(world.names(world.pond.captures) == ["a.png"])
    }

    @Test func oneThatCannotLoseItsDaysStays() throws {
        let world = try World()
        defer { world.remove() }
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        _ = try world.pond.tend(now: after(days: 6))
        world.notes.refuses = true
        #expect(try world.pond.tend(now: after(days: 7)).failed == ["a.png"])
        #expect(world.names(world.pond.captures) == ["a.png"])
        // Somebody who throws it away means it.
        try world.pond.discard(shot)
        #expect(world.names(world.bin) == ["a.png"])
    }

    @Test func theFrogCounts() {
        #expect(Voice.nearlyDry(1) == "One is nearly dry. Keep it?")
        #expect(Voice.nearlyDry(2) == "Two are nearly dry. Keep any?")
        #expect(Voice.dried(12) == "12 dried up. They're in the Trash.")
        #expect(Voice.greeting(drying: 3, nearlyDry: 0, kept: 0) == "Three in the puddle.")
        #expect(Voice.greeting(drying: 0, nearlyDry: 0, kept: 0) == "All dry here. Take a screenshot.")
    }
}
