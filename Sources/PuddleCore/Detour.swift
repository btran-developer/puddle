/// Why new captures don't go into the puddle as usual. The menu bar shows it, because nobody opens the window to look for something they don't know about.
public enum Detour: CaseIterable, Hashable, Sendable {
    /// Somebody chose to take a break.
    case paused
    /// macOS doesn't let Puddle read the folder that captures are saved in.
    case blocked
    /// They go into a pack.
    case collecting

    /// Only one shows: what somebody chose first, and then what keeps the rest from working.
    public init?(isOn: Bool, isPaused: Bool, isBlocked: Bool, isCollecting: Bool) {
        guard isOn else { return nil }
        if isPaused { self = .paused } else if isBlocked { self = .blocked } else if isCollecting { self = .collecting } else { return nil }
    }

    /// For somebody who hears the menu bar instead of seeing it.
    public var words: String {
        switch self {
        case .paused: "paused"
        case .blocked: "can't read the folder with new captures"
        case .collecting: "collecting in a pack"
        }
    }
}
