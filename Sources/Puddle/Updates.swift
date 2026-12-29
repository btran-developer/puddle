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
    private(set) var ready: String?
    private(set) var isPossible = false
    /// Looking for one, and getting it.
    var isOn = false {
        didSet {
            controller?.updater.automaticallyChecksForUpdates = isOn
            controller?.updater.automaticallyDownloadsUpdates = isOn
        }
    }

    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var install: (() -> Void)?

    /// Only a version made to be shared knows where to look. One that somebody built, and a test copy, is never replaced.
    func begin() {
        guard controller == nil, let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String else { return }
        // scripts/rehearse.sh offers its copies an update from this Mac.
        guard TestCopy.current == nil || feed.hasPrefix("http://localhost:") else { return }
        let new = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        isOn = new.updater.automaticallyChecksForUpdates
        controller = new
        isPossible = true
    }

    func check() { controller?.checkForUpdates(nil) }
    func restart() { install?() }

    /// For pictures: as if this version had come.
    func pretend(_ version: String) { ready = version }
}

extension Updates: SPUUpdaterDelegate {
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock: @escaping () -> Void) -> Bool {
        install = immediateInstallationBlock
        ready = item.displayVersionString
        // Only for scripts/rehearse.sh, where nobody clicks.
        if TestCopy.current != nil, UserDefaults.standard.bool(forKey: "restartsForUpdates") { DispatchQueue.main.async { self.restart() } }
        // Never by itself: somebody may be writing a note. Without a click it still goes in when Puddle quits.
        return true
    }
}
