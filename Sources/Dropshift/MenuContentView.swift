import AppKit
import DropshiftCore
import SwiftUI

struct MenuContentView: View {
    let model: ConversionModel
    var onClose: () -> Void = {}

    @AppStorage(AppSettings.formatKey) private var formatRaw = AppSettings.defaultFormat.rawValue
    @AppStorage(AppSettings.qualityKey) private var quality = AppSettings.defaultQuality
    @State private var isTargeted = false

    private var format: ImageFormat { ImageFormat(rawValue: formatRaw) ?? .jpeg }
    private var options: ImageConversionOptions { .init(format: format, quality: quality) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Dropshift").font(.headline)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .keyboardShortcut(.cancelAction)
                .help("Close (Esc)")
            }
            dropZone
            settings
            if !model.jobs.isEmpty {
                Divider()
                recent
            }
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 320)
    }

    private var dropZone: some View {
        VStack(spacing: 6) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 28))
                .foregroundStyle(isTargeted ? Color.accentColor : .secondary)
            Text("Drop images, videos or folders here")
                .font(.callout.weight(.medium))
            Text("…or onto the menu bar icon, or click to choose")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 110)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isTargeted ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .foregroundStyle(isTargeted ? Color.accentColor : Color.secondary.opacity(0.5))
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: chooseFiles)
        .dropDestination(for: URL.self) { urls, _ in
            model.convert(urls, options: options)
            return !urls.isEmpty
        } isTargeted: { isTargeted = $0 }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Convert to", selection: $formatRaw) {
                ForEach(ImageFormat.writable) { format in
                    Text(format.displayName).tag(format.rawValue)
                }
            }
            .pickerStyle(.menu)

            if format.supportsQuality {
                HStack {
                    Text("Quality")
                    Slider(value: $quality, in: 0.1...1)
                    Text("\(Int((quality * 100).rounded()))%")
                        .monospacedDigit()
                        .frame(width: 38, alignment: .trailing)
                }
            }

            Text("Videos become GIFs. Each file is saved in the same folder as its original. Originals are never changed.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(model.runningCount > 0 ? "Converting… \(model.runningCount) left" : "Recent")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button("Clear", action: model.clearFinished)
                    .buttonStyle(.link)
                    .font(.caption)
            }
            ForEach(model.jobs.prefix(visibleJobs)) { job in
                JobRow(job: job)
            }
            if model.jobs.count > visibleJobs {
                Text("and \(model.jobs.count - visibleJobs) more")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private let visibleJobs = 8

    private var footer: some View {
        HStack {
            Button("Choose Files…", action: chooseFiles)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
    }

    private func chooseFiles() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .movie]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.prompt = "Convert"
        panel.message = "Choose images or folders to convert to \(format.displayName)"
        let options = options
        NSApp.activate()
        if panel.runModal() == .OK {
            model.convert(panel.urls, options: options)
        }
    }
}

private struct JobRow: View {
    let job: ConversionModel.Job

    var body: some View {
        HStack(spacing: 8) {
            icon.frame(width: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).lineLimit(1).truncationMode(.middle)
                if case .failed(let message) = job.state {
                    Text(message).font(.caption).foregroundStyle(.red).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            if case .done(let url) = job.state {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Show in Finder")
            }
        }
        .font(.callout)
    }

    private var title: String {
        if case .done(let url) = job.state {
            return "\(job.input.lastPathComponent) → \(url.lastPathComponent)"
        }
        return job.input.lastPathComponent
    }

    @ViewBuilder private var icon: some View {
        switch job.state {
        case .running: ProgressView().controlSize(.small)
        case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed: Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
        }
    }
}
