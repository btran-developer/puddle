import PuddleCore
import UserNotifications

/// Speaks up only when captures are nearly dry or gone. The list says the same, so nothing is lost when notifications are off.
final class Notices: NSObject {
    private nonisolated static let keepAction = "keep", pathsKey = "paths", warning = "warned"
    private var keep: ([String]) -> Void = { _ in }
    private var open: () -> Void = {}

    /// Has to be there before the app has started, or a click that started it is lost.
    func listen(keep: @escaping ([String]) -> Void, open: @escaping () -> Void) {
        (self.keep, self.open) = (keep, open)
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories(Set(["Keep", "Keep All"].map { title in
            UNNotificationCategory(identifier: title, actions: [UNNotificationAction(identifier: Self.keepAction, title: title)], intentIdentifiers: [])
        }))
    }

    func ask() {
        Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) }
    }

    /// - Parameter lastDay: all that go within a day, also those that an earlier warning named, because this one takes its place.
    func tell(isNew: Bool, lastDay: [Capture], dried: Int) {
        if isNew, !lastDay.isEmpty {
            send(Voice.nearlyDry(lastDay.count), Voice.goes(lastDay), id: Self.warning, category: lastDay.count == 1 ? "Keep" : "Keep All", paths: lastDay.map(\.path))
        }
        // Nothing is left to keep.
        if lastDay.isEmpty { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.warning]) }
        if dried > 0 { send(Voice.dried(dried), "You can still put them back from there.", id: "dried") }
    }

    private func send(_ title: String, _ body: String, id: String, category: String = "", paths: [String] = []) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = category
        content.userInfo = [Self.pathsKey: paths]
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        Task { try? await UNUserNotificationCenter.current().add(request) }
    }

    private func answer(_ action: String, _ paths: [String]) {
        switch action {
        case Self.keepAction: keep(paths)
        case UNNotificationDefaultActionIdentifier: open()
        default: break
        }
    }
}

extension Notices: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let action = response.actionIdentifier, paths = response.notification.request.content.userInfo[Self.pathsKey] as? [String] ?? []
        Task { @MainActor in self.answer(action, paths) }
        done()
    }

    /// Also while Puddle's own window is in front.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list])
    }
}
