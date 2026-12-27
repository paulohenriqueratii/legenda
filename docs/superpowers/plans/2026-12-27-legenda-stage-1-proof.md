# Legenda Stage 1 (Proof) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show Apple's Brazilian Portuguese over the English in the Brilliant window, live, and measure whether it is fast and accurate enough to continue.

**Architecture:** `LegendaCore` holds every decision that needs no screen (joining lines, filtering, change detection, fitting, late results) and is tested on Linux or macOS. `Legenda` is a thin macOS app around it: ScreenCaptureKit, then Vision, then Apple Translation, then a click-through overlay.

**Tech Stack:** Swift 6, Swift Testing, AppKit, SwiftUI, ScreenCaptureKit, Vision, Translation. No third-party packages in this stage.

**Spec:** `docs/superpowers/specs/2026-12-27-legenda-design.md`

## Scope

This plan covers only step 1 of the design's order of work. That step is a stop point: its measurements decide whether the rest is worth building. Each later stage gets its own plan after the previous one passes:

- **Stage 2:** pill, settings, first-launch flow, right Option key, "Ver em inglês nesta tela", glossary, saved translations, hover for text that does not fit, dark mode
- **Stage 3:** TranslateGemma, downloads, 30-passage comparison
- **Stage 4:** Kokoro and Qwen3-TTS, numbers as words, pronunciation list, sentence highlight

## Global Constraints

- macOS 26 or newer, Apple silicon only.
- Translation is English to Brazilian Portuguese (`en` to `pt-BR`).
- Everything is free and local. No network calls except Apple's own language download.
- Captured images stay in memory and are never written to disk. Logs contain numbers only, never lesson text.
- All text the user sees is in Brazilian Portuguese.
- Blue `#1F6BFF`, pale blue `#EAF1FF`, white surfaces.
- Fade in 180 ms. No movement when Reduce Motion is on.
- Settle time 250 ms. Smallest font scale 0.85.
- Target: Portuguese within 0.7 s of the screen settling.
- `LegendaCore` imports only `Foundation`, so it builds on Linux.
- Coordinates in `LegendaCore` are points from the window's top-left corner.

## Review Focus

1. **Tapping Continue before the translation returns:** the old Portuguese must never appear on the new screen. (Task 4)
2. **Another window in front of Brilliant:** Portuguese must not float over that app. (Task 6)
3. **Moving Brilliant to a display with a different scale:** text must stay aligned. (Tasks 6 and 8)
4. **Answer choices that repeat the same text:** each one keeps its own position and translation. (Task 4)
5. **Permission or languages missing:** the user sees a reason in Portuguese, not an app that silently does nothing. (Task 7)

## Files

```
Package.swift
Sources/LegendaCore/   TextLine.swift  ParagraphGrouper.swift  TextFilter.swift
                       ChangeDetector.swift  LessonState.swift
                       TextLayout.swift  WindowGeometry.swift
Sources/Legenda/       LegendaApp.swift  Readiness.swift  SetupView.swift
                       BrilliantWindow.swift  WindowCapture.swift  TextReader.swift
                       AppleTranslator.swift  Overlay.swift  Coordinator.swift  ProofLog.swift
Tests/LegendaCoreTests/   one test file per core file
Tests/LegendaTests/       TextReaderTests.swift  ReadinessTests.swift  CoordinatorTests.swift  Fixtures/brilliant-intro.png
scripts/make-app.sh    Resources/Info.plist    .github/workflows/mac.yml
```

`Package.swift` declares the `Legenda` and `LegendaTests` targets only inside `#if os(macOS)`.

---

## Part A: no Mac needed

Swift 6.3.3 from the official `swift:6.3-noble` image was downloaded and ran a test package on this Linux machine. `docs/superpowers/plans/assets/brilliant-intro.png` is the user's screenshot, cropped to the Brilliant window.

### Task 1: Package and paragraph joining

**Files:** Create `Package.swift`, `.gitignore`, `Sources/LegendaCore/TextLine.swift`, `Sources/LegendaCore/ParagraphGrouper.swift`. Test: `Tests/LegendaCoreTests/ParagraphGrouperTests.swift`

