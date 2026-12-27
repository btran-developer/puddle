import PuddleCore
import UserNotifications

/// Speaks up only when captures are nearly dry or gone. The list says the same, so nothing is lost when notifications are off.
final class Notices {
    func ask() {
        Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) }
    }

    func tell(warned: Int, dried: Int) {
        if warned > 0 { send(Voice.nearlyDry(warned), "Unkept captures go to the Trash after \(Drying.days) days. These have a day left.", id: "warned") }
        if dried > 0 { send(Voice.dried(dried), "You can still put them back from there.", id: "dried") }
    }

    private func send(_ title: String, _ body: String, id: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        Task { try? await UNUserNotificationCenter.current().add(request) }
    }
}
