import AVFoundation
import ImageIO
import PuddleCore
import UniformTypeIdentifiers

/// Pictures and reports that Puddle makes from captures, in this person's private temporary folder. They can be made again at any time, and go when their capture does.
actor Scratch {
    private let folder: String
    private var stills: String { folder + "/stills" }
    private var reports: String { folder + "/reports" }

    init(folder: String = NSTemporaryDirectory() + "dev.btran.puddle.scratch") { self.folder = folder }

    private func make(_ path: String) throws {
        try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    // MARK: Reports

    /// A place for a new report. Older ones go, because whoever they were for has them by now.
    func report(named name: String) throws -> URL {
        try? FileManager.default.removeItem(atPath: reports)
        try make(reports)
        return URL(fileURLWithPath: reports + "/" + name + ".pdf")
    }

    // MARK: Stills

    /// The moments of a recording that look most different, as small pictures. Empty when it can't be read.
    func stills(of recording: Capture) async -> [Still] {
        guard recording.kind == .recording, let key = Self.key(recording) else { return [] }
        let done = stills + "/" + key
        if let found = Self.list(done) { return found }
        let part = stills + "/." + UUID().uuidString
        guard (try? make(part)) != nil else { return [] }
        await Self.write(recording.url, to: part)
        // Somebody else can have made the same ones meanwhile.
        if (try? FileManager.default.moveItem(atPath: part, toPath: done)) == nil { try? FileManager.default.removeItem(atPath: part) }
        return Self.list(done) ?? []
    }

    func stills(of captures: [Capture]) async -> [String: [Still]] {
        var all: [String: [Still]] = [:]
        for capture in captures where capture.kind == .recording { all[capture.path] = await stills(of: capture) }
        return all
    }

    /// What a recording showed must not outlive it here.
    func forget(allBut captures: [Capture]) {
        guard let there = try? FileManager.default.contentsOfDirectory(atPath: stills), !there.isEmpty else { return }
        let wanted = Set(captures.filter { $0.kind == .recording }.compactMap(Self.key))
        for name in there where !name.hasPrefix(".") && !wanted.contains(name) { try? FileManager.default.removeItem(atPath: stills + "/" + name) }
    }

    /// Changes when the recording does.
    private static func key(_ recording: Capture) -> String? {
        guard let about = try? FileManager.default.attributesOfItem(atPath: recording.path), let modified = about[.modificationDate] as? Date else { return nil }
        let text = "\(recording.path) \(about[.size] as? NSNumber ?? 0) \(modified.timeIntervalSince1970)"
        return String(text.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }, radix: 16)
    }

    /// Each is named by its time, in thousandths of a second.
    private static func list(_ folder: String) -> [Still]? {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder) else { return nil }
        return names.compactMap { name in Int((name as NSString).deletingPathExtension).map { Still(path: folder + "/" + name, seconds: Double($0) / 1000) } }
            .sorted { $0.seconds < $1.seconds }
    }

    @concurrent private nonisolated static func write(_ recording: URL, to folder: String) async {
        let movie = AVURLAsset(url: recording)
        guard let duration = try? await movie.load(.duration).seconds else { return }
        let generator = AVAssetImageGenerator(asset: movie)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: Still.longestSide, height: Still.longestSide)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.25, preferredTimescale: 600)
        func picture(_ seconds: Double) async -> CGImage? { try? await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600)).image }
        // Only the tiny ones stay in memory. The chosen few are read again.
        var times: [Double] = [], looks: [[UInt8]] = []
        for time in Still.moments(duration: duration) {
            guard let image = await picture(time), let look = tiny(image) else { continue }
            times.append(time)
            looks.append(look)
        }
        for index in Still.choose(looks) {
            guard let image = await picture(times[index]) else { continue }
            let file = URL(fileURLWithPath: "\(folder)/\(Int(times[index] * 1000)).jpg")
            guard let out = CGImageDestinationCreateWithURL(file as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(out, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
            CGImageDestinationFinalize(out)
        }
    }

    /// 96 by 54 grays: a small dialog still changes enough of them.
    private nonisolated static func tiny(_ image: CGImage) -> [UInt8]? {
        let width = 96, height = 54
        var grays = [UInt8](repeating: 0, count: width * height)
        let isDrawn = grays.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(
                data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue)
            else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return isDrawn ? grays : nil
    }
}
