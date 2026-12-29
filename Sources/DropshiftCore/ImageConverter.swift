import CoreGraphics
import Foundation
import ImageIO

public struct ImageConversionOptions: Sendable, Equatable {
    public var format: ImageFormat
    /// Lossy compression quality, 0...1. Used only by formats where `supportsQuality` is true.
    public var quality: Double
    /// Where to write the output. `nil` means next to the original.
    public var outputDirectory: URL?

    public init(format: ImageFormat, quality: Double = 0.85, outputDirectory: URL? = nil) {
        self.format = format
        self.quality = quality
        self.outputDirectory = outputDirectory
    }
}

public enum ImageConversionError: LocalizedError, Equatable {
    case unreadable(URL)
    case unsupportedOutput(ImageFormat)
    case writeFailed(URL)

    public var errorDescription: String? {
        switch self {
        case .unreadable(let url): "Couldn't read \(url.lastPathComponent) as an image."
        case .unsupportedOutput(let format): "This Mac can't write \(format.displayName) files."
        case .writeFailed(let url): "Couldn't write \(url.lastPathComponent)."
        }
    }
}

public enum ImageConverter {
    /// Converts one image file and returns the URL of the new file.
    /// Never overwrites: an existing name gets " 2", " 3", … appended, as Finder does.
    /// Metadata (EXIF, orientation, color profile) is carried over.
    public static func convert(_ input: URL, options: ImageConversionOptions) throws -> URL {
        guard let source = CGImageSourceCreateWithURL(input as CFURL, nil),
              CGImageSourceGetCount(source) > 0
        else { throw ImageConversionError.unreadable(input) }

        let format = options.format
        let frameCount = format.supportsMultipleFrames ? CGImageSourceGetCount(source) : 1
        let directory = options.outputDirectory ?? input.deletingLastPathComponent()
        let output = try OutputNaming.reserveURL(for: input, in: directory, fileExtension: format.fileExtension)

        do {
            guard let destination = CGImageDestinationCreateWithURL(
                output as CFURL, format.utType.identifier as CFString, frameCount, nil
            ) else { throw ImageConversionError.unsupportedOutput(format) }

            for index in 0..<frameCount {
                guard let image = CGImageSourceCreateImageAtIndex(source, index, nil) else {
                    throw ImageConversionError.unreadable(input)
                }
                var properties = (CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]) ?? [:]
                if format.supportsQuality {
                    properties[kCGImageDestinationLossyCompressionQuality] = options.quality
                }
                let frame = (!format.supportsAlpha && image.hasAlpha) ? (flattenedOntoWhite(image) ?? image) : image
                CGImageDestinationAddImage(destination, frame, properties as CFDictionary)
            }

            guard CGImageDestinationFinalize(destination) else {
                throw ImageConversionError.writeFailed(output)
            }
            return output
        } catch {
            // Remove the placeholder (or partial file) so failures leave nothing behind.
            try? FileManager.default.removeItem(at: output)
            throw error
        }
    }

    /// Draws the image over a white background so transparent pixels don't turn black in JPEG/BMP.
    static func flattenedOntoWhite(_ image: CGImage) -> CGImage? {
        let colorSpace = image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil }
            ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(rect)
        context.draw(image, in: rect)
        return context.makeImage()
    }
}

private extension CGImage {
    var hasAlpha: Bool {
        switch alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: false
        default: true
        }
    }
}
