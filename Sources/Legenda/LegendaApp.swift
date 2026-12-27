import AppKit

@main
enum LegendaApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        // The application does not keep its delegate alive.
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private let monitor = ReadinessMonitor()
    private lazy var setupWindow = SetupWindow(monitor: monitor)
    private lazy var statusMenu = StatusMenu(monitor: monitor) { [weak self] in self?.setupWindow.show() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusMenu.install()
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            workspace.addObserver(self, selector: #selector(runningAppsChanged), name: name, object: nil)
        }
        Task {
            await monitor.refresh()
            if monitor.readiness?.needsSetup == true { setupWindow.show() }
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        Task { await monitor.refresh() }
    }

    /// Opening the app again is a way in when the menu bar has no room for the icon.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        setupWindow.show()
        return false
    }

    @objc private func runningAppsChanged(_ notification: Notification) {
        monitor.update()
    }
}

/// The menu bar icon and its menu.
@MainActor final class StatusMenu: NSObject, NSMenuDelegate {
    private let monitor: ReadinessMonitor
    private let openSetup: () -> Void
    private var statusItem: NSStatusItem?
    private(set) var isTranslating = true

    init(monitor: ReadinessMonitor, openSetup: @escaping () -> Void) {
        self.monitor = monitor
        self.openSetup = openSetup
    }

    func install() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "captions.bubble", accessibilityDescription: "Legenda")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        monitor.update()
        fill(menu)
    }

    /// The languages take a moment to check, so the menu opens first and is corrected if they changed.
    func menuWillOpen(_ menu: NSMenu) {
        let shown = monitor.readiness
        Task {
            await monitor.refresh()
            if monitor.readiness != shown { fill(menu) }
        }
    }

    private func fill(_ menu: NSMenu) {
        menu.removeAllItems()
        let toggle = NSMenuItem(title: "Traduzir", action: #selector(toggleTranslation), keyEquivalent: "")
        toggle.target = self
        toggle.state = isTranslating ? .on : .off
        menu.addItem(toggle)

        // "Traduzindo" would be untrue while the user has it switched off.
        if let readiness = monitor.readiness, isTranslating || readiness != .ready {
            menu.addItem(messageItem(readiness.message))
            if readiness.needsSetup {
                let setup = NSMenuItem(title: "Configurar…", action: #selector(showSetup), keyEquivalent: "")
                setup.target = self
                menu.addItem(setup)
            }
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Sair", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
    }

    /// A line that cannot be chosen, with each sentence on its own row so the menu stays narrow.
    private func messageItem(_ message: String) -> NSMenuItem {
        let item = NSMenuItem(title: message, action: nil, keyEquivalent: "")
        item.attributedTitle = NSAttributedString(string: message.replacingOccurrences(of: ". ", with: ".\n"),
                                                  attributes: [.font: NSFont.menuFont(ofSize: 0)])
        return item
    }

    @objc private func toggleTranslation() {
        isTranslating.toggle()
    }

    @objc private func showSetup() {
        openSetup()
    }
}