**Interfaces — Produces:**
```swift
public struct TextLine: Equatable, Sendable { public var text: String; public var box: CGRect; public var confidence: Float }
public struct Paragraph: Equatable, Sendable { public var text: String; public var box: CGRect; public var lineHeight: CGFloat; public var lineCount: Int; public var isCentered: Bool }
public func groupParagraphs(_ lines: [TextLine]) -> [Paragraph]
```

- [ ] **Step 1:** The repository and branch already exist. Create the package with tools version 6.2 and platform `.macOS(.v26)`. Ignore `.build/`, `dist/` and `.DS_Store`.
- [ ] **Step 2: Write the failing tests.** The numbers were measured on the real screenshot, inside the Brilliant window.

```swift
let lesson: [TextLine] = [
  line("How can we leverage AI?", 714, 285, 234, 20),
  line("View Cube", 1020, 303, 83, 14),
  line("LLMs are the future!", 1031, 339, 188, 15),
  line("Just ask ChatGPT", 827, 466, 162, 16),
  line("Intro to Language Models", 679, 602, 473, 36),
  line("Lately, it seems like generative AI models like ChatGPT and Midjourney", 677, 677, 632, 18),
  line("are everywhere.", 677, 708, 139, 18),
  line("Understanding what's happening “under the hood” of generative AI", 677, 765, 600, 19),
  line("models will be key to navigating the digital world.", 677, 796, 435, 18),
  line("This course will focus first on language models, then dive into image", 676, 854, 606, 18),
  line("models.", 677, 885, 68, 14),
  line("Continue", 959, 1034, 83, 14),
]
@Test func joinsWrappedLinesOnly() {
  let p = groupParagraphs(lesson)
  #expect(p.count == 9)
  #expect(p.contains { $0.text.hasSuffix("Midjourney are everywhere.") && $0.lineCount == 2 })
  #expect(p.contains { $0.text.hasSuffix("then dive into image models.") })
  #expect(p.contains { $0.text == "Intro to Language Models" && $0.lineCount == 1 })
}
// OCR boxes are taller than the ink. Grow each box around its center.
@Test(arguments: [1.2, 1.35, 1.5]) func toleratesTallerBoxes(_ k: Double) {
  #expect(groupParagraphs(lesson.map { grown($0, by: k) }).count == 9)
}
@Test func joinsHyphenatedWord() // "under-" + "standing" gives "understanding"
@Test func inputOrderDoesNotMatter() // reversed input gives the same result
@Test func emptyInputGivesNothing()
```

- [ ] **Step 3:** Run `swift test`. Expected: it fails to compile because `groupParagraphs` is missing.
- [ ] **Step 4: Implement.** Sort by top, then left. A line joins the last line of a paragraph when all three hold, with `h` the larger of the two heights:
  - taller height / shorter height is at most 1.35
  - vertical gap is between `-0.3h` and `0.9h`
  - left edges differ by at most `0.4h`, or centers differ by at most `0.4h`

  `isCentered` is true for a joined paragraph whose centers match and left edges do not. A single line is centered when no other line shares its left edge within `0.4h`. Hyphens join only when the next line starts in lowercase.
- [ ] **Step 5:** Run `swift test`. Expected: all pass.
- [ ] **Step 6:** Commit: `feat: join lines into paragraphs`

### Task 2: What to leave in English

**Files:** Create `Sources/LegendaCore/TextFilter.swift`. Test: `Tests/LegendaCoreTests/TextFilterTests.swift`

**Interfaces — Produces:** `public func shouldTranslate(_ text: String) -> Bool` and `public let minimumConfidence: Float = 0.5`

- [ ] **Step 1: Write the failing tests.**

```swift
@Test(arguments: ["Continue", "LLMs are the future!", "True", "Is x = 3 a solution?",
                  "The probability is 33% for each word.", "Why?",
                  "Choose the word(s)", "Select word(s)", "The function print(x) shows a value."])
func translates(_ s: String) { #expect(shouldTranslate(s)) }

@Test(arguments: ["", " ", "A", "x", "42", "33%", "3.5", "x = 3", "2x + 5 = 11", "P(A|B)",
                  "print(x)", "for i in range(10):", "def add(a, b):",
                  "model = train(data)", "→", "0"])
func leavesAlone(_ s: String) { #expect(!shouldTranslate(s)) }
```

