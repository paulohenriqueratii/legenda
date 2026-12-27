import Testing
@testable import Legenda

private let everyLanguageState: [LanguageState] = [.installed, .downloadable, .unsupported]

@Test(arguments: everyLanguageState, [true, false])
private func permissionIsCheckedFirst(languages: LanguageState, brilliantOpen: Bool) {
    #expect(Readiness.evaluate(hasPermission: false, languages: languages, brilliantOpen: brilliantOpen)
        == .needsScreenPermission)
}

@Test(arguments: [true, false])
private func languagesAreCheckedBeforeBrilliant(brilliantOpen: Bool) {
    #expect(Readiness.evaluate(hasPermission: true, languages: .unsupported, brilliantOpen: brilliantOpen)
        == .languagesUnsupported)
    #expect(Readiness.evaluate(hasPermission: true, languages: .downloadable, brilliantOpen: brilliantOpen)
        == .needsLanguages)
}

@Test private func brilliantIsCheckedLast() {
    #expect(Readiness.evaluate(hasPermission: true, languages: .installed, brilliantOpen: false)
        == .waitingForBrilliant)
    #expect(Readiness.evaluate(hasPermission: true, languages: .installed, brilliantOpen: true) == .ready)
}

@Test(arguments: [
    (Readiness.needsScreenPermission,
     "Para traduzir, a Legenda precisa ver a janela do Brilliant. Permita a gravação de tela nos Ajustes do Sistema."),
    (.needsLanguages, "Baixe os idiomas inglês e português da Apple para começar."),
    (.languagesUnsupported, "Este Mac não oferece a tradução de inglês para português da Apple."),
    (.waitingForBrilliant, "Abra o Brilliant para começar."),
    (.ready, "Traduzindo para o português."),
])
private func messageTellsTheUserWhatToDo(readiness: Readiness, message: String) {
    #expect(readiness.message == message)
}

@Test private func matchesBrilliantByItsName() {
    #expect(isBrilliant(appName: "Brilliant"))
    #expect(!isBrilliant(appName: "Legenda"))
    #expect(!isBrilliant(appName: nil))
}

@MainActor private final class FakeMac {
    var hasPermission = true
    var languages = LanguageState.installed
    var brilliantOpen = true

    func monitor() -> ReadinessMonitor {
        ReadinessMonitor(hasPermission: { self.hasPermission },
                         languageState: { self.languages },
                         isBrilliantOpen: { self.brilliantOpen })
    }
}

@MainActor @Test private func noticesWhatChangesWhileRunning() async {
    let mac = FakeMac()
    mac.hasPermission = false
    mac.languages = .downloadable
    mac.brilliantOpen = false
    let monitor = mac.monitor()

    await monitor.refresh()
    #expect(monitor.readiness == .needsScreenPermission)
    mac.hasPermission = true
    monitor.update()
    #expect(monitor.readiness == .needsLanguages)
    mac.languages = .installed
    await monitor.refresh()
    #expect(monitor.readiness == .waitingForBrilliant)
    mac.brilliantOpen = true
    monitor.update()
    #expect(monitor.readiness == .ready)
    mac.hasPermission = false
    monitor.update()
    #expect(monitor.readiness == .needsScreenPermission)
}

/// The languages are not known yet, so the only honest answers are "no permission" and "unknown".
@MainActor @Test private func doesNotGuessBeforeTheFirstLanguageCheck() {
    let mac = FakeMac()
    let monitor = mac.monitor()
    monitor.update()
    #expect(monitor.readiness == nil)
    mac.hasPermission = false
    monitor.update()
    #expect(monitor.readiness == .needsScreenPermission)
}
