@preconcurrency import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import DropshiftCore

struct VideoToGIFTests {
    let dir: URL

    init() throws {
        dir = FileManager.default.temporaryDirectory
            .appending(path: "DropshiftVideoTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    @Test func convertsVideoToLoopingScaledGIF() async throws {
        let movie = try await makeMovie(named: "clip", width: 320, height: 160, seconds: 1)
        #expect(ImageInputs.isVideo(movie))
        #expect(ImageInputs.collect(from: [dir]).map(\.lastPathComponent) == ["clip.mov"])

        let gif = try await VideoToGIF.convert(movie, options: .init(framesPerSecond: 10, maxPixelWidth: 160))

        #expect(gif.lastPathComponent == "clip.gif")
        let source = try #require(CGImageSourceCreateWithURL(gif as CFURL, nil))
        #expect(CGImageSourceGetCount(source) == 10)
        let frame = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        #expect(frame?[kCGImagePropertyPixelWidth] as? Int == 160)
        #expect(frame?[kCGImagePropertyPixelHeight] as? Int == 80)
        let file = CGImageSourceCopyProperties(source, nil) as? [CFString: Any]
        let gifProps = file?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        #expect(gifProps?[kCGImagePropertyGIFLoopCount] as? Int == 0)
    }

    @Test func rejectsNonVideoAndLeavesNothingBehind() async throws {
        let bogus = dir.appending(path: "notes.mov")
        try Data("not a movie".utf8).write(to: bogus)
        await #expect(throws: VideoConversionError.unreadable(bogus)) {
            try await VideoToGIF.convert(bogus)
        }
        #expect(!FileManager.default.fileExists(atPath: dir.appending(path: "notes.gif").path))
    }

    /// Writes a solid-colour H.264 movie with AVAssetWriter.
    private func makeMovie(named name: String, width: Int, height: Int, seconds: Int) async throws -> URL {
        let url = dir.appending(path: "\(name).mov")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let fps: Int32 = 30
        for i in 0..<(Int(fps) * seconds) {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, nil, &buffer)
            let pixels = try #require(buffer)
            CVPixelBufferLockBaseAddress(pixels, [])
            memset(CVPixelBufferGetBaseAddress(pixels), Int32(i * 8 % 255), CVPixelBufferGetDataSize(pixels))
            CVPixelBufferUnlockBaseAddress(pixels, [])
            adaptor.append(pixels, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: fps))
        }
        input.markAsFinished()
        await writer.finishWriting()
        #expect(writer.status == .completed)
        return url
    }
}
