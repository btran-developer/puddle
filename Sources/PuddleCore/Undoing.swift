import Foundation

/// A move that can be taken back.
public struct Move: Equatable, Sendable {
    public let was: String
    public let now: String
    /// The days it had, which go on as if nothing had happened.
    let stamp: Stamp?
}

extension Pond {
    public enum MoveProblem: Error, Equatable, LocalizedError {
        case gone
        public var errorDescription: String? { "It isn't there any more." }
    }

    /// - Parameter change: moves the capture, and returns its new path.
    public func moving(_ path: String, _ change: (Pond, String) throws -> String) throws -> Move {
        let stamp = stamps.stamp(of: path)
        return Move(was: path, now: try change(self, path), stamp: stamp)
    }

    /// Back to where it was, under its old name if nothing else took that.
    /// - Returns: its path.
    @discardableResult
    public func undo(_ move: Move) throws -> String {
        guard (try? FileManager.default.attributesOfItem(atPath: move.now)) != nil else { throw MoveProblem.gone }
        let folder = (move.was as NSString).deletingLastPathComponent
        if folder == (move.now as NSString).deletingLastPathComponent { return move.now }
        // A pack can be renamed or gone since. Then the capture stays where it is.
        guard isFolder(folder) else { throw folder.hasPrefix(packs + "/") ? PackProblem.gone : MoveProblem.gone }
        let new = try free((move.was as NSString).lastPathComponent, in: folder)
        try FileManager.default.moveItem(atPath: move.now, toPath: new)
        _ = stamps.set(move.stamp, on: new)
        return new
    }
}

extension Pack {
    /// As it looks once these have gone to the Trash.
    public func without(_ paths: Set<String>) -> Pack {
        Pack(path: path, started: started, items: items.filter { !paths.contains($0.id) }, others: others, isRead: isRead)
    }
}
