import Foundation

/// The equal tiles the window is divided into, numbered row by row from the top-left.
public struct TileGrid: Equatable, Sendable {
    private let columns: Int
    private let rows: Int
    private let window: CGSize

    public init(columns: Int, rows: Int, window: CGSize) {
        precondition(columns > 0 && rows > 0 && window.width > 0 && window.height > 0,
                     "Expected at least one tile, with some area")
        self.columns = columns
        self.rows = rows
        self.window = window
    }

    /// The tiles a box lies in. A box outside the window gets the tiles nearest to it.
    public func tiles(touching box: CGRect) -> Set<Int> {
        let across = indices(from: box.minX, to: box.maxX, count: columns, length: window.width)
        let down = indices(from: box.minY, to: box.maxY, count: rows, length: window.height)
        return Set(down.flatMap { row in across.map { row * columns + $0 } })
    }

    private func indices(from start: CGFloat, to end: CGFloat, count: Int, length: CGFloat) -> ClosedRange<Int> {
        let size = length / CGFloat(count)
        func clamped(_ index: CGFloat) -> Int { Int(min(max(index, 0), CGFloat(count - 1))) }
        let first = clamped((start / size).rounded(.down))
        // A box that ends on a tile's edge does not reach into the next tile.
        let last = clamped((end / size).rounded(.up) - 1)
        return first...max(first, last)
    }
}

/// Combines a new read of the window with the lines already known. A read can differ a little
/// where nothing changed, so new lines are taken only from the areas that changed. Lines in an area
/// that is still moving stay as they were until it settles. Ordered top to bottom, then left.
public func mergeRead(
    previous: [TextLine],
    read: [TextLine],
    unread: Set<Int>,
    moving: Set<Int>,
    grid: TileGrid
) -> [TextLine] {
    let kept = previous.filter {
        let tiles = grid.tiles(touching: $0.box)
        return !tiles.isDisjoint(with: moving) || tiles.isDisjoint(with: unread)
    }
    let taken = read
        .filter { line in
            grid.tiles(touching: line.box).isDisjoint(with: moving)
                && !kept.contains { overlaps($0.box, line.box) }
        }
        .map { line in previous.first { isSameLine($0, line) } ?? line }
    return (kept + taken).sorted { ($0.box.minY, $0.box.minX) < ($1.box.minY, $1.box.minX) }
}

/// Whether the boxes share more than half of the smaller one.
private func overlaps(_ a: CGRect, _ b: CGRect) -> Bool {
    let shared = a.intersection(b)
    let smaller = min(a.width * a.height, b.width * b.height)
    return !shared.isNull && shared.width * shared.height * 2 > smaller
}

/// The same text, with every edge within 2 points. The text must be identical, because
/// "x = 3" and "x = 5" are different.
private func isSameLine(_ a: TextLine, _ b: TextLine) -> Bool {
    a.text == b.text
        && abs(a.box.minX - b.box.minX) <= 2 && abs(a.box.maxX - b.box.maxX) <= 2
        && abs(a.box.minY - b.box.minY) <= 2 && abs(a.box.maxY - b.box.maxY) <= 2
}
