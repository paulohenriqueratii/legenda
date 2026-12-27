import AppKit
import SwiftUI
import Translation

/// Says what is missing and offers one button to solve it.
struct SetupView: View {
    let monitor: ReadinessMonitor
    @State private var languageDownload: TranslationSession.Configuration?

    var body: some View {
        VStack(spacing: 24) {
            if let readiness = monitor.readiness {
                Text(readiness.message)
                    .font(.title3)
                    .foregroundStyle(.black)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                stepButton(for: readiness)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(Color(red: 0x1F / 255, green: 0x6B / 255, blue: 0xFF / 255))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 380, height: 210)
        .background(.white)
        // On the outer view, because the session must not outlive the view it belongs to.
        .translationTask(languageDownload) { @Sendable [monitor] session in
            // This throws when the user says no. The button stays there to try again.
            guard (try? await session.prepareTranslation()) != nil else { return }
            // Apple does not say when a download ends, so look now and then until it has.
            while !Task.isCancelled {
                await monitor.refresh()
                guard await monitor.readiness == .needsLanguages else { return }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    @ViewBuilder private func stepButton(for readiness: Readiness) -> some View {
        switch readiness {
        case .needsScreenPermission: Button("Abrir Ajustes do Sistema", action: askForScreenPermission)
        case .needsLanguages: Button("Baixar idiomas", action: askForLanguages)
        case .languagesUnsupported, .waitingForBrilliant, .ready: EmptyView()
        }
    }

    private func askForScreenPermission() {
        // macOS shows its own question only once, but asking also puts Legenda in the settings list.
        CGRequestScreenCaptureAccess()
        if let settings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(settings)
        }
    }

    private func askForLanguages() {
        if languageDownload != nil {
            languageDownload?.invalidate()
        } else if #available(macOS 26.4, *) {
            languageDownload = .init(source: lessonLanguage, target: readerLanguage, preferredStrategy: .lowLatency)
        } else {
            languageDownload = .init(source: lessonLanguage, target: readerLanguage)
        }
    }
}

/// The small white window around `SetupView`.
@MainActor final class SetupWindow: NSObject, NSWindowDelegate {
    private let monitor: ReadinessMonitor
    private var window: NSWindow?

    init(monitor: ReadinessMonitor) {
        self.monitor = monitor
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // An app without a Dock icon may not be allowed to become active from its menu.
        window.orderFrontRegardless()
        Task { await monitor.refresh() }
    }

    /// Letting go of the window also ends any wait for a language download.
    func windowWillClose(_ notification: Notification) {
        window = nil
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SetupView(monitor: monitor)))
        window.title = "Legenda"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.backgroundColor = .white
        window.delegate = self
        window.center()
        return window
    }
}