- [ ] **Step 2:** Run `swift test --filter TextFilterTests`. Expected: it fails to compile.
- [ ] **Step 3: Implement.** Leave text alone when it has no word of two or more letters, matches a code shape (`name(` with no space, unless it is a plural like `word(s)` or the text has three or more words outside the parentheses; or a line ending in `:` that starts with `def`, `for`, `if`, `while` or `class` in lowercase), or has a math operator and no word of three or more letters.
- [ ] **Step 4:** Run the filter again. Expected: all pass.
- [ ] **Step 5:** Commit: `feat: leave formulas and code in English`

### Task 3: Notice when text has settled

**Files:** Create `Sources/LegendaCore/ChangeDetector.swift`. Test: `Tests/LegendaCoreTests/ChangeDetectorTests.swift`

**Interfaces — Produces:**
```swift
public struct ChangeDetector: Sendable {
  public init(tileCount: Int, settle: TimeInterval = 0.25)
  public private(set) var moving: Set<Int>
  public mutating func ingest(_ hashes: [UInt64], at time: TimeInterval) -> Set<Int>  // tiles that just settled
  public mutating func tick(at time: TimeInterval) -> Set<Int>  // same, when no new frame arrives
  public private(set) var unread: Set<Int>  // changed since last read
  public mutating func noteRead(settled: Set<Int>, tilesWithText: Set<Int>, frameTime: TimeInterval)
}
```

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func firstFrameSettlesAfterQuarterSecond()   // nothing at 0.24 s, every tile at 0.25 s
@Test func settlesOnTickWithoutNewFrame()          // SCStream sends no frame when nothing changes
@Test func movingTileDoesNotDelayOthers()          // tile 0 changes every 0.1 s; tile 1 still settles
@Test func changeRestartsTheWait()                 // a change at 0.2 s settles at 0.45 s
@Test func textlessTileGoesQuiet()                 // after 3 textless reads in a row, a change is no longer reported at 0.25 s
@Test func quietTileIsStillReadAfterOneSecond()    // answer feedback can appear where the mascot was
@Test func newScreenWakesQuietTiles()              // when 15% or more of tiles change in one frame
```

- [ ] **Step 2:** Run `swift test --filter ChangeDetectorTests`. Expected: it fails to compile.
- [ ] **Step 3: Implement.** Quiet tiles stop Brilliant's animated mascot from causing constant re-reading. A quiet tile waits 1.0 s without change instead of 0.25 s. It wakes when it is read with text or a new screen arrives. Only tiles in `settled` count toward the 3 reads.
- [ ] **Step 4:** Run again. Expected: all pass.
- [ ] **Step 5:** Commit: `feat: detect settled areas`

### Task 4: Keep translations on the right screen

**Files:** Create `Sources/LegendaCore/LessonState.swift`. Test: `Tests/LegendaCoreTests/LessonStateTests.swift`

**Interfaces — Consumes:** `Paragraph`. **Produces:**
```swift
public struct Block: Identifiable, Equatable, Sendable { public let id: Int; public var paragraph: Paragraph; public var portuguese: String? }
public struct LessonState: Sendable {
  public init()
  public private(set) var blocks: [Block]
  public mutating func apply(_ paragraphs: [Paragraph]) -> [Block]  // new blocks that need translating
  @discardableResult public mutating func setPortuguese(_ text: String, for id: Int) -> Bool  // false when the block is gone
}
```

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func lateResultIsRejected() {
  var s = LessonState()
  let old = s.apply([para("Continue learning", y: 100)])[0]
  _ = s.apply([para("A new screen", y: 100)])
  #expect(!s.setPortuguese("Continue aprendendo", for: old.id))
  #expect(s.blocks.allSatisfy { $0.portuguese == nil })
}
@Test func unchangedTextIsNotTranslatedAgain()     // the second apply returns [] and keeps the Portuguese
@Test func movedTextKeepsTranslationAndNewBox()    // scrolled by 80 points: same id, new box
@Test func repeatedTextKeepsSeparateBlocks()       // two "True" at y 100 and 200: two ids, matched by nearest box
@Test func idsAreNeverReused()
```

