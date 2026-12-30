import Foundation
import Testing
@testable import PuddleCore

@Suite struct WarningTests {
    private func capture(_ name: String, kind: Capture.Kind = .screenshot, stamp: Stamp? = nil) -> Capture {
        Capture(path: "/Puddle/Captures/" + name, kind: kind, isKept: false, taken: start, stamp: stamp)
    }

    @Test func saysWhichOnesGo() {
        let all = ["a.png", "b.png", "c.png", "d.png"].map { capture($0) }
        #expect(Voice.goes(Array(all.prefix(1))) == "“a.png” goes to the Trash tomorrow.")
        #expect(Voice.goes(Array(all.prefix(2))) == "“a.png” and “b.png” go to the Trash tomorrow.")
        #expect(Voice.goes(Array(all.prefix(3))) == "“a.png”, “b.png” and “c.png” go to the Trash tomorrow.")
        #expect(Voice.goes(all) == "“a.png”, “b.png” and 2 others go to the Trash tomorrow.")
    }

    @Test func namesOnesWithoutANameByTheirTime() {
        #expect(Voice.goes([capture("Screenshot 2026-12-20 at 5.06.09\u{202F}PM.png")]).hasPrefix("The screenshot from "))
        #expect(capture("Screen Recording 2026-12-20 at 17.06.09.mov", kind: .recording).inWords.hasPrefix("the recording from "))
    }

    @Test func theLastDayIsTheOneWithTheWarning() {
        let one = capture("a.png", stamp: Stamp(arrived: start))
        #expect(!one.isOnLastDay(now: after(days: 5.9)))
        #expect(one.isOnLastDay(now: after(days: 6.1)))
        // Kept ones and those in packs have no days.
        #expect(!capture("b.png").isOnLastDay(now: after(days: 99)))
    }
}
