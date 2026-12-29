import DropshiftCore
import Foundation

/// User settings shared by the panel (via @AppStorage) and icon drops (read directly).
enum AppSettings {
    static let formatKey = "outputFormat"
    static let qualityKey = "quality"
    static let defaultFormat = ImageFormat.jpeg
    static let defaultQuality = 0.85

    static var currentOptions: ImageConversionOptions {
        let defaults = UserDefaults.standard
        let format = defaults.string(forKey: formatKey).flatMap(ImageFormat.init(rawValue:)) ?? defaultFormat
        let quality = defaults.object(forKey: qualityKey) as? Double ?? defaultQuality
        return ImageConversionOptions(format: format, quality: quality)
    }
}
