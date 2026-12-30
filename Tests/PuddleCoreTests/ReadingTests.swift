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

    @Test func theIndexFindsWhatASearchFinds() {
        let captures = (0..<4).map { Capture(path: "/p/\($0)/Résumé \($0).png", kind: .screenshot, isKept: false, taken: start, stamp: nil) }
        var texts = [captures[0].path: "Payment declined", captures[1].path: "Zahlung", captures[2].path: "PAYMENT"], index = Search.Index()
        for query in ["", " ", "payment", "resume 3", "declined payment", "nothing", "payment"] {
            #expect(index.matching(query, in: captures, texts: texts) == captures.filter { Search.matches(query, name: $0.name, text: texts[$0.path]) }, "\(query)")
        }
        // Read again, or read late.
        (texts[captures[0].path], texts[captures[3].path]) = ("Refund", "Payment")
        #expect(index.matching("payment", in: captures, texts: texts) == [captures[2], captures[3]])
        index.forget(allBut: [captures[2]])
        #expect(index.count == 1)
    }

    /// The file in Application Support as Puddle 0.1.0 wrote it.
    @Test func readsTheFileOfTheFirstVersion() throws {
        let file = #"{"entries":[{"text":"one","print":{"size":10,"name":"a.png","modified":1800000000000}}]}"#
        let reading = try JSONDecoder().decode(Reading.self, from: Data(file.utf8))
        #expect(reading.text(of: .init(name: "a.png", size: 10, modified: start)) == "one")
        let again = try JSONSerialization.jsonObject(with: JSONEncoder().encode(reading)) as? NSDictionary
        #expect(again == (try JSONSerialization.jsonObject(with: Data(file.utf8)) as? NSDictionary))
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

    @Test func whatCouldNotBeReadIsTriedAgain() {
        let print = Reading.Print(name: "a.png", size: 1, modified: start), other = Reading.Print(name: "b.png", size: 1, modified: start)
        var misses = Misses(), now = start
        #expect(misses.isDue(print, now: now) && !misses.has(print))
        // Soon at first, then less and less often, and never not at all.
        for wait in [60.0, 600, 3600, 3600] {
            misses.note(print, now: now)
            #expect(misses.has(print) && !misses.isDue(print, now: now + wait - 1) && misses.isDue(print, now: now + wait), "\(wait)")
            now += wait
        }
        #expect(misses.isDue(other, now: now))
        misses.note(print, now: now)
        #expect(misses.isDue(print, now: now - 1), "The clock was set back")
        misses.note(other, now: now)
        misses.forget(allBut: [other])
        #expect(!misses.has(print) && misses.has(other))
        misses.forget(other)
        #expect(misses.isDue(other, now: now))
    }
}
