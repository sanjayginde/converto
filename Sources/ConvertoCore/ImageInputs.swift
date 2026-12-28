import Foundation
import UniformTypeIdentifiers

public enum ImageInputs {
    /// Expands dropped/chosen items into image files: files are kept if they're images,
    /// folders are searched recursively (hidden files and packages skipped).
    public static func collect(from urls: [URL]) -> [URL] {
        urls.flatMap { url -> [URL] in
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
            guard isDirectory else { return isImage(url) ? [url] : [] }
            let enumerator = FileManager.default.enumerator(
                at: url,
                includingPropertiesForKeys: [.contentTypeKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
            return (enumerator?.allObjects as? [URL] ?? [])
                .filter(isImage)
                .sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        }
    }

    /// Cheap check for drag hover: true if any item is an image or a folder (which might hold images).
    public static func mayContainImages(_ urls: [URL]) -> Bool {
        urls.contains { url in
            (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true || isImage(url)
        }
    }

    static func isImage(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType?.conforms(to: .image) == true
    }
}
