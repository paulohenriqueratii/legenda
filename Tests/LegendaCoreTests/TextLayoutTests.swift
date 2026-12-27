#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import LegendaCore
import Testing

private let window = CGRect(x: 0, y: 0, width: 2000, height: 1200)

private func para(_ box: CGRect, lines: Int = 1, centered: Bool = false) -> Paragraph {
    Paragraph(text: "Continue", box: box, lineHeight: box.height / CGFloat(lines),
              lineCount: lines, isCentered: centered)
}

/// A measured width, font scale and line spacing.
private struct Try: Equatable {
    var width: CGFloat
    var scale: CGFloat
    var spacing: CGFloat
}

private let original = CGSize(width: 200, height: 20)
private let available = CGSize(width: 300, height: 40)
private let order = [
    Try(width: 200, scale: 1, spacing: 1),
    Try(width: 300, scale: 1, spacing: 1),
    Try(width: 300, scale: 1, spacing: 0.9),
    Try(width: 300, scale: 0.95, spacing: 0.9),
    Try(width: 300, scale: 0.9, spacing: 0.9),
    Try(width: 300, scale: 0.85, spacing: 0.9),
]

@Test private func triesOptionsInOrder() {
    for (winner, expected) in order.enumerated() {
        var tried: [Try] = []
        let fit = chooseFit(original: original, available: available) { width, scale, spacing in
            tried.append(Try(width: width, scale: scale, spacing: spacing))
            return tried.count > winner ? 18 : 100
        }
        #expect(tried == Array(order.prefix(winner + 1)))
        #expect(fit == Fit(size: CGSize(width: expected.width, height: 18),
                           fontScale: expected.scale, lineSpacing: expected.spacing))
    }
}

@Test private func allowsHalfAPointOfExtraHeight() {
    let fit = chooseFit(original: original, available: available) { _, _, _ in 20.5 }
    #expect(fit?.size == CGSize(width: 200, height: 20.5))
    let over = chooseFit(original: original, available: available) { width, _, _ in
        width == 200 ? 20.6 : 40.5
    }
    #expect(over?.size == CGSize(width: 300, height: 40.5))
}

@Test private func returnsNilBelow85Percent() {
    var scales: [CGFloat] = []
    let fit = chooseFit(original: original, available: available) { _, scale, _ in
        scales.append(scale)
        return 41
    }
    #expect(fit == nil)
    #expect(scales.min() == 0.85)
    #expect(scales.count == 6)
}

@Test private func paragraphGrowsOnlyDown() {
    let p = para(CGRect(x: 100, y: 100, width: 400, height: 60), lines: 3)
    let next = CGRect(x: 120, y: 221, width: 100, height: 20)
    let beside = CGRect(x: 600, y: 170, width: 100, height: 20)
    let box = availableBox(for: p, obstacles: [next, beside], window: window) { _ in true }
    #expect(box == CGRect(x: 100, y: 100, width: 400, height: 117))
}

@Test private func paragraphStopsBeforeACardEdge() {
    let p = para(CGRect(x: 100, y: 100, width: 400, height: 60), lines: 3)
    // A thin mark under the right end of the lines.
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        !(point.x == 500 && point.y >= 200)
    }
    #expect(box.width == 400)
    #expect(box.maxY <= 196)
    #expect(box.maxY >= 194)
}

// Borders 0.5 points wide, placed between positions 2 points apart.
@Test private func singleLineStopsBeforeAThinBorder() {
    let p = para(CGRect(x: 100, y: 100, width: 200, height: 20))
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        !(point.x >= 351 && point.x < 351.5)
    }
    #expect(box.maxX <= 347)
    #expect(box.maxX >= 345)
}

@Test private func paragraphStopsBeforeAThinBorder() {
    let p = para(CGRect(x: 100, y: 100, width: 400, height: 60), lines: 3)
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        !(point.y >= 201 && point.y < 201.5)
    }
    #expect(box.maxY <= 197)
    #expect(box.maxY >= 195)
}

