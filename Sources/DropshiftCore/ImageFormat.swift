import Foundation
import ImageIO
import UniformTypeIdentifiers

/// An image format Dropshift can write.
public enum ImageFormat: String, CaseIterable, Identifiable, Sendable {
    case jpeg, png, heic, tiff, gif, bmp

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .jpeg: "JPEG"
        case .png: "PNG"
        case .heic: "HEIC"
        case .tiff: "TIFF"
        case .gif: "GIF"
        case .bmp: "BMP"
        }
    }

    public var utType: UTType {
        switch self {
        case .jpeg: .jpeg
        case .png: .png
        case .heic: .heic
        case .tiff: .tiff
        case .gif: .gif
        case .bmp: .bmp
        }
    }

    /// The extension used for output files ("jpg" rather than UTType's "jpeg").
    public var fileExtension: String {
        switch self {
        case .jpeg: "jpg"
        default: rawValue
        }
    }

    /// Whether the format takes a lossy compression quality setting.
    public var supportsQuality: Bool { self == .jpeg || self == .heic }

    /// Formats without an alpha channel get transparent areas flattened onto white.
    public var supportsAlpha: Bool { self != .jpeg && self != .bmp }

    /// Formats that keep every frame of a multi-frame source (e.g. an animated GIF).
    public var supportsMultipleFrames: Bool { self == .gif || self == .tiff }

    /// The formats this Mac's ImageIO can actually encode, in display order.
    public static let writable: [ImageFormat] = {
        let ids = Set((CGImageDestinationCopyTypeIdentifiers() as? [String]) ?? [])
        return allCases.filter { ids.contains($0.utType.identifier) }
    }()
}
