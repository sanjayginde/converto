import Foundation
import UniformTypeIdentifiers

public enum ImageInputs {
    /// Expands dropped/chosen items into convertible files (images and videos): files are kept if they're convertible,
    /// folders are searched recursively (hidden files and packages skipped).
    public static func collect(from urls: [URL]) -> [URL] {
        urls.flatMap { url -> [URL] in
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
            guard isDirectory else { return isConvertible(url) ? [url] : [] }
            let enumerator = FileManager.default.enumerator(
                at: url,
                includingPropertiesForKeys: [.contentTypeKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
            return (enumerator?.allObjects as? [URL] ?? [])
                .filter(isConvertible)
                .sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        }
    }

    /// Cheap check for drag hover: true if any item is an image, a video, or a folder (which might hold them).
    public static func mayContainImages(_ urls: [URL]) -> Bool {
        urls.contains { url in
            (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true || isConvertible(url)
        }
    }

    static func isConvertible(_ url: URL) -> Bool { isImage(url) || isVideo(url) }

    static func isImage(_ url: URL) -> Bool { contentType(of: url)?.conforms(to: .image) == true }

    /// Videos are always converted to GIF, whatever image format is selected.
    public static func isVideo(_ url: URL) -> Bool { contentType(of: url)?.conforms(to: .movie) == true }

    private static func contentType(of url: URL) -> UTType? {
        (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType
    }
}
