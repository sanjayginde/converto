import AppKit

/// Plain AppKit entry point. Dropshift has no windows (just the status item and its popover),
/// so the SwiftUI App lifecycle and its placeholder scene aren't needed.
@main
@MainActor
enum DropshiftMain {
    private static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItemController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Info.plist sets LSUIElement for the bundled app; this also keeps the Dock icon
        // away when running the bare binary via `swift run`.
        NSApp.setActivationPolicy(.accessory)
        let controller = StatusItemController(model: ConversionModel())
        statusItemController = controller
        NSApp.servicesProvider = controller
        NSUpdateDynamicServices()
    }

    /// Opening the app again (Finder, Spotlight, `open`) shows the panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusItemController?.showPopover()
        return false
    }
}
