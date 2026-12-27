import Foundation
import Testing
@testable import PuddleCore

@Suite struct ReadingTests {
    @Test func findsWordsInAnyOrder() {
        let text = "Payment declined\nTry another card"
        for query in ["declined", "card PAYMENT", "decl", "  ", "", "checkout card"] { #expect(Search.matches(query, name: "Checkout.png", text: text), "\(query)") }
        #expect(!Search.matches("declined refund", name: "Checkout.png", text: text))
        #expect(!Search.matches("declined", name: "Checkout.png", text: nil))
        #expect(Search.matches("resume", name: "Résumé.png", text: nil))
    }

    @Test func showsTheLineThatMatched() {
        #expect(Search.line("card", in: "Payment declined\n  Try another card") == "Try another card")
        #expect(Search.line("checkout", in: "Payment declined") == nil)
        #expect(Search.line("", in: "Payment declined") == nil)
    }

    @Test func forgetsWhatIsGoneOrChanged() throws {
        let old = Reading.Print(name: "a.png", size: 10, modified: start), new = Reading.Print(name: "a.png", size: 11, modified: start)
        var reading = Reading()
        reading.note("one", for: old)
        #expect(reading.text(of: old) == "one" && reading.text(of: new) == nil)
        reading.note("two", for: new)
        reading.forget(allBut: [new])
        #expect(reading.text(of: old) == nil && reading.text(of: new) == "two")
        let again = try JSONDecoder().decode(Reading.self, from: JSONEncoder().encode(reading))
        #expect(again == reading)
    }

    @Test func aPrintSurvivesBeingWritten() throws {
        let print = Reading.Print(name: "a.png", size: 1, modified: Date(timeIntervalSinceReferenceDate: 803_000_000.123456789))
        #expect(try JSONDecoder().decode(Reading.Print.self, from: JSONEncoder().encode(print)) == print)
    }
}
