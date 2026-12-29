import Darwin
import Foundation

enum OutputNaming {
    /// Picks "name.ext", or "name 2.ext", "name 3.ext", … if taken, and atomically creates an
    /// empty placeholder there so two conversions running at once can't claim the same name.
    static func reserveURL(for input: URL, in directory: URL, fileExtension: String) throws -> URL {
        let base = input.deletingPathExtension().lastPathComponent
        for n in 1... {
            let name = n == 1 ? base : "\(base) \(n)"
            let candidate = directory.appending(path: name).appendingPathExtension(fileExtension)
            let fd = open(candidate.path, O_CREAT | O_EXCL | O_WRONLY, 0o644)
            if fd >= 0 {
                close(fd)
                return candidate
            }
            guard errno == EEXIST else {
                throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: candidate.path])
            }
        }
        fatalError("unreachable")
    }
}