// The text reader's boxes can cut off the edge of the ink.
@Test private func boxOnePointTooNarrowStillGrows() {
    let p = para(CGRect(x: 100, y: 100, width: 200, height: 20))
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        !(point.x >= 300 && point.x <= 301) && point.x < 500
    }
    #expect(box == CGRect(x: 100, y: 100, width: 394, height: 20))
}

@Test private func boxHalfAPointTooShortStillGrows() {
    let p = para(CGRect(x: 100, y: 100, width: 400, height: 60), lines: 3)
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        !(point.y >= 160 && point.y <= 160.5) && point.y < 220
    }
    #expect(box == CGRect(x: 100, y: 100, width: 400, height: 114))
}

@Test private func skipsAtMostThreePointsOfInk() {
    let p = para(CGRect(x: 100, y: 100, width: 200, height: 20))
    func grownRight(inkTo edge: CGFloat) -> CGFloat {
        availableBox(for: p, obstacles: [], window: window) { point in
            !(point.x >= 300 && point.x < edge) && point.x < 500
        }.maxX
    }
    #expect(grownRight(inkTo: 303) == 494)
    #expect(grownRight(inkTo: 303.5) == 300)
}

// The skip ends at the first clear line, so a border beyond it still stops the growth. A border
// within 3 points of the box can be taken for the text's own ink.
@Test private func tightBoxStopsBeforeAThinBorder() {
    let p = para(CGRect(x: 100, y: 100, width: 200, height: 20))
    func grownRight(border: CGFloat) -> CGFloat {
        availableBox(for: p, obstacles: [], window: window) { point in
            !(point.x >= 300 && point.x <= 301)
                && !(point.x >= border && point.x < border + 0.5)
        }.maxX
    }
    #expect(grownRight(border: 303.5) == 300)
    #expect(grownRight(border: 311) == 306)
}

@Test private func singleLineGrowsSideways() {
    let left = para(CGRect(x: 100, y: 100, width: 200, height: 20))
    let below = CGRect(x: 100, y: 130, width: 900, height: 20)
    let right = CGRect(x: 500, y: 110, width: 100, height: 20)
    let grown = availableBox(for: left, obstacles: [below, right], window: window) { _ in true }
    #expect(grown == CGRect(x: 100, y: 100, width: 396, height: 20))

    // The same space on both sides, up to one line height.
    let middle = para(CGRect(x: 900, y: 100, width: 200, height: 20))
    let before = CGRect(x: 700, y: 100, width: 126, height: 20)
    let after = CGRect(x: 1154, y: 100, width: 100, height: 20)
    let both = availableBox(for: middle, obstacles: [before, after], window: window) { _ in true }
    #expect(both == CGRect(x: 850, y: 100, width: 300, height: 20))
    // One point more on the left.
    let farther = before.offsetBy(dx: -1, dy: 0)
    let one = availableBox(for: middle, obstacles: [farther, after], window: window) { _ in true }
    #expect(one == CGRect(x: 900, y: 100, width: 250, height: 20))
}

@Test private func centeredLineBlockedOnTheLeftGrowsRight() {
    let p = para(CGRect(x: 900, y: 100, width: 200, height: 20), centered: true)
    let left = CGRect(x: 746, y: 100, width: 100, height: 20)
    let right = CGRect(x: 1404, y: 100, width: 100, height: 20)
    let box = availableBox(for: p, obstacles: [left, right], window: window) { _ in true }
    #expect(box == CGRect(x: 900, y: 100, width: 500, height: 20))
}

// No other line shares the label's left edge, so it is taken for a centered one.
@Test private func labelGrowsRightToTheCardEdge() {
    let p = para(CGRect(x: 420, y: 230, width: 80, height: 10), centered: true)
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        point.x > 404 && point.x < 550
    }
    #expect(box.minX == 420)
    #expect(box.maxX <= 546)
    #expect(box.maxX >= 544)
}

@Test private func windowEdgeNeedsNoClearance() {
    let p = para(CGRect(x: 1700, y: 100, width: 200, height: 20))
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        #expect(window.contains(point))
        return true
    }
    #expect(box == CGRect(x: 1700, y: 100, width: 300, height: 20))
}

