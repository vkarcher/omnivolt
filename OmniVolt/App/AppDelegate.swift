import AppKit

enum SettingsWindow {
    private static let hasOpenedKey = "hasOpenedSettings"
    private static var open: (() -> Void)?

    // The action only exists inside a SwiftUI view, so the menu bar item, which is always alive, hands it over.
    // The first launch opens the settings: the app has no Dock icon, and its item may be small or text only.
    static func install(_ open: @escaping () -> Void) {
        self.open = open
        guard !UserDefaults.standard.bool(forKey: hasOpenedKey) else { return }
        UserDefaults.standard.set(true, forKey: hasOpenedKey)
        show()
    }

    static func show() {
        open?()
        // The cooperative activate() is refused while some apps keep focus, so the window is also raised itself.
        DispatchQueue.main.async {
            NSApplication.shared.activate(ignoringOtherApps: true)
            let window = NSApplication.shared.windows.first { $0.canBecomeMain && $0.isVisible }
            window?.makeKeyAndOrderFront(nil)
            window?.orderFrontRegardless()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindow.show()
        return true
    }
}