- [ ] **Step 2:** Run `swift test --filter LessonStateTests`. Expected: it fails to compile.
- [ ] **Step 3: Implement.** Match old and new blocks by identical text, then by nearest box.
- [ ] **Step 4:** Run again. Expected: all pass.
- [ ] **Step 5:** Commit: `feat: reject late translations`

### Task 5: Fit Portuguese into the space

**Files:** Create `Sources/LegendaCore/TextLayout.swift`. Test: `Tests/LegendaCoreTests/TextLayoutTests.swift`

**Interfaces — Consumes:** `Paragraph`. **Produces:**
```swift
public struct RGB: Hashable, Sendable { public var r, g, b: UInt8 }
public struct Fit: Equatable, Sendable { public var size: CGSize; public var fontScale: CGFloat; public var lineSpacing: CGFloat }
public func chooseFit(original: CGSize, available: CGSize,
  measure: (_ width: CGFloat, _ fontScale: CGFloat, _ lineSpacing: CGFloat) -> CGFloat) -> Fit?
public func availableBox(for p: Paragraph, obstacles: [CGRect], window: CGRect,
  isBackground: (CGPoint) -> Bool) -> CGRect
public func colors(in pixels: [RGB]) -> (background: RGB, ink: RGB)
```

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func triesOptionsInOrder()
// (scale, spacing): (1, 1) in the original size, then in the available size:
// (1, 1), (1, 0.9), (0.95, 0.9), (0.9, 0.9), (0.85, 0.9). The first that fits wins.
@Test func returnsNilBelow85Percent()
@Test func paragraphGrowsOnlyDown()             // lineCount > 1; stops 4 points above the next box
@Test func singleLineGrowsSideways()            // left-aligned grows right; centered grows both ways equally
@Test func buttonTextStaysInsideButton()        // background ends at x 780 and 1220; the box never crosses
@Test func readsWhiteOnDarkButton()             // background (56,56,56), ink (255,255,255)
@Test func readsBlackOnGrayCard()               // background (242,242,242), ink (0,0,0)
```

- [ ] **Step 2:** Run `swift test --filter TextLayoutTests`. Expected: it fails to compile.
- [ ] **Step 3: Implement.** Grow in 2-point steps and stop at the first probe line that touches a non-background pixel, an obstacle or the window edge. `Fit.size` is the chosen width and the measured height. Background is the most common color. Ink is the color farthest from it that covers at least 1% of the pixels; if there is none, use black on light and white on dark.
- [ ] **Step 4:** Run again. Expected: all pass.
- [ ] **Step 5:** Commit: `feat: fit translated text`

### Task 6: Window position and coverage

**Files:** Create `Sources/LegendaCore/WindowGeometry.swift`. Test: `Tests/LegendaCoreTests/WindowGeometryTests.swift`

**Interfaces — Produces:**
```swift
public func appKitFrame(fromTopLeft frame: CGRect, primaryScreenHeight: CGFloat) -> CGRect
public func windowBox(fromNormalized box: CGRect, windowSize: CGSize) -> CGRect  // Vision box: 0 to 1, origin bottom-left
public func isCovered(_ target: CGRect, by windowsAbove: [CGRect]) -> Bool       // any one window overlaps more than 2% of the target
```

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func flipsVerticalOrigin()        // (100, 50, 800, 600) on a 1000-point screen gives y = 350
@Test func handlesDisplayAboveMain()    // top-left y = -900 gives a frame above the main screen
@Test func boxIgnoresPixelScale()       // depends only on window points, so 1x and 2x captures agree
@Test func coveredByOverlappingWindow()
@Test func notCoveredByTouchingEdge()
```

- [ ] **Step 2:** Run `swift test --filter WindowGeometryTests`. Expected: it fails to compile.
- [ ] **Step 3: Implement** the three functions.
- [ ] **Step 4:** Run `swift test`. Expected: every core test passes.
- [ ] **Step 5:** Commit: `feat: window geometry`

### Task 6b: Place the Portuguese

Added after the review of Tasks 1 to 6, so that less of the drawing logic waits for a Mac. That review also added `ReadMerger.swift` (`TileGrid`, `mergeRead`) and changed several rules; the code and its tests are the reference.

**Files:** Create `Sources/LegendaCore/Placement.swift`. Test: `Tests/LegendaCoreTests/PlacementTests.swift`

