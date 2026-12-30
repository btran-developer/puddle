import Testing
@testable import PuddleCore

@Suite struct DetourTests {
    @Test func showsNothingWhenAllIsAsUsual() {
        #expect(Detour(isOn: true, isPaused: false, isBlocked: false, isCollecting: false) == nil)
        // Somebody who hasn't started yet needs no sign.
        #expect(Detour(isOn: false, isPaused: true, isBlocked: true, isCollecting: true) == nil)
    }

    @Test func showsWhatKeepsTheRestFromWorking() {
        #expect(Detour(isOn: true, isPaused: true, isBlocked: true, isCollecting: true) == .paused)
        #expect(Detour(isOn: true, isPaused: false, isBlocked: true, isCollecting: true) == .blocked)
        #expect(Detour(isOn: true, isPaused: false, isBlocked: false, isCollecting: true) == .collecting)
    }

    @Test func eachHasWordsOfItsOwn() {
        #expect(Set(Detour.allCases.map(\.words)).count == Detour.allCases.count)
    }
}
