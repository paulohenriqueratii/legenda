import Foundation

public struct RGB: Hashable, Sendable {
    public var r, g, b: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8) {
        self.r = r
        self.g = g
        self.b = b
    }
}

/// How to draw a translation: the space it takes and how much it was tightened.
public struct Fit: Equatable, Sendable {
    public var size: CGSize
    public var fontScale: CGFloat
    public var lineSpacing: CGFloat

    public init(size: CGSize, fontScale: CGFloat, lineSpacing: CGFloat) {
        self.size = size
        self.fontScale = fontScale
        self.lineSpacing = lineSpacing
    }
}

/// The first way of setting the text that fits: as it is, then with more room, then tighter.
/// `measure` returns the height the text takes. Returns nil when nothing fits.
public func chooseFit(
    original: CGSize,
    available: CGSize,
    measure: (_ width: CGFloat, _ fontScale: CGFloat, _ lineSpacing: CGFloat) -> CGFloat
) -> Fit? {
    let candidates: [(size: CGSize, fontScale: CGFloat, lineSpacing: CGFloat)] = [
        (original, 1, 1),
        (available, 1, 1),
        (available, 1, 0.9),
        (available, 0.95, 0.9),
        (available, 0.9, 0.9),
        (available, 0.85, 0.9),
    ]
    for candidate in candidates {
        let width = candidate.size.width
        let height = measure(width, candidate.fontScale, candidate.lineSpacing)
        if height <= candidate.size.height + 0.5 {
            return Fit(size: CGSize(width: width, height: height),
                       fontScale: candidate.fontScale, lineSpacing: candidate.lineSpacing)
        }
    }
    return nil
}

/// Between points along a probe line.
private let step: CGFloat = 2
/// Between probe lines. Borders can be only half a point thick.
private let probeStep: CGFloat = 0.5
private let clearance: CGFloat = 4
/// How far the text's own ink can reach outside its box, because the reader's boxes vary a little.
private let maxOverhang: CGFloat = 3

private enum Side {
    case left, right, top, bottom
}

/// The paragraph's box, grown into empty space. A paragraph grows down. A single line grows
/// sideways: both ways when the space on its two sides is about the same, otherwise to the right.
/// `obstacles` are the boxes of the other texts.
public func availableBox(
    for p: Paragraph,
    obstacles: [CGRect],
    window: CGRect,
    isBackground: (CGPoint) -> Bool
) -> CGRect {
    func room(_ side: Side) -> CGFloat {
        growth(of: p.box, toward: side, obstacles: obstacles, window: window,
               isBackground: isBackground)
    }

    var box = p.box
    if p.lineCount > 1 {
        box.size.height += room(.bottom)
    } else {
        // `isCentered` is only a guess for a single line. The space around it says more.
        let left = room(.left)
        let right = room(.right)
        if abs(left - right) <= p.lineHeight {
            let both = min(left, right)
            box.origin.x -= both
            box.size.width += 2 * both
        } else {
            box.size.width += right
        }
    }
    return box
}

/// How far one edge of the box can move out.
private func growth(
    of box: CGRect,
    toward side: Side,
    obstacles: [CGRect],
    window: CGRect,
    isBackground: (CGPoint) -> Bool
) -> CGFloat {
    let limit = roomInWindow(window, from: box, toward: side)
    var room = min(limit, roomBeforeObstacles(obstacles, from: box, toward: side))
    guard let firstClear = firstClearDistance(from: box, toward: side, window: window,
                                              isBackground: isBackground)
    else { return 0 }

    // Probe far enough past the room to keep the clearance, but never outside the window.
    var distance = firstClear + probeStep
    while distance < limit && distance < room + clearance + probeStep {
        if !isClear(at: distance, from: box, toward: side, window: window, isBackground: isBackground) {
            // The clearance starts at the last clear line. The box still grows in whole steps.
            let clear = distance - probeStep - clearance
            room = min(room, (clear / step).rounded(.down) * step)
            break
        }
        distance += probeStep
    }
    return max(0, room)
}

/// The box, extended on each side over ink that reaches a little outside it. A side stays as it is
/// when its surroundings are clear, or when the ink does not end within `maxOverhang`.
func boxWithOverhang(_ box: CGRect, window: CGRect, isBackground: (CGPoint) -> Bool) -> CGRect {
    func overhang(_ side: Side) -> CGFloat {
        let firstClear = firstClearDistance(from: box, toward: side, window: window,
                                            isBackground: isBackground)
        // Clear at the first probe line means that no ink was found.
        guard let firstClear, firstClear > probeStep else { return 0 }
        return firstClear
    }
    let left = overhang(.left)
    let top = overhang(.top)
    return CGRect(x: box.minX - left, y: box.minY - top,
                  width: box.width + left + overhang(.right),
                  height: box.height + top + overhang(.bottom))
}

