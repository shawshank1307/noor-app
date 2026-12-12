import Foundation
import UserNotifications
import WidgetKit

/// Intercepts incoming FCM / APNs notifications even when the app is terminated,
/// downloads the latest moment image (or saves text note) into the shared App Group
/// container, and triggers WidgetKit timeline reload immediately.
final class NotificationService: UNNotificationServiceExtension {
    private let appGroupId = "group.com.noor.app"
    private let widgetKind = "NoorWidget"

    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var bestAttemptContent: UNMutableNotificationContent?

    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        self.contentHandler = contentHandler
        self.bestAttemptContent = (request.content.mutableCopy() as? UNMutableNotificationContent)

        guard let bestAttemptContent = bestAttemptContent else {
            contentHandler(request.content)
            return
        }

        let userInfo = request.content.userInfo
        let imageUrlString = (userInfo["imageUrl"] as? String) ?? (userInfo["gcm.notification.image"] as? String)
        let caption = (userInfo["caption"] as? String) ?? ""
        let senderName = (userInfo["senderName"] as? String) ?? "Partner"
        let momentId = (userInfo["momentId"] as? String) ?? ""
        let isTextOnly = (userInfo["momentType"] as? String) == "text"
        let timestampMs = parseTimestampMs(userInfo["createdAtMs"]) ?? Int64(Date().timeIntervalSince1970 * 1000)

        if bestAttemptContent.title.isEmpty {
            bestAttemptContent.title = isTextOnly ? senderName : "\(senderName) sent you a moment"
        }

        if isTextOnly || imageUrlString == nil || imageUrlString?.isEmpty == true {
            saveMetadataOnly(
                caption: caption,
                senderName: senderName,
                momentId: momentId,
                timestampMs: timestampMs,
                isTextOnly: true
            )
            WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
            contentHandler(bestAttemptContent)
            return
        }

        guard let urlString = imageUrlString, let url = URL(string: urlString) else {
            WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
            contentHandler(bestAttemptContent)
            return
        }

        let task = URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            defer {
                WidgetCenter.shared.reloadTimelines(ofKind: self?.widgetKind ?? "NoorWidget")
                contentHandler(bestAttemptContent)
            }
            guard let self = self, let data = data, !data.isEmpty else { return }
            self.persistImageAndMetadata(
                data: data,
                caption: caption,
                senderName: senderName,
                momentId: momentId,
                timestampMs: timestampMs
            )
        }
        task.resume()
    }

    override func serviceExtensionTimeWillExpire() {
        if let contentHandler = contentHandler, let bestAttemptContent = bestAttemptContent {
            contentHandler(bestAttemptContent)
        }
    }

    private func parseTimestampMs(_ value: Any?) -> Int64? {
        if let num = value as? NSNumber { return num.int64Value }
        if let str = value as? String { return Int64(str) }
        return nil
    }

    private func saveMetadataOnly(
        caption: String,
        senderName: String,
        momentId: String,
        timestampMs: Int64,
        isTextOnly: Bool
    ) {
        let defaults = UserDefaults(suiteName: appGroupId)
        defaults?.set(caption, forKey: "noor_latest_caption")
        defaults?.set(senderName, forKey: "noor_latest_sender_name")
        defaults?.set(timestampMs, forKey: "noor_latest_timestamp_ms")
        defaults?.set(isTextOnly, forKey: "noor_latest_is_text")
        defaults?.set(true, forKey: "noor_has_moment")
        if !momentId.isEmpty {
            defaults?.set(momentId, forKey: "noor_latest_moment_id")
        }
        defaults?.synchronize()
    }

    private func persistImageAndMetadata(
        data: Data,
        caption: String,
        senderName: String,
        momentId: String,
        timestampMs: Int64
    ) {
        guard let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupId) else {
            return
        }
        let widgetDir = containerURL.appendingPathComponent("home_widget", isDirectory: true)
        try? FileManager.default.createDirectory(at: widgetDir, withIntermediateDirectories: true)

        let imageFileURL = widgetDir.appendingPathComponent("noor_latest_image_path.jpg")
        try? data.write(to: imageFileURL, options: .atomic)

        let defaults = UserDefaults(suiteName: appGroupId)
        defaults?.set(imageFileURL.path, forKey: "noor_latest_image_path")
        defaults?.set(caption, forKey: "noor_latest_caption")
        defaults?.set(senderName, forKey: "noor_latest_sender_name")
        defaults?.set(timestampMs, forKey: "noor_latest_timestamp_ms")
        defaults?.set(false, forKey: "noor_latest_is_text")
        defaults?.set(true, forKey: "noor_has_moment")
        if !momentId.isEmpty {
            defaults?.set(momentId, forKey: "noor_latest_moment_id")
        }
        defaults?.synchronize()
    }
}
