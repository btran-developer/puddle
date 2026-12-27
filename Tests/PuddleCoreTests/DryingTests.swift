import Foundation
import Testing
@testable import PuddleCore

@Suite struct DryingTests {
    @Test func countsDownFromSeven() {
        let stamp = Stamp(arrived: start)
        #expect(Drying.daysLeft(stamp, now: start) == 7)
        #expect(Drying.daysLeft(stamp, now: after(days: 0.1)) == 7)
        #expect(Drying.daysLeft(stamp, now: after(days: 3)) == 4)
        #expect(Drying.daysLeft(stamp, now: after(days: 5.5)) == 2)
        #expect(Drying.daysLeft(Stamp(arrived: start, warned: after(days: 6)), now: after(days: 6.99)) == 1)
    }

    @Test func stagesFollowTheDays() {
        #expect([7, 5, 4, 2, 1].map(Drying.stage) == [.full, .full, .shrinking, .shrinking, .nearlyDry])
    }

    @Test func warnsOnceOnTheLastDay() {
        #expect(!Drying.needsWarning(Stamp(arrived: start), now: after(days: 5.9)))
        #expect(Drying.needsWarning(Stamp(arrived: start), now: after(days: 6)))
        #expect(!Drying.needsWarning(Stamp(arrived: start, warned: after(days: 6)), now: after(days: 6.5)))
    }

    @Test func goesAfterSevenDaysAndAWarning() {
        let warned = Stamp(arrived: start, warned: after(days: 6))
        #expect(!Drying.isDue(warned, now: after(days: 6.9)))
        #expect(Drying.isDue(warned, now: after(days: 7)))
    }

    @Test func aMacAsleepForWeeksStillWarnsADayAhead() {
        let back = after(days: 30)
        #expect(!Drying.isDue(Stamp(arrived: start), now: back))
        #expect(Drying.daysLeft(Stamp(arrived: start), now: back) == 1)
        let warned = Stamp(arrived: start, warned: back)
        #expect(!Drying.isDue(warned, now: after(days: 30.9)))
        #expect(Drying.isDue(warned, now: after(days: 31)))
    }

    @Test func aClockThatGoesBackNeverMakesItGoEarly() {
        let stamp = Stamp(arrived: after(days: 100), warned: after(days: 106))
        #expect(!Drying.isDue(stamp, now: start))
        #expect(Drying.daysLeft(stamp, now: start) == 7)
    }
}