**Interfaces — Consumes:** `Block`, `Fit`, `RGB`, `TileGrid`, `availableBox`, `chooseFit`. **Produces:**
```swift
public struct Placement: Equatable, Sendable { public var block: Block; public var fit: Fit; public var textBox: CGRect; public var patches: [CGRect]; public var isCentered: Bool }
public func placeBlocks(_ blocks: [Block], otherText: [CGRect], window: CGRect,
  isBackground: (Block, CGPoint) -> Bool,
  measure: (_ text: String, _ block: Block, _ width: CGFloat, _ fontScale: CGFloat, _ lineSpacing: CGFloat) -> CGSize) -> [Placement]
public func visible(_ placements: [Placement], unread: Set<Int>, grid: TileGrid) -> [Placement]
```

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func skipsBlocksWithoutPortuguese()
@Test func skipsBlocksThatDoNotFit()
@Test func wordWiderThanTheSpaceDoesNotFit()      // measure returns a width larger than the one offered
@Test func patchCoversTheEnglish()                // text 200x18 over English 200x20 gives a patch 20 high
@Test func patchCoversOnlyWhatIsDrawn()           // not the whole available width
@Test func neighboursDoNotGrowIntoEachOther()     // two centered labels with 60 points between them
@Test func untranslatedTextIsAnObstacle()         // otherText holds formulas and answers left in English
@Test func hidesPlacementsOverUnreadTiles()
@Test func listItemIsNeverCentered()
```

- [ ] **Step 2:** Run `swift test --filter PlacementTests`. Expected: it fails to compile.
- [ ] **Step 3: Implement.** Place blocks from top to bottom, then left to right. Obstacles are `otherText`, the patches already placed and the original boxes of the blocks still to come. `patches` holds two rectangles, never joined: the English box extended over its own ink by up to 3 points, and `textBox`. `isCentered` is true when the available box grew on both sides by the same amount, or when the paragraph has several lines, is centered and is not a list item.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit: `feat: place translated text`

---

## Part B: a Mac is required

Needs macOS 26 and Xcode 26. GitHub's `macos-26` machine can compile and run the tests. Only the user's Mac can run Task 11.

### Task 7: App, permission and languages

**Files:** Modify `Package.swift`. Create `LegendaApp.swift`, `Readiness.swift`, `SetupView.swift`, `Resources/Info.plist`, `scripts/make-app.sh`, `.github/workflows/mac.yml`. Test: `Tests/LegendaTests/ReadinessTests.swift`

**Interfaces — Produces:**
```swift
enum LanguageState { case installed, downloadable, unsupported }
enum Readiness: Equatable { case needsScreenPermission, needsLanguages, languagesUnsupported, waitingForBrilliant, ready
  static func evaluate(hasPermission: Bool, languages: LanguageState, brilliantOpen: Bool) -> Readiness
  var message: String { get } }
