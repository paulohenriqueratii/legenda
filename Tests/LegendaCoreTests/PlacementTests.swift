import Foundation
import LegendaCore
import Testing

private let window = CGRect(x: 0, y: 0, width: 1000, height: 600)

private func para(_ box: CGRect, text: String = "Continue", lines: Int = 1, centered: Bool = false) -> Paragraph {
    Paragraph(text: text, box: box, lineHeight: box.height / CGFloat(lines),
              lineCount: lines, isCentered: centered)
}

/// Blocks as the lesson keeps them, numbered from 1. No Portuguese means not translated yet.
private func blocks(_ items: [(paragraph: Paragraph, portuguese: String?)]) -> [Block] {
    var state = LessonState()
    let new = state.apply(items.map(\.paragraph))
    for (block, item) in zip(new, items) {
        if let portuguese = item.portuguese { state.setPortuguese(portuguese, for: block.id) }
    }
    return state.blocks
}

/// Places one translated paragraph whose Portuguese always takes `size`.
private func place(_ paragraph: Paragraph, taking size: CGSize, otherText: [CGRect] = [],
                   window: CGRect = window, isBackground: (CGPoint) -> Bool = { _ in true }) -> Placement? {
    placeBlocks(blocks([(paragraph, "Continuar")]), otherText: otherText, window: window,
                isBackground: { isBackground($1) }, measure: { _, _, _, _, _ in size }).first
}

/// One line of text: it fits only where it has its whole width.
private func oneLine(_ natural: CGFloat, in width: CGFloat) -> CGSize {
    natural <= width ? CGSize(width: natural, height: 20) : CGSize(width: width, height: 40)
}

// MARK: - Which blocks are placed

@Test private func skipsBlocksWithoutPortuguese() {
    let items = blocks([
        (para(CGRect(x: 100, y: 100, width: 200, height: 20)), nil),
        (para(CGRect(x: 100, y: 200, width: 200, height: 20)), ""),
        (para(CGRect(x: 100, y: 300, width: 200, height: 20)), "Continuar"),
    ])
    let placed = placeBlocks(items, otherText: [], window: window, isBackground: { _, _ in true },
                             measure: { _, _, _, _, _ in CGSize(width: 90, height: 20) })
    #expect(placed.map(\.block) == [items[2]])
}

@Test private func skipsBlocksThatDoNotFit() {
    let box = CGRect(x: 100, y: 100, width: 200, height: 20)
    #expect(place(para(box), taking: CGSize(width: 200, height: 20.5)) != nil)
    #expect(place(para(box), taking: CGSize(width: 200, height: 21)) == nil)
}

@Test private func wordWiderThanTheSpaceDoesNotFit() {
    let button = CGRect(x: 100, y: 100, width: 200, height: 20)
    func placed(_ width: CGFloat) -> Placement? {
        place(para(button), taking: CGSize(width: width, height: 20), isBackground: { _ in false })
    }
    #expect(placed(201) == nil)
    // Half a point too wide is allowed, but nothing is drawn outside the space.
    #expect(placed(200.5)?.textBox == button)
}

@Test private func wideWordTakesTheWiderSpace() {
    // 100 points of room on the right only.
    let box = CGRect(x: 0, y: 100, width: 200, height: 20)
    let placed = place(para(box), taking: CGSize(width: 250, height: 20),
                       window: CGRect(x: 0, y: 0, width: 300, height: 600))
    #expect(placed?.fit.size == CGSize(width: 300, height: 20))
    #expect(placed?.textBox == CGRect(x: 0, y: 100, width: 250, height: 20))
}

@Test private func skipsAParagraphWithAnAnswerInsideItsBox() {
    // A short first line leaves room for a formula beside it, inside the paragraph's box.
    let paragraph = para(CGRect(x: 100, y: 100, width: 300, height: 50), lines: 2)
    let size = CGSize(width: 300, height: 50)
    #expect(place(paragraph, taking: size, otherText: [CGRect(x: 250, y: 100, width: 80, height: 20)]) == nil)
    // The boxes of neighbouring lines overlap a little.
    #expect(place(paragraph, taking: size, otherText: [CGRect(x: 100, y: 145, width: 80, height: 20)]) != nil)
}

