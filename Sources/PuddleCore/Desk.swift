/// Who is served next. Only a project that Puddle has to ask about waits for that question, and nobody else does.
public struct Desk: Sendable {
    public enum Standing: Sendable { case allowed, refused, unknown }

    /// To be answered now, in the order they were asked.
    private var ready: [Mailbox.Request] = []
    /// Those that wait for a question about their project.
    private var asking: [Mailbox.Request] = []

    public init() {}

    /// - Parameter standing: what is known about a project, by its folder.
    public mutating func take(_ requests: [Mailbox.Request], standing: (String) -> Standing) {
        for request in requests {
            // One that was refused a moment ago needs no question either.
            if standing(request.project) == .unknown { asking.append(request) } else { ready.append(request) }
        }
    }

    public mutating func next() -> Mailbox.Request? { ready.isEmpty ? nil : ready.removeFirst() }

    /// The project to ask about next.
    public var question: String? { asking.first?.project }

    /// Somebody answered the question about a project, so everything that waited for it can be answered now, in its order.
    public mutating func settle(_ project: String) {
        ready += asking.filter { $0.project == project }
        asking.removeAll { $0.project == project }
    }
}