/// The distance from the edge to the first line with only background, past any ink that reaches
/// outside the box. Nil when there is none within `maxOverhang`.
private func firstClearDistance(
    from box: CGRect,
    toward side: Side,
    window: CGRect,
    isBackground: (CGPoint) -> Bool
) -> CGFloat? {
    let limit = roomInWindow(window, from: box, toward: side)
    return stride(from: probeStep, through: maxOverhang, by: probeStep).first {
        $0 < limit && isClear(at: $0, from: box, toward: side, window: window, isBackground: isBackground)
    }
}

private func isClear(
    at distance: CGFloat,
    from box: CGRect,
    toward side: Side,
    window: CGRect,
    isBackground: (CGPoint) -> Bool
) -> Bool {
    probeLine(of: box, toward: side, at: distance)
        .filter(window.contains)
        .allSatisfy(isBackground)
}

private func roomInWindow(_ window: CGRect, from box: CGRect, toward side: Side) -> CGFloat {
    switch side {
    case .left: box.minX - window.minX
    case .right: window.maxX - box.maxX
    case .top: box.minY - window.minY
    case .bottom: window.maxY - box.maxY
    }
}

/// How far the edge can move out before it comes within the clearance of another text.
private func roomBeforeObstacles(_ obstacles: [CGRect], from box: CGRect, toward side: Side) -> CGFloat {
    var room = CGFloat.infinity
    for other in obstacles {
        let sharesBand = side == .top || side == .bottom
            ? other.minX < box.maxX && other.maxX > box.minX
            : other.minY < box.maxY && other.maxY > box.minY
        let (near, far) = switch side {
        case .left: (box.minX - other.maxX, box.minX - other.minX)
        case .right: (other.minX - box.maxX, other.maxX - box.maxX)
        case .top: (box.minY - other.maxY, box.minY - other.minY)
        case .bottom: (other.minY - box.maxY, other.maxY - box.maxY)
        }
        // `far` is not positive when the obstacle is wholly behind this edge.
        if sharesBand && far > 0 {
            room = min(room, near - clearance)
        }
    }
    return room
}

/// Points every 2 points along an edge of the box moved out by `distance`, including both ends.
private func probeLine(of box: CGRect, toward side: Side, at distance: CGFloat) -> [CGPoint] {
    let ends = side == .top || side == .bottom ? (box.minX, box.maxX) : (box.minY, box.maxY)
    let along = Array(stride(from: ends.0, to: ends.1, by: step)) + [ends.1]
    return along.map {
        switch side {
        case .left: CGPoint(x: box.minX - distance, y: $0)
        case .right: CGPoint(x: box.maxX + distance, y: $0)
        case .top: CGPoint(x: $0, y: box.minY - distance)
        case .bottom: CGPoint(x: $0, y: box.maxY + distance)
        }
    }
}

/// Straight-line RGB distance from the background. A color nearer than this is not ink.
private let minimumInkDistance = 48

/// The background and text colors of a piece of the screen. The background is the most common
/// color. The ink is the color farthest from it that, with similar shades, covers at least 1% of
/// the pixels. Smoothing spreads the ink over so many shades that none reaches 1% by itself.
public func colors(in pixels: [RGB]) -> (background: RGB, ink: RGB) {
    let white = RGB(r: 255, g: 255, b: 255)
    let black = RGB(r: 0, g: 0, b: 0)
    let counts = pixels.reduce(into: [RGB: Int]()) { $0[$1, default: 0] += 1 }
    guard let background = commonest(in: counts) else { return (white, black) }

    let ink = Dictionary(grouping: counts, by: { shadeGroup($0.key) }).values
        .filter { group in group.reduce(0) { $0 + $1.value } * 100 >= pixels.count }
        .compactMap { commonest(in: $0) }
        .filter { squaredDistance($0, background) >= minimumInkDistance * minimumInkDistance }
        .max {
            (squaredDistance($0, background), packed($0))
                < (squaredDistance($1, background), packed($1))
        }
    return (background, ink ?? (luminance(background) >= 128 ? black : white))
}

private func commonest(in counts: some Sequence<(key: RGB, value: Int)>) -> RGB? {
    counts.max { ($0.value, packed($0.key)) < ($1.value, packed($1.key)) }?.key
}

/// Similar shades share a group: each channel is cut into 8 ranges.
private func shadeGroup(_ color: RGB) -> RGB {
    RGB(r: color.r >> 5, g: color.g >> 5, b: color.b >> 5)
}

/// Breaks ties between colors, so that the same pixels always give the same answer.
private func packed(_ color: RGB) -> Int {
    Int(color.r) << 16 | Int(color.g) << 8 | Int(color.b)
}

private func squaredDistance(_ a: RGB, _ b: RGB) -> Int {
    let r = Int(a.r) - Int(b.r)
    let g = Int(a.g) - Int(b.g)
    let bl = Int(a.b) - Int(b.b)
    return r * r + g * g + bl * bl
}

private func luminance(_ color: RGB) -> Double {
    // In thousandths, so that a gray of 128 is exactly 128.
    Double(299 * Int(color.r) + 587 * Int(color.g) + 114 * Int(color.b)) / 1000
}