@Test private func onlyPointsInsideTheWindowAreChecked() {
    let p = para(CGRect(x: 100, y: -3, width: 200, height: 20))
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        window.contains(point)
    }
    #expect(box == CGRect(x: 100, y: -3, width: 1900, height: 20))
}

@Test private func edgeIsCheckedEveryTwoPoints() {
    let p = para(CGRect(x: 100, y: 100, width: 200, height: 19))
    var sampled: Set<CGFloat> = []
    _ = availableBox(for: p, obstacles: [], window: window) { point in
        sampled.insert(point.y)
        return true
    }
    #expect(sampled.sorted() == [100, 102, 104, 106, 108, 110, 112, 114, 116, 118, 119])
}

@Test private func noRoomKeepsTheOriginalBox() {
    let p = para(CGRect(x: 100, y: 100, width: 200, height: 20))
    let touching = CGRect(x: 298, y: 100, width: 100, height: 20)
    #expect(availableBox(for: p, obstacles: [touching], window: window) { _ in true } == p.box)
    #expect(availableBox(for: p, obstacles: [], window: window) { _ in false } == p.box)
}

@Test private func buttonTextStaysInsideButton() {
    let p = para(CGRect(x: 950, y: 600, width: 100, height: 20))
    var sampled: [CGPoint] = []
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        sampled.append(point)
        return point.x > 780 && point.x < 1220
    }
    #expect(box.minX >= 784)
    #expect(box.maxX <= 1216)
    #expect(box.width >= 428)
    #expect(box.midX == p.box.midX)
    #expect(box.minY == 600 && box.height == 20)
    #expect(sampled.allSatisfy { !p.box.contains($0) })
    #expect(sampled.contains { $0.y == p.box.minY })
    #expect(sampled.contains { $0.y == p.box.maxY })
}

private let white = RGB(r: 255, g: 255, b: 255)
private let black = RGB(r: 0, g: 0, b: 0)

private func pixels(_ parts: (RGB, Int)...) -> [RGB] {
    parts.flatMap { Array(repeating: $0.0, count: $0.1) }
}

@Test private func readsWhiteOnDarkButton() {
    let button = RGB(r: 56, g: 56, b: 56)
    let edge = RGB(r: 150, g: 150, b: 150)
    let found = colors(in: pixels((button, 800), (white, 150), (edge, 50)))
    #expect(found.background == button)
    #expect(found.ink == white)
}

@Test private func readsBlackOnGrayCard() {
    let card = RGB(r: 242, g: 242, b: 242)
    // The stray pixel is farther from the card than the ink is.
    let stray = RGB(r: 0, g: 0, b: 255)
    let ink = RGB(r: 0, g: 0, b: 0)
    let found = colors(in: pixels((card, 900), (ink, 99), (stray, 1)))
    #expect(found.background == card)
    #expect(found.ink == ink)
}

private func gray(_ value: Int) -> RGB {
    RGB(r: UInt8(value), g: UInt8(value), b: UInt8(value))
}

// Smoothing spreads the ink over many shades, none of which reaches 1%.
@Test private func readsSmoothedInk() {
    var smoothed = pixels((white, 8500), (gray(252), 300))
    for shade in 0..<240 { smoothed += pixels((gray(shade), shade == 6 ? 9 : 5)) }
    let found = colors(in: smoothed)
    #expect(found.background == white)
    #expect(found.ink == gray(6))
}

@Test private func colorNearTheBackgroundIsNotInk() {
    // 47 and 48 from white.
    let near = RGB(r: 208, g: 255, b: 255)
    let far = RGB(r: 207, g: 255, b: 255)
    #expect(colors(in: pixels((white, 900), (near, 100))).ink == black)
    #expect(colors(in: pixels((white, 900), (far, 100))).ink == far)
}

@Test private func inkFallsBackToContrast() {
    let light = RGB(r: 128, g: 128, b: 128)
    let dark = RGB(r: 127, g: 127, b: 127)
    #expect(colors(in: pixels((light, 500), (white, 1))).ink == black)
    #expect(colors(in: pixels((dark, 500), (black, 1))).ink == white)
    let empty = colors(in: [])
    #expect(empty.background == white)
    #expect(empty.ink == black)
}
