import Foundation
import Testing
@testable import PuddleCore

@Suite struct PinTests {
    @Test func staysInsideThePicture() {
        var pin = Pin(x: -3, y: 1.2)
        #expect(pin.x == 0 && pin.y == 1)
        pin.move(x: .nan, y: 0.25)
        #expect(pin.x == 0.5 && pin.y == 0.25)
    }

    @Test func leavesOutWhatSaysNothing() throws {
        #expect(Pins([Pin(x: 0, y: 0), Pin(x: 0, y: 0, text: " \n")], changed: start) == nil)
        let pins = try #require(Pins([Pin(x: 0, y: 0, text: " two\nlines "), Pin(x: 0, y: 0)], changed: start))
        #expect(pins.list.map(\.text) == ["two lines"])
        #expect(Pins(data: try #require(pins.data)) == pins)
        #expect(Pins(data: Data("something else".utf8)) == nil)
        #expect(Pins((0..<99).map { Pin(x: 0, y: 0, text: "\($0)") }, changed: start)?.list.count == Pins.most)
    }

    @Test func followTheirCapture() throws {
        let world = try World()
        defer { world.remove() }
        let caught = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        try world.pond.setPins([Pin(x: 0.5, y: 0.5, text: "Wrong")], on: caught, now: start)
        #expect(try world.pond.look(now: start)[0].pins?.list.map(\.text) == ["Wrong"])
        let kept = try world.pond.keep(caught)
        #expect(try world.pond.look(now: start)[0].pins?.list.count == 1)
        let packed = try world.pond.add(kept, toPack: try world.pond.startPack("Bug"))
        #expect(try world.pond.lookAtPacks()[0].captures[0].pins?.list.count == 1)
        try world.pond.setPins([], on: packed, now: start)
        #expect(try world.pond.lookAtPacks()[0].captures[0].pins == nil)
    }

    @Test func areOnlySavedInPuddle() throws {
        let world = try World()
        defer { world.remove() }
        let pins = [Pin(x: 0, y: 0, text: "x")]
        let outside = try world.make("a.png", in: world.desktop)
        #expect(throws: Pond.PinProblem.gone) { try world.pond.setPins(pins, on: outside, now: start) }
        let caught = try world.pond.add(outside, now: start)
        #expect(throws: Pond.PinProblem.gone) { try world.pond.setPins(pins, on: caught + "x", now: start) }
        world.notes.refuses = true
        #expect(throws: Pond.PinProblem.notWritten) { try world.pond.setPins(pins, on: caught, now: start) }
    }

    @Test func onlyAChangeMakesThemNewer() throws {
        let world = try World()
        defer { world.remove() }
        let caught = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        var pin = Pin(x: 0, y: 0, text: "x")
        try world.pond.setPins([pin], on: caught, now: start)
        try world.pond.setPins([pin, Pin(x: 1, y: 1)], on: caught, now: start + 9)
        #expect(world.pond.pins(of: caught)?.changed == start)
        pin.move(x: 1, y: 1)
        try world.pond.setPins([pin], on: caught, now: start + 9)
        #expect(world.pond.pins(of: caught)?.changed == start + 9)
    }

    private func capture(_ name: String, _ text: String?, changed: Double = 0) -> Capture {
        Capture(path: "/p/" + name, kind: .screenshot, isKept: false, taken: start, stamp: nil, pins: text.flatMap { Pins([Pin(x: 0.25, y: 0.5, text: $0)], changed: start + changed) })
    }

    @Test func agentsGetTheNewest() throws {
        let all = [capture("a.png", "Too wide", changed: 2), capture("b.png", nil), capture("c.png", "Typo", changed: 1)]
        #expect(AgentCall.notes("").pick(from: all, words: [:]).map(\.name) == ["a.png", "c.png"])
        #expect(AgentCall.notes("typo").pick(from: all, words: [:]).map(\.name) == ["c.png"])
        #expect(AgentCall.notes("checkout").pick(from: all, words: ["/p/b.png": "Checkout"]).isEmpty)
        #expect(try AgentCall.parse(["notes"], folder: "/w") == .notes(""))
        #expect(try AgentCall.parse(["notes", "too", "wide"], folder: "/w") == .notes("too wide"))
    }

    @Test func readAsText() {
        let shot = capture("a.png", "Too wide")
        #expect(shot.pinText(marked: MarkedPicture(path: "/t/a.jpg", width: 1440, height: 901)) == """
            # a.png
            File: /p/a.png
            With the numbers drawn in: /t/a.jpg
            1 pinned note, in pixels from the top left of 1440 x 901:
            1. At 360, 451 (25% across, 50% down): Too wide
            """)
        let pack = Pack(path: "/p/Bug", started: start, items: [.capture(shot, note: nil)])
        #expect(pack.text(stills: [:]).hasSuffix("File: /p/a.png\n1 pinned note:\n1. At 25% across, 50% down: Too wide"))
    }
}
