import AppKit
import DropshiftCore
import SwiftUI

/// Owns the menu bar icon: click toggles the panel, dropping files on it converts them
/// with the current settings and opens the panel to show progress.
@MainActor
final class StatusItemController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private let model: ConversionModel

    init(model: ConversionModel) {
        self.model = model
        super.init()

        let hosting = NSHostingController(rootView: MenuContentView(model: model, onClose: { [weak self] in
            self?.popover.performClose(nil)
        }))
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting
        // Stay open while the user goes to Finder to drag files in. Closed by clicking the
        // icon again, pressing Esc, or the panel's close button.
        popover.behavior = .applicationDefined

        guard let button = statusItem.button else { return }
        button.image = NSImage(systemSymbolName: "arrow.triangle.2.circlepath", accessibilityDescription: "Dropshift")
        button.target = self
        button.action = #selector(togglePopover)

        let dropView = StatusItemDropView(frame: button.bounds)
        dropView.autoresizingMask = [.width, .height]
        dropView.onTargetedChange = { [weak button] isTargeted in button?.highlight(isTargeted) }
        dropView.onDrop = { [weak self] urls in self?.handleDrop(urls) }
        button.addSubview(dropView)
    }

    @objc private func togglePopover() {
        if popover.isShown { popover.performClose(nil) } else { showPopover() }
    }

    func showPopover() {
        guard let button = statusItem.button else { return }
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func handleDrop(_ urls: [URL]) {
        convert(urls, options: AppSettings.currentOptions)
    }

    /// Converts and opens the panel so the user sees progress.
    private func convert(_ urls: [URL], options: ImageConversionOptions) {
        guard !urls.isEmpty else { return }
        model.convert(urls, options: options)
        if !popover.isShown { showPopover() }
    }

    // MARK: - Finder services (right-click → Quick Actions / Services)

    /// Handler for the NSServices entries in Info.plist (NSMessage "convertFiles").
    /// NSUserData carries the target format; when it's absent, the panel's settings are used.
    @objc func convertFiles(
        _ pasteboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] ?? []
        guard !urls.isEmpty else {
            error.pointee = "No files were selected." as NSString
            return
        }
        var options = AppSettings.currentOptions
        if let format = userData.flatMap(ImageFormat.init(rawValue:)) {
            options.format = format
        }
        convert(urls, options: options)
    }
}

/// Transparent overlay on the status bar button that accepts file drops.
/// Clicks are passed through to the button underneath.
private final class StatusItemDropView: NSView {
    var onTargetedChange: (Bool) -> Void = { _ in }
    var onDrop: ([URL]) -> Void = { _ in }

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func mouseDown(with event: NSEvent) { superview?.mouseDown(with: event) }
    override func rightMouseDown(with event: NSEvent) { superview?.rightMouseDown(with: event) }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        guard ImageInputs.mayContainImages(fileURLs(from: sender)) else { return [] }
        onTargetedChange(true)
        return .copy
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        onTargetedChange(false)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        onTargetedChange(false)
        let urls = fileURLs(from: sender)
        guard !urls.isEmpty else { return false }
        onDrop(urls)
        return true
    }

    private func fileURLs(from info: any NSDraggingInfo) -> [URL] {
        info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] ?? []
    }
}
