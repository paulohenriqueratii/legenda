enum LanguageState { case installed, downloadable, unsupported }

enum Readiness: Equatable {
    case needsScreenPermission, needsLanguages, languagesUnsupported, waitingForBrilliant, ready

    static func evaluate(hasPermission: Bool, languages: LanguageState, brilliantOpen: Bool) -> Readiness {
        .ready
    }

    var message: String { "" }
}

func isBrilliant(appName: String?) -> Bool { false }

@MainActor final class ReadinessMonitor {
    private(set) var readiness: Readiness?

    init(hasPermission: @escaping @MainActor () -> Bool,
         languageState: @escaping @MainActor () async -> LanguageState,
         isBrilliantOpen: @escaping @MainActor () -> Bool) {}

    func update() {}
    func refresh() async {}
}
