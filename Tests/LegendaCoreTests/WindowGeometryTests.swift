#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import LegendaCore
import Testing

@Test private func flipsVerticalOrigin() {
    let frame = appKitFrame(fromTopLeft: CGRect(x: 100, y: 50, width: 800, height: 600),
                            primaryScreenHeight: 1000)
    #expect(frame == CGRect(x: 100, y: 350, width: 800, height: 600))
}

@Test private func handlesDisplayAboveMain() {
    let frame = appKitFrame(fromTopLeft: CGRect(x: -200, y: -900, width: 800, height: 600),
                            primaryScreenHeight: 1000)
    #expect(frame == CGRect(x: -200, y: 1300, width: 800, height: 600))
}

@Test private func handlesDisplayBelowMain() {
    let frame = appKitFrame(fromTopLeft: CGRect(x: 100, y: 1100, width: 800, height: 600),
                            primaryScreenHeight: 1000)
    #expect(frame == CGRect(x: 100, y: -700, width: 800, height: 600))
}

/// A box in an image's pixels, origin bottom-left, as the 0 to 1 box the text reader returns.
private func normalized(_ box: CGRect, in image: CGSize) -> CGRect {
    CGRect(x: box.minX / image.width, y: box.minY / image.height,
           width: box.width / image.width, height: box.height / image.height)
}

@Test private func boxIgnoresPixelScale() {
    let window = CGSize(width: 800, height: 600)
    let single = normalized(CGRect(x: 200, y: 150, width: 400, height: 75),
                            in: CGSize(width: 800, height: 600))
    let double = normalized(CGRect(x: 400, y: 300, width: 800, height: 150),
                            in: CGSize(width: 1600, height: 1200))
    let expected = CGRect(x: 200, y: 375, width: 400, height: 75)
    #expect(windowBox(fromNormalized: single, windowSize: window) == expected)
    #expect(windowBox(fromNormalized: double, windowSize: window) == expected)
}

private let target = CGRect(x: 100, y: 100, width: 100, height: 100)

@Test private func coveredByOverlappingWindow() {
    let apart = CGRect(x: 500, y: 500, width: 50, height: 50)
    let over = CGRect(x: 150, y: 150, width: 300, height: 300)
    #expect(isCovered(target, by: [apart, over]))
    #expect(isCovered(target, by: [target.insetBy(dx: -10, dy: -10)]))
}

@Test private func notCoveredByTouchingEdge() {
    let beside = CGRect(x: 200, y: 100, width: 100, height: 100)
    let below = CGRect(x: 100, y: 200, width: 100, height: 100)
    let corner = CGRect(x: 200, y: 200, width: 100, height: 100)
    #expect(!isCovered(target, by: [beside, below, corner]))
    #expect(!isCovered(target, by: []))
}

// The target's area is 10,000, so 2% is a 2-point strip.
@Test private func coveredOnlyAboveTwoPercent() {
    let atLimit = CGRect(x: 198, y: 100, width: 100, height: 100)
    let overLimit = CGRect(x: 197.9, y: 100, width: 100, height: 100)
    #expect(!isCovered(target, by: [atLimit]))
    #expect(isCovered(target, by: [overLimit]))
}

@Test private func smallOverlapsDoNotAddUp() {
    let right = CGRect(x: 198, y: 100, width: 100, height: 100)
    let left = CGRect(x: 2, y: 100, width: 100, height: 100)
    let bottom = CGRect(x: 100, y: 198, width: 100, height: 100)
    #expect(!isCovered(target, by: [right, left, bottom]))
}

@Test private func targetWithNoAreaIsNotCovered() {
    let over = CGRect(x: 0, y: 0, width: 500, height: 500)
    #expect(!isCovered(CGRect(x: 100, y: 100, width: 0, height: 100), by: [over]))
    #expect(!isCovered(CGRect(x: 100, y: 100, width: 100, height: 0), by: [over]))
}
