import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import DropshiftCore

struct ImageConverterTests {
    let dir: URL

    init() throws {
        dir = FileManager.default.temporaryDirectory
            .appending(path: "DropshiftTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    @Test(arguments: ImageFormat.writable)
    func convertsPNGToEveryWritableFormat(format: ImageFormat) throws {
        let input = try makePNG(named: "sample")
        let output = try ImageConverter.convert(input, options: .init(format: format))

        #expect(output.pathExtension == format.fileExtension)
        let source = try #require(CGImageSourceCreateWithURL(output as CFURL, nil))
        #expect(CGImageSourceGetType(source) as String? == format.utType.identifier)
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        #expect(props?[kCGImagePropertyPixelWidth] as? Int == 40)
        #expect(props?[kCGImagePropertyPixelHeight] as? Int == 20)
    }

    @Test(.enabled(if: ImageFormat.writable.contains(.heic)))
    func convertsHEICToJPEGAndPNG() throws {
        let heic = try ImageConverter.convert(try makePNG(named: "photo"), options: .init(format: .heic))
        let jpg = try ImageConverter.convert(heic, options: .init(format: .jpeg))
        let png = try ImageConverter.convert(heic, options: .init(format: .png))
        #expect(jpg.lastPathComponent == "photo.jpg")
        #expect(png.lastPathComponent == "photo 2.png") // photo.png is the original
        #expect(try pixel(of: jpg, x: 30, y: 10).r > 200) // right half is red
    }

    @Test func flattensTransparencyOntoWhiteForJPEG() throws {
        let output = try ImageConverter.convert(try makePNG(named: "alpha"), options: .init(format: .jpeg))
        let left = try pixel(of: output, x: 5, y: 10) // transparent in the source
        #expect(left.r > 240 && left.g > 240 && left.b > 240)
    }

    @Test func neverOverwritesExistingFiles() throws {
        let input = try makePNG(named: "dup")
        let first = try ImageConverter.convert(input, options: .init(format: .jpeg))
        let second = try ImageConverter.convert(input, options: .init(format: .jpeg))
        let third = try ImageConverter.convert(input, options: .init(format: .jpeg))
        #expect([first, second, third].map(\.lastPathComponent) == ["dup.jpg", "dup 2.jpg", "dup 3.jpg"])
    }

    @Test func writesToCustomOutputDirectory() throws {
        let out = dir.appending(path: "out")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let output = try ImageConverter.convert(try makePNG(named: "x"), options: .init(format: .tiff, outputDirectory: out))
        #expect(output.deletingLastPathComponent().lastPathComponent == "out")
    }

    @Test func unreadableInputThrowsAndLeavesNothingBehind() throws {
        let bogus = dir.appending(path: "notimage.heic")
        try Data("hello".utf8).write(to: bogus)
        #expect(throws: ImageConversionError.unreadable(bogus)) {
            try ImageConverter.convert(bogus, options: .init(format: .jpeg))
        }
        #expect(!FileManager.default.fileExists(atPath: dir.appending(path: "notimage.jpg").path))
    }

    @Test func collectsImagesFromFilesAndFolders() throws {
        let sub = dir.appending(path: "folder/nested")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        let a = try makePNG(named: "folder/a")
        let b = try makePNG(named: "folder/nested/b")
        try Data("text".utf8).write(to: dir.appending(path: "folder/readme.txt"))

        let found = ImageInputs.collect(from: [dir.appending(path: "folder")])
        #expect(found.map(\.lastPathComponent) == [a, b].map(\.lastPathComponent))
    }

    @Test func dragHoverAcceptsImagesAndFoldersOnly() throws {
        let text = dir.appending(path: "notes.txt")
        try Data("text".utf8).write(to: text)
        #expect(!ImageInputs.mayContainImages([text]))
        #expect(ImageInputs.mayContainImages([text, try makePNG(named: "pic")]))
        #expect(ImageInputs.mayContainImages([dir]))
    }

    // MARK: - Helpers

    /// 40×20 PNG: left half fully transparent, right half opaque red.
    private func makePNG(named name: String) throws -> URL {
        let url = dir.appending(path: name).appendingPathExtension("png")
        let ctx = try #require(CGContext(
            data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        ctx.fill(CGRect(x: 20, y: 0, width: 20, height: 20))
        let image = try #require(ctx.makeImage())
        let dest = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        #expect(CGImageDestinationFinalize(dest))
        return url
    }

    private func pixel(of url: URL, x: Int, y: Int) throws -> (r: UInt8, g: UInt8, b: UInt8) {
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let ctx = try #require(CGContext(
            data: &data, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let i = (y * image.width + x) * 4
        return (data[i], data[i + 1], data[i + 2])
    }
}
