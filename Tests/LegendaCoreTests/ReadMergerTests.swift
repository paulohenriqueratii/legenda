#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import LegendaCore
import Testing

/// Tiles of 100 x 50 points. Tile 0 is at the top left and tile 10 is below it.
private let grid = TileGrid(columns: 10, rows: 10, window: CGSize(width: 1000, height: 500))

/// By default, 80 x 20 points inside the first tile of a row.
private func line(_ text: String, x: CGFloat = 10, y: CGFloat, width: CGFloat = 80, height: CGFloat = 20) -> TextLine {
    TextLine(text: text, box: CGRect(x: x, y: y, width: width, height: height), confidence: 1)
}

private func merge(_ previous: [TextLine], _ read: [TextLine],
                   unread: Set<Int> = [], moving: Set<Int> = []) -> [TextLine] {
    mergeRead(previous: previous, read: read, unread: unread, moving: moving, grid: grid)
}

@Test private func numbersTilesRowByRow() {
    #expect(grid.tiles(touching: CGRect(x: 10, y: 10, width: 80, height: 20)) == [0])
    #expect(grid.tiles(touching: CGRect(x: 150, y: 40, width: 100, height: 20)) == [1, 2, 11, 12])
    #expect(grid.tiles(touching: CGRect(x: 910, y: 460, width: 50, height: 20)) == [99])
}

@Test private func boxEndingOnATileEdgeDoesNotTouchTheNextTile() {
    #expect(grid.tiles(touching: CGRect(x: 100, y: 50, width: 100, height: 50)) == [11])
}

@Test private func tilesAreClampedToTheWindow() {
    #expect(grid.tiles(touching: CGRect(x: -50, y: -20, width: 100, height: 40)) == [0])
    #expect(grid.tiles(touching: CGRect(x: 950, y: 480, width: 100, height: 40)) == [99])
    #expect(grid.tiles(touching: CGRect(x: 1100, y: 600, width: 100, height: 40)) == [99])
}

@Test private func firstReadIsTakenAndOrdered() {
    let a = line("a", y: 10), b = line("b", x: 210, y: 10), c = line("c", y: 60)
    #expect(merge([], [c, b, a], unread: Set(0..<100)) == [a, b, c])
}

// Another area changed, and the text reader gave a different apostrophe here.
@Test private func unchangedAreaKeepsItsLine() {
    let old = line("Understanding what's happening", y: 10)
    let new = line("New", y: 110)
    let read = [line("Understanding what’s happening", y: 10.8), new]
    #expect(merge([old], read, unread: [20]) == [old, new])
}

@Test private func unchangedAreaKeepsALineThatWasNotReadAgain() {
    let old = line("Continue", y: 10)
    #expect(merge([old], [], unread: [20]) == [old])
}

@Test private func changedAreaReplacesItsLines() {
    let gone = line("Question", y: 10), wrong = line("Lesson", x: 110, y: 10)
    let new = line("Lessons", x: 110, y: 10)
    #expect(merge([gone, wrong], [new], unread: [0, 1]) == [new])
}

@Test private func movingAreaKeepsItsLineAndTakesNoNewOne() {
    let old = line("Question", y: 10)
    let read = [line("Questi", y: 10), line("Half faded in", x: 60, y: 30)]
    #expect(merge([old], read, unread: [0], moving: [0]) == [old])
    // Touching one moving tile is enough, on both sides.
    let wide = line("Wide", x: 10, y: 110, width: 180)
    let wideRead = line("Wide text", x: 10, y: 160, width: 180)
    #expect(merge([wide], [wideRead], unread: [20, 21, 30, 31], moving: [21, 31]) == [wide])
}

@Test private func newTextReplacesALineItOverlapsByMoreThanHalf() {
    let kept = line("Continue", y: 10, width: 80)
    // The smaller box is 40 wide. 20 is half of it.
    let half = line("half", x: 70, y: 10, width: 40)
    let over = line("over", x: 69, y: 10, width: 40)
    #expect(merge([kept], [half], unread: [1]) == [kept, half])
    #expect(merge([kept], [over], unread: [1]) == [over])
}

// Only the tiles to the right of the old text changed.
@Test private func newTextCompletesAnUnchangedLine() {
    let start = line("What is the", y: 10)
    let whole = line("What is the probability of rain", y: 10, width: 250)
    #expect(merge([start], [whole], unread: [1, 2]) == [whole])
}

@Test private func newLineReplacesSeveralOldOnes() {
    let score = line("Score", y: 10), three = line("three", x: 110, y: 10)
    let read = line("Score four points", y: 10, width: 250)
    #expect(merge([score, three], [read], unread: [1, 2]) == [read])
}

@Test private func newTextReplacesALineHeldByAMovingTile() {
    let old = line("Choose the right answer", y: 10, width: 180)
    let new = line("Pick one answer", y: 10)
    #expect(merge([old], [new], unread: [0, 1], moving: [1]) == [new])
}

@Test private func lineThatShiftsIntoAMovingTileStays() {
    let old = line("Continue", x: 20, y: 10)
    let shifted = line("Continue", x: 20.5, y: 10)
    #expect(merge([old], [shifted], unread: [0], moving: [1]) == [old])
}

// A moving tile holds the old line until "two" replaces it. "Question" is in an unchanged tile.
@Test private func restOfAReplacedLineIsTaken() {
    let old = line("Question one is here", y: 10, width: 280)
    let read = [line("Question", y: 10), line("two", x: 110, y: 10)]
    #expect(merge([old], read, unread: [1, 2], moving: [2]) == read)
}

@Test private func unchangedAreaTakesALineThatWasMissedBefore() {
    let old = line("Continue", y: 10), missed = line("Why?", y: 60)
    #expect(merge([old], [old, missed], unread: [20]) == [old, missed])
}

@Test private func sameTextNearbyKeepsItsBox() {
    let old = line("Continue", y: 10)
    #expect(merge([old], [line("Continue", y: 10.8)], unread: [0]) == [old])
}

@Test private func eachEdgeMayMoveTwoPoints() {
    let old = line("Continue", y: 10)
    let moved = [
        (line("Continue", x: 8, y: 8, width: 84, height: 24), true),
        (line("Continue", x: 7.5, y: 10, width: 82.5), false),
        (line("Continue", y: 7.5, height: 22.5), false),
        (line("Continue", y: 10, width: 82.5), false),
        (line("Continue", y: 10, height: 22.5), false),
    ]
    for (read, isSame) in moved {
        #expect(merge([old], [read], unread: [0]) == [isSame ? old : read])
    }
}

@Test private func changedTextIsNeverMatchedLoosely() {
    let new = line("x = 5", y: 10)
    #expect(merge([line("x = 3", y: 10)], [new], unread: [0]) == [new])
    let straight = line("what's", y: 10), curly = line("what’s", y: 10)
    #expect(merge([straight], [curly], unread: [0]) == [curly])
}
