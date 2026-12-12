import Foundation
import ImageIO
import UIKit

struct NoorWidgetPayload {
    let image: UIImage?
    let caption: String
    let senderName: String
    let momentDate: Date?
    let hasMoment: Bool
    let isTextOnly: Bool
    let theme: WidgetTheme

    var timeAgoLabel: String {
        guard let date = momentDate else { return "" }
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 45 { return "Just now" }
        let mins = seconds / 60
        if mins < 60 { return "\(mins)m ago" }
        let hours = mins / 60
        if hours < 24 { return "\(hours)h ago" }
        let days = hours / 24
        if days == 1 { return "Yesterday" }
        if days < 7 { return "\(days)d ago" }
        return "\(days / 7)w ago"
    }
}

enum WidgetDataStore {
    static let appGroupId = "group.com.noor.app"
    static let keyImagePath = "noor_latest_image_path"
    static let keyCaption = "noor_latest_caption"
    static let keySenderName = "noor_latest_sender_name"
    static let keyTimestampMs = "noor_latest_timestamp_ms"
    static let keyThemeId = "noor_theme_id"
    static let keyHasMoment = "noor_has_moment"
    static let keyIsTextOnly = "noor_latest_is_text"

    static func load() -> NoorWidgetPayload {
        let defaults = UserDefaults(suiteName: appGroupId)
        let theme = WidgetTheme.forId(defaults?.string(forKey: keyThemeId))
        let hasMomentFlag = defaults?.bool(forKey: keyHasMoment) ?? false
        let isTextOnly = defaults?.bool(forKey: keyIsTextOnly) ?? false
        let caption = (defaults?.string(forKey: keyCaption) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let rawSender = (defaults?.string(forKey: keySenderName) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let senderName = rawSender.isEmpty ? "Partner" : rawSender

        let tsMs = readTimestampMs(from: defaults)
        let momentDate = tsMs > 0 ? Date(timeIntervalSince1970: Double(tsMs) / 1000.0) : nil

        let image = isTextOnly ? nil : loadDownsampledImage(defaults: defaults)

        return NoorWidgetPayload(
            image: image,
            caption: caption,
            senderName: senderName,
            momentDate: momentDate,
            hasMoment: hasMomentFlag && (image != nil || (isTextOnly && !caption.isEmpty)),
            isTextOnly: isTextOnly && image == nil,
            theme: theme
        )
    }

    private static func readTimestampMs(from defaults: UserDefaults?) -> Int64 {
        guard let obj = defaults?.object(forKey: keyTimestampMs) else { return 0 }
        if let num = obj as? NSNumber { return num.int64Value }
        if let str = obj as? String, let val = Int64(str) { return val }
        return 0
    }

    private static func loadDownsampledImage(defaults: UserDefaults?) -> UIImage? {
        var candidatePaths: [String] = []
        if let stored = defaults?.string(forKey: keyImagePath), !stored.isEmpty {
            candidatePaths.append(stored)
        }
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupId) {
            candidatePaths.append(
                containerURL
                    .appendingPathComponent("home_widget", isDirectory: true)
                    .appendingPathComponent("\(keyImagePath).jpg")
                    .path
            )
        }

        for path in candidatePaths {
            let url = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: path) else { continue }
            if let downsampled = downsample(imageAt: url, maxPixelSize: 640) {
                return downsampled
            }
            if let direct = UIImage(contentsOfFile: path) {
                return direct
            }
        }
        return nil
    }

    private static func downsample(imageAt url: URL, maxPixelSize: CGFloat) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else {
            return nil
        }
        let downsampleOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary

        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}
