import AppKit
import Foundation
import Observation
import Translation

enum LanguageState { case installed, downloadable, unsupported }

/// What still stands between the user and a translated lesson, in the order it must be solved.
enum Readiness: Equatable {
    case needsScreenPermission, needsLanguages, languagesUnsupported, waitingForBrilliant, ready

    static func evaluate(hasPermission: Bool, languages: LanguageState, brilliantOpen: Bool) -> Readiness {
        guard hasPermission else { return .needsScreenPermission }
        switch languages {
        case .unsupported: return .languagesUnsupported
        case .downloadable: return .needsLanguages
        case .installed: return brilliantOpen ? .ready : .waitingForBrilliant
        }
    }

    var message: String {
        switch self {
        case .needsScreenPermission:
            "Para traduzir, a Legenda precisa ver a janela do Brilliant. Permita a gravação de tela nos Ajustes do Sistema."
        case .needsLanguages: "Baixe os idiomas inglês e português da Apple para começar."
        case .languagesUnsupported: "Este Mac não oferece a tradução de inglês para português da Apple."
        case .waitingForBrilliant: "Abra o Brilliant para começar."
        case .ready: "Traduzindo para o português."
        }
    }

    /// Whether the setup window has something to tell the user. Opening Brilliant is not setup.
    var needsSetup: Bool {
        switch self {
        case .needsScreenPermission, .needsLanguages, .languagesUnsupported: true
        case .waitingForBrilliant, .ready: false
        }
    }
}

// MARK: - What the Mac says

let lessonLanguage = Locale.Language(identifier: "en")
let readerLanguage = Locale.Language(identifier: "pt-BR")

func appleLanguageState() async -> LanguageState {
    let availability = if #available(macOS 26.4, *) {
        // The live translation uses the fast models, so those are the ones that must be installed.
        LanguageAvailability(preferredStrategy: .lowLatency)
    } else {
        LanguageAvailability()
    }
    switch await availability.status(from: lessonLanguage, to: readerLanguage) {
    case .installed: return .installed
    case .supported: return .downloadable
    case .unsupported: return .unsupported
    @unknown default: return .unsupported
    }
}

/// The one place that knows how to recognise Brilliant. Its bundle identifier is not known yet.
func isBrilliant(appName: String?) -> Bool {
    appName == "Brilliant"
}

// MARK: - Keeping the answer current

/// Holds the latest `Readiness`. It never polls: its owner asks again when something may have changed.
@MainActor @Observable final class ReadinessMonitor {
    /// `nil` until the first language check has finished.
    private(set) var readiness: Readiness?

    @ObservationIgnored private var languages: LanguageState?
    @ObservationIgnored private let hasPermission: @MainActor () -> Bool
    @ObservationIgnored private let languageState: @MainActor () async -> LanguageState
    @ObservationIgnored private let isBrilliantOpen: @MainActor () -> Bool

    init(hasPermission: @escaping @MainActor () -> Bool = { CGPreflightScreenCaptureAccess() },
         languageState: @escaping @MainActor () async -> LanguageState = { await appleLanguageState() },
         isBrilliantOpen: @escaping @MainActor () -> Bool = {
             NSWorkspace.shared.runningApplications.contains { isBrilliant(appName: $0.localizedName) }
         }) {
        self.hasPermission = hasPermission
        self.languageState = languageState
        self.isBrilliantOpen = isBrilliantOpen
    }

    /// Checks at once what can be checked at once, and keeps the last known languages.
    func update() {
        let permitted = hasPermission()
        if let languages {
            readiness = .evaluate(hasPermission: permitted, languages: languages, brilliantOpen: isBrilliantOpen())
        } else {
            readiness = permitted ? nil : .needsScreenPermission
        }
    }

    /// Checks everything, including the languages.
    func refresh() async {
        languages = await languageState()
        update()
    }
}
