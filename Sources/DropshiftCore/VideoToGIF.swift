@preconcurrency import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct GIFOptions: Sendable, Equatable {
    /// Frames sampled per second of video.
    public var framesPerSecond: Double
    /// Frames wider than this are scaled down (keeps Retina screen recordings a sensible size).
    public var maxPixelWidth: Int
    /// Where to write the output. `nil` means next to the original.
    public var outputDirectory: URL?

    public init(framesPerSecond: Double = 12, maxPixelWidth: Int = 960, outputDirectory: URL? = nil) {
        self.framesPerSecond = framesPerSecond
        self.maxPixelWidth = maxPixelWidth
        self.outputDirectory = outputDirectory
    }
}

public enum VideoConversionError: LocalizedError, Equatable {
    case unreadable(URL)
    case writeFailed(URL)

    public var errorDescription: String? {
        switch self {
        case .unreadable(let url): "Couldn't read \(url.lastPathComponent) as a video."
        case .writeFailed(let url): "Couldn't write \(url.lastPathComponent)."
        }
    }
}

public enum VideoToGIF {
    /// Converts a video (anything AVFoundation can play: MOV, MP4, M4V, …) into a looping GIF
    /// and returns its URL. Never overwrites, same naming rules as `ImageConverter`.
    public static func convert(_ input: URL, options: GIFOptions = .init()) async throws -> URL {
        let asset = AVURLAsset(url: input)
        // Sample the video track's own range, not the asset's duration: audio that runs past the
        // last video frame would otherwise ask for frames that don't exist.
        let videoRange: CMTimeRange
        do {
            guard try await asset.load(.isReadable),
                  let track = try await asset.loadTracks(withMediaType: .video).first
            else { throw VideoConversionError.unreadable(input) }
            videoRange = try await track.load(.timeRange)
        } catch {
            throw VideoConversionError.unreadable(input)
        }
        let start = videoRange.start.seconds
        let seconds = videoRange.duration.seconds
        guard start.isFinite, seconds.isFinite, seconds > 0 else { throw VideoConversionError.unreadable(input) }

        let step = 1 / options.framesPerSecond
        let frameCount = max(1, Int((seconds * options.framesPerSecond).rounded(.down)))
        let times = (0..<frameCount).map { CMTime(seconds: start + Double($0) * step, preferredTimescale: 600) }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: options.maxPixelWidth, height: 0)
        let tolerance = CMTime(seconds: step / 2, preferredTimescale: 600)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance

        let directory = options.outputDirectory ?? input.deletingLastPathComponent()
        let output = try OutputNaming.reserveURL(for: input, in: directory, fileExtension: "gif")

        do {
            guard let destination = CGImageDestinationCreateWithURL(
                output as CFURL, UTType.gif.identifier as CFString, frameCount, nil
            ) else { throw VideoConversionError.writeFailed(output) }

            CGImageDestinationSetProperties(destination, [
                kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0],
            ] as CFDictionary)
            func add(_ image: CGImage, delay: Double) {
                CGImageDestinationAddImage(destination, image, [
                    kCGImagePropertyGIFDictionary: [
                        kCGImagePropertyGIFDelayTime: delay,
                        kCGImagePropertyGIFUnclampedDelayTime: delay,
                    ],
                ] as CFDictionary)
            }

            // Each frame is held back until the next one decodes, so a frame that fails to decode
            // extends the one before it (or, at the start, the first good one) instead of
            // dropping its time and making the GIF play fast. Fewer images than the declared
            // count is fine for ImageIO; only more fails.
            var held: CGImage?
            var heldDelay = 0.0
            var written = 0
            for await result in generator.images(for: times) {
                if let image = try? result.image {
                    if let held {
                        add(held, delay: heldDelay)
                        written += 1
                        heldDelay = 0
                    }
                    held = image
                }
                heldDelay += step
            }
            guard let held else { throw VideoConversionError.unreadable(input) }
            add(held, delay: heldDelay)
            guard CGImageDestinationFinalize(destination) else {
                throw VideoConversionError.writeFailed(output)
            }
            return output
        } catch {
            try? FileManager.default.removeItem(at: output)
            throw error
        }
    }
}
