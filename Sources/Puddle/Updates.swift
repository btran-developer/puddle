import AppKit
import Observation
import PuddleCore
import Sparkle

/// Keeps Puddle up to date with Sparkle, which most Mac apps outside the App Store use. This is the only file that may reach it, and the only thing in Puddle that uses the internet.
/// Once a week it reads one file on the download page, and tells nothing about the Mac, the person or the captures. An update must carry the signature of Puddle's own key, or it is thrown away.
@Observable
final class Updates: NSObject {
    static let shared = Updates()

    /// The version that is downloaded and waits. It goes in when Puddle quits, which can take weeks for an app in the menu bar, so the window offers to do it now.
    private(set) var ready: String? {
        // Only for scripts/rehearse.sh, where nobody looks.
        didSet { if TestCopy.current != nil { UserDefaults.standard.set(ready, forKey: "updateReady") } }
    }
    private(set) var isPossible = false
    /// Looking for one by itself. When somebody asks, it looks all the same.
    var isOn = false {
        didSet { controller?.updater.automaticallyChecksForUpdates = isOn }
    }
    /// What came of Check for Updates. The window says it, because macOS can leave a window of Sparkle's behind those of the app in front, where nobody sees it.
    private(set) var answer: Answer? {
        didSet { if TestCopy.current != nil { UserDefaults.standard.set(answer?.text, forKey: "updateAnswer") } }
    }

    enum Answer: Equatable {
        case looking, getting(String), latest(String), failed(String)

        var text: String {
            switch self {
            case .looking: "Looking for a new version…"
            case .getting(let version): "Getting Puddle \(version)…"
            case .latest(let version): "You have the latest version, \(version)."
            case .failed(let reason): "The update didn't work. \(reason)"
            }
        }
        var isProblem: Bool { if case .failed = self { true } else { false } }
        var isOver: Bool {
            switch self {
            case .looking, .getting: false
            case .latest, .failed: true
            }
        }
    }

    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var install: (() -> Void)?
    /// Rarely Sparkle has to ask something itself, such as for the password when Puddle's folder can't be changed without it.
    @ObservationIgnored private var hasWindow = false
    @ObservationIgnored private var busy: NSKeyValueObservation?

    /// Only a version made to be shared knows where to look. One that somebody built, and a test copy, is never replaced.
    func begin() {
        guard controller == nil, let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String else { return }
        // scripts/rehearse.sh offers its copies an update from this Mac.
        guard TestCopy.current == nil || feed.hasPrefix("http://localhost:") else { return }
        let new = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
        isOn = new.updater.automaticallyChecksForUpdates
        controller = new
        // Getting one needs no question. Whether it looks by itself is up to `isOn`.
        new.updater.automaticallyDownloadsUpdates = true
        isPossible = true
        busy = new.updater.observe(\.sessionInProgress) { _, _ in DispatchQueue.main.async { Updates.shared.look() } }
        // Only for scripts/rehearse.sh, where nobody clicks.
        if TestCopy.current != nil, UserDefaults.standard.bool(forKey: "asksForUpdates") { DispatchQueue.main.async { self.check() } }
    }

    /// Looks as it does by itself, without a window, and answers in Puddle's own.
    func check() {
        guard let updater = controller?.updater, ready == nil else { return }
        if hasWindow {
            updater.checkForUpdates()
            showWindow()
            return
        }
        guard answer?.isOver ?? true else { return }
        answer = .looking
        look()
    }

    /// Sparkle can be busy: one that it began by itself answers, too, but right after Puddle opens it only looks whether an update is half done, and tells nobody. So this asks again once it is free.
    private func look() {
        guard let updater = controller?.updater, answer == .looking else { return }
        if !updater.sessionInProgress { updater.checkForUpdatesInBackground() }
    }
    func forgetAnswer() { answer = nil }
    func restart() { install?() }

    /// In front even when macOS doesn't let Puddle become the active app.
    private func showWindow() {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            for window in NSApp.windows where window.isVisible && window.styleMask.contains(.titled) { window.orderFrontRegardless() }
        }
    }

    /// For pictures: as if this version had come.
    func pretend(_ version: String) { ready = version }
    func pretend(_ answer: Answer) { self.answer = answer }
}

extension Updates: SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        if answer != nil { answer = .getting(item.displayVersionString) }
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor check: SPUUpdateCheck, error: (any Error)?) {
        ready = nil
        install = nil
        // Nobody asked.
        guard answer != nil else { return }
        guard let error = error as NSError? else { return answer = nil }
        let reason = (error.userInfo[SPUNoUpdateFoundReasonKey] as? NSNumber)?.int32Value
        if error.domain == SUSparkleErrorDomain, reason == SPUNoUpdateFoundReason.onLatestVersion.rawValue || reason == SPUNoUpdateFoundReason.onNewerThanLatestVersion.rawValue {
            answer = .latest(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
            // Not true for ever.
            DispatchQueue.main.asyncAfter(deadline: .now() + 300) { if case .latest = self.answer { self.answer = nil } }
        } else {
            answer = .failed(error.localizedDescription)
        }
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        hasWindow = true
        if answer != nil { showWindow() }
        answer = nil
    }

    func standardUserDriverWillFinishUpdateSession() { hasWindow = false }

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock: @escaping () -> Void) -> Bool {
        install = immediateInstallationBlock
        ready = item.displayVersionString
        answer = nil
        // Only for scripts/rehearse.sh, where nobody clicks.
        if TestCopy.current != nil, UserDefaults.standard.bool(forKey: "restartsForUpdates") { DispatchQueue.main.async { self.restart() } }
        // Never by itself: somebody may be writing a note. Without a click it still goes in when Puddle quits.
        return true
    }
}
