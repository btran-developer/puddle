import Foundation
import PuddleCore

func fail(_ text: String, code: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data("puddle: \(text)\n".utf8))
    exit(code)
}

let folder = FileManager.default.currentDirectoryPath
do {
    let call = try AgentCall.parse(Array(CommandLine.arguments.dropFirst()), folder: folder)
    let answer = try Mailbox().ask(.init(project: AgentCall.project(of: folder), call: call))
    if let problem = answer.problem { fail(problem) }
    print(answer.lines.joined(separator: "\n"))
} catch AgentCall.Mistake.wantsHelp {
    print(AgentCall.usage)
} catch AgentCall.Mistake.wantsManual {
    guard let text = Bundle.main.executablePath.flatMap(Manual.text(beside:)) else { fail("the manual is missing from this copy of Puddle. It is also at \(Manual.page)") }
    print(text, terminator: "")
} catch AgentCall.Mistake.usage {
    fail("didn't understand that\n" + AgentCall.usage, code: 2)
} catch Mailbox.Trouble.notOpen {
    fail("Puddle is not open")
} catch Mailbox.Trouble.noAnswer {
    fail("nobody answered Puddle's question")
} catch {
    fail("can't reach Puddle from here. It needs to write in \(Mailbox.standard)")
}