func appleLanguageState() async -> LanguageState
```

- [ ] **Step 1: Write the failing tests** for the order above (permission is checked first) and this exact copy:

| State | Message |
|---|---|
| `needsScreenPermission` | Para traduzir, a Legenda precisa ver a janela do Brilliant. Permita a gravação de tela nos Ajustes do Sistema. |
| `needsLanguages` | Baixe os idiomas inglês e português da Apple para começar. |
| `languagesUnsupported` | Este Mac não oferece a tradução de inglês para português da Apple. |
| `waitingForBrilliant` | Abra o Brilliant para começar. |
| `ready` | Traduzindo para o português. |

- [ ] **Step 2:** Run `swift test --filter ReadinessTests`. Expected: it fails to compile.
- [ ] **Step 3: Implement.** Menu bar app (`LSUIElement`) with "Traduzir" on/off, the current message and "Sair". `SetupView` is a small white window with one blue button per missing step. Check permission with `CGPreflightScreenCaptureAccess`. Download languages through SwiftUI's `.translationTask` and `prepareTranslation()`, because Apple's documentation sends downloads through that route.
- [ ] **Step 4:** Write `make-app.sh`: build for release, assemble `dist/Legenda.app` with bundle ID `app.legenda.mac`, and sign with the identity in `LEGENDA_SIGN_ID`. If that is unset, sign ad hoc and warn that macOS may ask for permission again after each build.
- [ ] **Step 5:** Write the workflow: `runs-on: macos-26`, then `swift test` and `scripts/make-app.sh`, on push.
- [ ] **Step 6:** Run `swift test && scripts/make-app.sh && codesign --verify dist/Legenda.app`. Expected: tests pass and there is no signing error.
- [ ] **Step 7:** Commit: `feat: app shell and setup`

### Task 8: See and read the Brilliant window

**Files:** Create `BrilliantWindow.swift`, `WindowCapture.swift`, `TextReader.swift`. Test: `Tests/LegendaTests/TextReaderTests.swift`. Copy `docs/superpowers/plans/assets/brilliant-intro.png` to `Tests/LegendaTests/Fixtures/`.

**Interfaces — Consumes:** `TextLine`, `groupParagraphs`, `windowBox`, `isCovered`. **Produces:**
```swift
struct WindowSnapshot: Equatable, Sendable { let id: CGWindowID; let frame: CGRect; let isVisible: Bool }
@MainActor final class BrilliantWindow { func current() -> WindowSnapshot? }
struct Frame: @unchecked Sendable { let image: CGImage; let windowSize: CGSize; let tileHashes: [UInt64]; let time: TimeInterval }
// Frame.time and ChangeDetector.tick use the same clock
actor WindowCapture { func frames(of window: CGWindowID) async throws -> AsyncStream<Frame>; func stop() async }
struct TextReader: Sendable { func read(_ image: CGImage, windowSize: CGSize) async throws -> [TextLine] }
```

- [ ] **Step 1: Write the failing test** on the real screenshot.

```swift
@Test func readsTheLesson() async throws {
  let p = groupParagraphs(try await TextReader().read(fixture("brilliant-intro"), windowSize: CGSize(width: 1000, height: 567.5)))
  #expect(p.contains { $0.text == "Intro to Language Models" })
  #expect(p.contains { $0.text.hasSuffix("are everywhere.") && $0.lineCount == 2 })
  let button = try #require(p.first { $0.text == "Continue" })
  #expect(abs(button.box.midX - 500) < 4 && abs(button.box.midY - 520.5) < 4)
}
```

- [ ] **Step 2:** Run `swift test --filter TextReaderTests`. Expected: it fails to compile.
- [ ] **Step 3: Implement `TextReader`** with `RecognizeTextRequest`: accurate level, language `en-US`, automatic detection off. Drop lines under `minimumConfidence`.
- [ ] **Step 4: Implement `BrilliantWindow`:** the largest on-screen, layer-0 window whose owner is named "Brilliant", from `CGWindowListCopyWindowInfo`. `isVisible` is false when `isCovered` is true for windows above it, ignoring Legenda's own. Use `NSScreen.screens[0]` for the primary screen's height.
- [ ] **Step 5: Implement `WindowCapture`:** `SCContentFilter(desktopIndependentWindow:)`, at most 10 frames per second, no cursor, no shadow, native scale, 16 by 12 tiles. Restart when the window's size or display changes.
- [ ] **Step 6:** Run the test again. Expected: pass. Then print Vision's boxes for the fixture and for two made-up images, a bulleted list and a code block, and record in the report how their heights and edges differ from the numbers in Task 1 and whether bullet marks are read.
- [ ] **Step 7:** Commit: `feat: capture and read Brilliant`

### Task 9: Translate with Apple

**Files:** Create `AppleTranslator.swift`. Test: extend `ReadinessTests.swift`

**Interfaces — Consumes:** `Block`. **Produces:**
```swift
protocol Translating: Sendable { func translate(_ blocks: [Block]) async throws -> [Int: String] }  // keyed by Block.id
actor AppleTranslator: Translating { init() }
```

- [ ] **Step 1: Write the test** `translatesABatchById`, which runs only when `appleLanguageState()` is `.installed`: two blocks in, the same two IDs out, neither text empty, and "Continue" does not come back as "Continue".
- [ ] **Step 2:** Run `swift test`. Expected: it fails to compile.
- [ ] **Step 3: Implement** with `TranslationSession(installedSource:target:)`. On macOS 26.4 or newer, pass `preferredStrategy: .lowLatency`. Set `clientIdentifier` to the block ID, because Apple does not document the order of responses.
- [ ] **Step 4:** Run again. Expected: pass, or reported as skipped where languages are not installed.
- [ ] **Step 5:** Commit: `feat: instant Apple translation`

### Task 10: Draw over the lesson

**Files:** Create `Overlay.swift`, `Coordinator.swift`, `ProofLog.swift`. Modify `LegendaApp.swift`. Test: `Tests/LegendaTests/CoordinatorTests.swift`

**Interfaces — Consumes:** everything above. **Produces:**
```swift
struct PlacedText: Equatable { let placement: Placement; let background: RGB; let ink: RGB }
@MainActor protocol OverlayShowing { func show(_ texts: [PlacedText], over window: WindowSnapshot); func hide() }
@MainActor final class Coordinator { init(translator: any Translating, overlay: any OverlayShowing); func start(); func stop()
  func tilesChanged(unread: Set<Int>, moving: Set<Int>)      // called for every frame; hides at once
  func handle(lines: [TextLine], frame: Frame, unread: Set<Int>, moving: Set<Int>) async
  func windowChanged(_ window: WindowSnapshot?) }
