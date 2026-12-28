import Foundation
import Testing
@testable import PuddleCore

@Suite struct TestCopyTests {
    private func app(_ identifier: String, in root: String) throws -> String {
        let contents = root + "/dist/x/Puddle.app/Contents"
        for folder in ["/MacOS", "/Helpers"] { try FileManager.default.createDirectory(atPath: contents + folder, withIntermediateDirectories: true) }
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": identifier], format: .xml, options: 0).write(to: URL(fileURLWithPath: contents + "/Info.plist"))
        return contents
    }

    @Test func theAppAndTheCommandShareOneFolderBesideTheApp() throws {
        let world = try World()
        defer { world.remove() }
        let contents = try app(TestCopy.identifier, in: world.root)
        let copy = try #require(TestCopy(executable: contents + "/MacOS/Puddle"))
        #expect(copy == TestCopy(executable: contents + "/Helpers/puddle"))
        #expect(copy.data.hasSuffix("/dist/x/data"))
        for place in [copy.desk, copy.pond, copy.desktop, copy.bin, copy.scratch, copy.home, copy.words] { #expect(place.hasPrefix(copy.data + "/")) }
    }

    @Test func aPersonsOwnPuddleIsNoTestCopy() throws {
        let world = try World()
        defer { world.remove() }
        #expect(TestCopy(executable: try app("dev.btran.puddle", in: world.root) + "/MacOS/Puddle") == nil)
        #expect(TestCopy(executable: "/usr/bin/true") == nil)
        #expect(TestCopy.current == nil)
    }
}