// MARK: - Where a block is drawn

@Test private func patchCoversTheEnglish() {
    let english = CGRect(x: 100, y: 100, width: 200, height: 20)
    let placed = place(para(english), taking: CGSize(width: 200, height: 18))
    #expect(placed?.textBox == CGRect(x: 100, y: 101, width: 200, height: 18))
    #expect(placed?.patch == english)
}

@Test private func patchCoversOnlyWhatIsDrawn() {
    // The line can grow right to the window's edge, but the text needs only 260 points.
    let placed = placeBlocks(
        blocks([(para(CGRect(x: 100, y: 100, width: 200, height: 20)), "Continuar")]),
        otherText: [], window: window, isBackground: { _, _ in true },
        measure: { _, _, width, _, _ in oneLine(260, in: width) })
    #expect(placed.map(\.patch) == [CGRect(x: 100, y: 100, width: 260, height: 20)])
    #expect(placed.map(\.isCentered) == [false])
}

@Test private func paragraphKeepsItsTopAndGrowsDown() {
    let box = CGRect(x: 100, y: 100, width: 200, height: 50)
    let left = place(para(box, lines: 2), taking: CGSize(width: 160, height: 75))
    #expect(left?.textBox == CGRect(x: 100, y: 100, width: 160, height: 75))
    #expect(left?.patch == CGRect(x: 100, y: 100, width: 200, height: 75))
    #expect(left?.isCentered == false)

    let centered = place(para(box, lines: 2, centered: true), taking: CGSize(width: 160, height: 40))
    #expect(centered?.textBox == CGRect(x: 120, y: 100, width: 160, height: 40))
    #expect(centered?.isCentered == true)
}

@Test private func lineWithEqualRoomIsCentered() {
    let box = CGRect(x: 400, y: 100, width: 200, height: 20)
    let wide = place(para(box), taking: CGSize(width: 300, height: 20))
    // It does not fit over the English, so it gets the whole window.
    #expect(wide?.fit.size == CGSize(width: 1000, height: 20))
    #expect(wide?.textBox == CGRect(x: 350, y: 100, width: 300, height: 20))
    #expect(wide?.isCentered == true)

    let narrow = place(para(box), taking: CGSize(width: 100, height: 20))
    #expect(narrow?.textBox == CGRect(x: 450, y: 100, width: 100, height: 20))
    #expect(narrow?.patch == box)
}

@Test private func listItemIsNeverCentered() {
    // 100 points of room on both sides: to the window's edge and to an answer.
    let line = para(CGRect(x: 100, y: 100, width: 200, height: 20), text: "1. Continue")
    let answer = CGRect(x: 404, y: 100, width: 40, height: 20)
    let placed = place(line, taking: CGSize(width: 280, height: 20), otherText: [answer])
    #expect(placed?.isCentered == false)
    #expect(placed?.fit.size.width == 300)
    #expect(placed?.textBox == CGRect(x: 100, y: 100, width: 280, height: 20))
    // The room on the left is of no use to it.
    #expect(place(line, taking: CGSize(width: 350, height: 20), otherText: [answer]) == nil)

    let wrapped = para(CGRect(x: 100, y: 100, width: 200, height: 50), text: "• Continue", lines: 2, centered: true)
    let item = place(wrapped, taking: CGSize(width: 160, height: 50))
    #expect(item?.isCentered == false)
    #expect(item?.textBox.minX == 100)
}

@Test private func textStaysInsideTheWindow() {
    // The reader's box reaches 4 points outside the window on the left.
    let placed = place(para(CGRect(x: -4, y: 100, width: 204, height: 20)), taking: CGSize(width: 190, height: 20))
    #expect(placed?.textBox == CGRect(x: 0, y: 100, width: 190, height: 20))
    #expect(placed?.patch == CGRect(x: -4, y: 100, width: 204, height: 20))
}