```

- [ ] **Step 1: Write the failing tests** with a fake translator and overlay:

```swift
@Test func lateTranslationIsNeverShown()       // screen A is slow, B arrives, then A returns: A's text is not shown
@Test func hidesAsSoonAsTilesChange()          // before the new text is read
@Test func hidesWhenWindowMovesOrIsCovered()
@Test func redrawsWhenWindowStopsMoving()      // without a new read
@Test func slowTranslationDoesNotBlockNextRead()
@Test func survivingBlockKeepsItsRequest()     // a second read does not cancel or repeat it
@Test func failedTranslationIsTriedAgain()     // English stays meanwhile; retried on the next read, at most 3 times
@Test func newTextDoesNotJoinALineHeldByAnAnimation()
@Test func formulasAreNotSentToTranslator()    // and they are passed to placeBlocks as otherText
```

- [ ] **Step 2:** Run `swift test --filter CoordinatorTests`. Expected: it fails to compile.
- [ ] **Step 3: Implement the coordinator.** `mergeRead` runs before `ChangeDetector.noteRead`. A freshly read line never joins a line that is kept only because it touches a moving tile: group those two sets separately. `handle` runs `mergeRead`, `groupParagraphs`, `shouldTranslate`, `LessonState.apply`, then translates. After any wait it uses the newest frame, window and unread tiles. A background pixel is one within 10 per channel of the block's background; points outside the image are not background.
- [ ] **Step 4: Implement the overlay:** a borderless, non-activating panel that ignores mouse events, joins full-screen spaces and matches Brilliant's frame. Each text fills both of its `patches`, then draws the Portuguese in the system font, laid out at `fit.size.width`, scaled so its line height matches the English. Line spacing 1 is the English pitch: `(box.height - lineHeight) / (lineCount - 1)`. Fade in 180 ms.
- [ ] **Step 4b: Implement `ProofLog`:** append `settle_to_draw_ms,block_count,unfitted_count` to `~/Library/Logs/Legenda/proof.csv`.
- [ ] **Step 5:** Run `swift test && scripts/make-app.sh`. Expected: all pass.
- [ ] **Step 6:** Commit: `feat: live Portuguese overlay`

### Task 11: The proof, on the user's Mac

**Files:** Create `docs/proof-results.md`

- [ ] **Step 1:** Open `dist/Legenda.app`, allow screen recording, download the languages, open Brilliant.
- [ ] **Step 2:** Go through 20 lesson screens, including one drag exercise, one scroll, one multiple-choice question and one animation.
- [ ] **Step 3:** Record each check:

| Check | Pass |
|---|---|
| Median time from settled to Portuguese | 0.7 s or less |
| 90th percentile | 1.2 s or less |
| Screens where Portuguese covers a control or an answer | 2 or fewer of 20 |
| Clicks, drags and scrolls blocked | 0 |
| Old Portuguese on a new screen | 0 |
| Portuguese left over another app, or after moving the window to another display | 0 |
| Visible flicker while idle for 60 s | none |

- [ ] **Step 4:** Write the results, then decide with the user: continue to Stage 2, fix and repeat, or stop.
- [ ] **Step 5:** Commit: `docs: proof results`
