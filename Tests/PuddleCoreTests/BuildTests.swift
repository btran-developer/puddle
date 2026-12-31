import Foundation
import Testing
@testable import PuddleCore

@Suite struct BuildTests {
    private let feed = "https://github.com/btran-developer/puddle/releases/latest/download/appcast.xml"
    private func build(_ more: [String: Any] = [:]) -> Build {
        Build(info: ["CFBundleIdentifier": "dev.btran.puddle", "CFBundleShortVersionString": "0.4.0"].merging(more) { $1 })
    }

    @Test func aReleaseIsOneThatKnowsWhereToLookForTheNext() {
        #expect(build(["SUFeedURL": feed]).kind == .release)
        #expect(build(["SUFeedURL": feed]).name == "0.4.0")
    }

    @Test func everythingElseIsATestBuildAndSaysSo() {
        #expect(build().kind == .test)
        #expect(build(["SUFeedURL": "http://localhost:8000/appcast.xml"]).kind == .test)
        #expect(build(["CFBundleIdentifier": TestCopy.identifier]).kind == .apart)
        #expect(build(["CFBundleIdentifier": TestCopy.identifier, "SUFeedURL": feed]).kind == .apart)
        #expect(build().name == "0.4.0, Test Build")
    }

    @Test func saysWhatItWasMadeFrom() {
        #expect(build().source == nil)
        #expect(build(["PuddleCommit": "fb24213"]).source == "fb24213")
        #expect(build(["PuddleCommit": "fb24213", "PuddleHasChanges": true]).source == "fb24213, with changes")
    }
}