@Test private func measuresThePortugueseOfEachBlock() {
    let items = blocks([
        (para(CGRect(x: 100, y: 100, width: 200, height: 20)), "Um"),
        (para(CGRect(x: 100, y: 200, width: 200, height: 20)), "Dois"),
    ])
    var measured: [String] = []
    _ = placeBlocks(items, otherText: [], window: window, isBackground: { _, _ in true }) { text, block, _, _, _ in
        measured.append("\(block.id) \(text)")
        return CGSize(width: 90, height: 20)
    }
    #expect(measured == ["1 Um", "2 Dois"])
}

// MARK: - Around other text

@Test private func neighboursDoNotGrowIntoEachOther() {
    // Two labels, each with about 56 points of room on both sides.
    let items = blocks([
        (para(CGRect(x: 56, y: 100, width: 100, height: 20), centered: true), "Primeiro"),
        (para(CGRect(x: 216, y: 100, width: 100, height: 20), centered: true), "Segundo"),
    ])
    func placed(_ first: CGFloat, _ second: CGFloat) -> [Placement] {
        placeBlocks(items, otherText: [], window: CGRect(x: 0, y: 0, width: 372, height: 600),
                    isBackground: { _, _ in true },
                    measure: { text, _, width, _, _ in oneLine(text == "Primeiro" ? first : second, in: width) })
    }
    // The second label has only the room that the first one left.
    #expect(placed(200, 150).map(\.patch) == [
        CGRect(x: 6, y: 100, width: 200, height: 20),
        CGRect(x: 216, y: 100, width: 150, height: 20),
    ])
    #expect(placed(200, 200).map(\.block.id) == [1])
    #expect(placed(213, 150).map(\.block.id) == [2])
}

@Test private func untranslatedTextIsAnObstacle() {
    // An answer 50 points to the right of the line.
    let line = para(CGRect(x: 0, y: 100, width: 200, height: 20))
    let answer = CGRect(x: 250, y: 100, width: 40, height: 20)
    #expect(place(line, taking: CGSize(width: 246, height: 20), otherText: [answer])?.patch.maxX == 246)
    #expect(place(line, taking: CGSize(width: 247, height: 20), otherText: [answer]) == nil)
}

@Test(arguments: [nil, "Longo"]) private func englishLeftInPlaceIsAnObstacle(portuguese: String?) {
    // The upper block starts 5 points higher, so it is placed first. It stays in English,
    // because it is not translated yet or because its Portuguese does not fit.
    let english = para(CGRect(x: 250, y: 95, width: 100, height: 20))
    let line = para(CGRect(x: 0, y: 100, width: 200, height: 20))
    func placed(_ natural: CGFloat) -> [Int] {
        placeBlocks(blocks([(english, portuguese), (line, "Curto")]), otherText: [], window: window,
                    isBackground: { _, _ in true },
                    measure: { text, _, width, _, _ in oneLine(text == "Longo" ? 5000 : natural, in: width) })
            .map(\.block.id)
    }
    #expect(placed(246) == [2])
    #expect(placed(247) == [])
}

@Test private func laterEnglishIsAnObstacle() {
    // The paragraph is placed first and must leave room for a text below it that has no Portuguese.
    let items = blocks([
        (para(CGRect(x: 100, y: 100, width: 200, height: 50), lines: 2), "Continuar"),
        (para(CGRect(x: 100, y: 180, width: 200, height: 20)), nil),
    ])
    func placed(_ height: CGFloat) -> [Int] {
        placeBlocks(items, otherText: [], window: window, isBackground: { _, _ in true },
                    measure: { _, _, _, _, _ in CGSize(width: 200, height: height) }).map(\.block.id)
    }
    #expect(placed(76) == [1])
    #expect(placed(77) == [])
}

