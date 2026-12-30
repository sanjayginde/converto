import DropshiftCore
import Foundation
import Observation

@MainActor
@Observable
final class ConversionModel {
    struct Job: Identifiable {
        enum State: Equatable {
            case running
            case done(URL)
            case failed(String)
        }

        let id = UUID()
        let input: URL
        var state: State
    }

    /// Most recent first.
    private(set) var jobs: [Job] = []
    private let maxJobs = 200
    private let maxConcurrent = min(4, ProcessInfo.processInfo.activeProcessorCount)

    var runningCount: Int { jobs.count { $0.state == .running } }

    func convert(_ urls: [URL], options: ImageConversionOptions) {
        let inputs = ImageInputs.collect(from: urls)
        guard !inputs.isEmpty else { return }

        let newJobs = inputs.map { Job(input: $0, state: .running) }
        jobs.insert(contentsOf: newJobs, at: 0)
        if jobs.count > maxJobs { jobs.removeLast(jobs.count - maxJobs) }

        let width = maxConcurrent
        Task {
            await withTaskGroup(of: (UUID, Job.State).self) { group in
                var pending = newJobs.makeIterator()
                for _ in 0..<width {
                    guard let job = pending.next() else { break }
                    group.addTask { (job.id, await Self.run(job.input, options: options)) }
                }
                for await (id, state) in group {
                    if let index = jobs.firstIndex(where: { $0.id == id }) {
                        jobs[index].state = state
                    }
                    if let job = pending.next() {
                        group.addTask { (job.id, await Self.run(job.input, options: options)) }
                    }
                }
            }
        }
    }

    func clearFinished() {
        jobs.removeAll { $0.state != .running }
    }

    /// Runs the (blocking) ImageIO/AVFoundation work off the main actor.
    /// Videos always become GIFs; images use the chosen format.
    @concurrent
    private nonisolated static func run(_ input: URL, options: ImageConversionOptions) async -> Job.State {
        do {
            if ImageInputs.isVideo(input) {
                return .done(try await VideoToGIF.convert(input, options: .init(outputDirectory: options.outputDirectory)))
            }
            return .done(try ImageConverter.convert(input, options: options))
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
