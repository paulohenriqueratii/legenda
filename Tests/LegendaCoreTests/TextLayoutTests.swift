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

@Test private func singleLineGrowsSideways() {
    let left = para(CGRect(x: 100, y: 100, width: 200, height: 20))
    let below = CGRect(x: 100, y: 130, width: 900, height: 20)
    let right = CGRect(x: 500, y: 110, width: 100, height: 20)
    let grown = availableBox(for: left, obstacles: [below, right], window: window) { _ in true }
    #expect(grown == CGRect(x: 100, y: 100, width: 396, height: 20))

    // Blocked on the right only, so both sides stop there.
    let centered = para(CGRect(x: 900, y: 100, width: 200, height: 20), centered: true)
    let neighbour = CGRect(x: 1154, y: 100, width: 100, height: 20)
    let both = availableBox(for: centered, obstacles: [neighbour], window: window) { _ in true }
    #expect(both == CGRect(x: 850, y: 100, width: 300, height: 20))
}

@Test private func windowEdgeNeedsNoClearance() {
    let p = para(CGRect(x: 1700, y: 100, width: 200, height: 20))
    let box = availableBox(for: p, obstacles: [], window: window) { point in
        #expect(window.contains(point))
        return true
    }
    #expect(box == CGRect(x: 1700, y: 100, width: 300, height: 20))
}

@Test private func noRoomKeepsTheOriginalBox() {
    let p = para(CGRect(x: 100, y: 100, width: 200, height: 20))
    let touching = CGRect(x: 298, y: 100, width: 100, height: 20)
    #expect(availableBox(for: p, obstacles: [touching], window: window) { _ in true } == p.box)
    #expect(availableBox(for: p, obstacles: [], window: window) { _ in false } == p.box)
}

@Test private func buttonTextStaysInsideButton() {
    let p = para(CGRect(x: 950, y: 600, width: 100, height: 20), centered: true)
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

@Test private func inkFallsBackToContrast() {
    let light = RGB(r: 128, g: 128, b: 128)
    let dark = RGB(r: 127, g: 127, b: 127)
    #expect(colors(in: pixels((light, 500), (white, 1))).ink == black)
    #expect(colors(in: pixels((dark, 500), (black, 1))).ink == white)
    let empty = colors(in: [])
    #expect(empty.background == white)
    #expect(empty.ink == black)
}