@Test private func placesFromTopToBottomThenLeftToRight() {
    let items = blocks([
        (para(CGRect(x: 100, y: 300, width: 200, height: 20)), "Um"),
        (para(CGRect(x: 600, y: 100, width: 200, height: 20)), "Dois"),
        (para(CGRect(x: 100, y: 100, width: 200, height: 20)), "Três"),
    ])
    let placed = placeBlocks(items, otherText: [], window: window, isBackground: { _, _ in true },
                             measure: { _, _, _, _, _ in CGSize(width: 90, height: 20) })
    #expect(placed.map(\.block.id) == [3, 2, 1])
}

@Test private func backgroundIsCheckedForEachBlock() {
    // The first text is on another color, so it has no room to grow.
    let items = blocks([
        (para(CGRect(x: 100, y: 100, width: 200, height: 20)), "Um"),
        (para(CGRect(x: 100, y: 200, width: 200, height: 20)), "Dois"),
    ])
    let placed = placeBlocks(items, otherText: [], window: window, isBackground: { block, _ in block.id == 2 },
                             measure: { _, _, width, _, _ in oneLine(260, in: width) })
    #expect(placed.map(\.block.id) == [2])
}

// MARK: - English outside a tight box

private let tight = CGRect(x: 100, y: 100, width: 200, height: 20)

@Test private func patchCoversInkAroundATightBox() throws {
    // The reader's box is 1 point too tight on each side.
    let ink = tight.insetBy(dx: -1, dy: -1)
    let placed = try #require(place(para(tight), taking: tight.size, isBackground: { !ink.contains($0) }))
    #expect(placed.patch.contains(ink))
    #expect(ink.insetBy(dx: -0.5, dy: -0.5).contains(placed.patch))
    #expect(placed.textBox == tight)
}

@Test private func clearSurroundingsAddNothingToThePatch() {
    // A button's edge 2 points from the English, with background between them.
    let inside = tight.insetBy(dx: -2, dy: -2)
    let placed = place(para(tight), taking: CGSize(width: 180, height: 18), isBackground: { inside.contains($0) })
    #expect(placed?.patch == tight)
}

@Test private func sideThatIsNotClearWithinThreePointsStays() {
    // The ink goes 1 point past the bottom, and further past the right side.
    func patch(inkTo edge: CGFloat) -> CGRect? {
        let ink = CGRect(x: 100, y: 100, width: edge - 100, height: 21)
        return place(para(tight), taking: tight.size, isBackground: { !ink.contains($0) })?.patch
    }
    #expect(patch(inkTo: 303) == CGRect(x: 100, y: 100, width: 203, height: 21))
    #expect(patch(inkTo: 303.5) == CGRect(x: 100, y: 100, width: 200, height: 21))
}

@Test private func inkIsLookedForOnlyInsideTheWindow() {
    // 1 point from the window's top and left edges, with ink on every point.
    var outside = 0
    let corner = CGRect(x: 1, y: 1, width: 200, height: 20)
    let placed = place(para(corner), taking: corner.size, isBackground: { point in
        if !window.contains(point) { outside += 1 }
        return false
    })
    #expect(placed?.patch == corner)
    #expect(outside == 0)
}

// MARK: - Unread tiles

@Test private func hidesPlacementsOverUnreadTiles() throws {
    // Tiles of 100 x 60 points. The English is in tile 11, and the Portuguese reaches tile 12.
    let grid = TileGrid(columns: 10, rows: 10, window: window.size)
    let placement = try #require(place(para(CGRect(x: 110, y: 70, width: 80, height: 20)),
                                       taking: CGSize(width: 150, height: 20)))
    #expect(placement.patch == CGRect(x: 110, y: 70, width: 150, height: 20))
    #expect(visible([placement], unread: [], grid: grid) == [placement])
    #expect(visible([placement], unread: [10, 13, 21], grid: grid) == [placement])
    #expect(visible([placement], unread: [11], grid: grid) == [])
    #expect(visible([placement], unread: [12], grid: grid) == [])
}
