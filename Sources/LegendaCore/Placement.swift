#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Where to draw a translated block.
public struct Placement: Equatable, Sendable {
    public var block: Block
    public var fit: Fit
    /// Where the Portuguese goes.
    public var textBox: CGRect
    /// The areas to fill with the background color first, so that no English shows: the English box
    /// with its ink, then `textBox`. They stay apart, because a box around both would also cover
    /// space that was never checked.
    public var patches: [CGRect]
    public var isCentered: Bool

    public init(block: Block, fit: Fit, textBox: CGRect, patches: [CGRect], isCentered: Bool) {
        self.block = block
        self.fit = fit
        self.textBox = textBox
        self.patches = patches
        self.isCentered = isCentered
    }
}

/// Finds a place for each translated block, from top to bottom, then left to right. A block that
/// has no Portuguese, or no room for it, is left out and stays in English.
/// - `otherText` holds the boxes of texts that are not blocks, such as formulas and answers.
/// - `isBackground` tells whether a point has the background color of that block.
/// - `measure` returns the size the text takes when it is wrapped at `width`. It is wider than
///   `width` when a single word is.
public func placeBlocks(
    _ blocks: [Block],
    otherText: [CGRect],
    window: CGRect,
    isBackground: (Block, CGPoint) -> Bool,
    measure: (_ text: String, _ block: Block, _ width: CGFloat, _ fontScale: CGFloat, _ lineSpacing: CGFloat) -> CGSize
) -> [Placement] {
    let sorted = blocks.sorted {
        ($0.paragraph.box.minY, $0.paragraph.box.minX) < ($1.paragraph.box.minY, $1.paragraph.box.minX)
    }
    // What each block covers: its English, until its Portuguese is placed.
    var covered = sorted.map { [$0.paragraph.box] }
    var placements: [Placement] = []
    for (index, block) in sorted.enumerated() {
        let others = covered.enumerated().filter { $0.offset != index }.flatMap(\.element)
        let placement = place(block, obstacles: otherText + others, window: window,
                              isBackground: { isBackground(block, $0) },
                              measure: { measure($0, block, $1, $2, $3) })
        if let placement {
            covered[index] = placement.patches
            placements.append(placement)
        }
    }
    return placements
}

/// The placements that do not touch an unread tile, where the screen may already show something else.
public func visible(_ placements: [Placement], unread: Set<Int>, grid: TileGrid) -> [Placement] {
    placements.filter { placement in
        placement.patches.allSatisfy { grid.tiles(touching: $0).isDisjoint(with: unread) }
    }
}

private func place(
    _ block: Block,
    obstacles: [CGRect],
    window: CGRect,
    isBackground: (CGPoint) -> Bool,
    measure: (_ text: String, _ width: CGFloat, _ fontScale: CGFloat, _ lineSpacing: CGFloat) -> CGSize
) -> Placement? {
    let paragraph = block.paragraph
    let english = paragraph.box
    guard let portuguese = block.portuguese, !portuguese.isEmpty,
          // The patches would hide a text that lies inside the paragraph's own box.
          !obstacles.contains(where: { overlaps($0, english) })
    else { return nil }

    let available = availableBox(for: paragraph, obstacles: obstacles, window: window,
                                 isBackground: isBackground)
    let isCentered = isCentered(paragraph, in: available)
    var space = available
    if !isCentered {
        // The text starts at the English text's left edge, so room before that is of no use.
        space.origin.x = english.minX
        space.size.width = available.maxX - english.minX
    }
    space = space.intersection(window)

    var measured = CGSize.zero
    let original = CGSize(width: min(english.width, space.width), height: min(english.height, space.height))
    let fit = chooseFit(original: original, available: space.size) { width, fontScale, lineSpacing in
        measured = measure(portuguese, width, fontScale, lineSpacing)
        return measured.width <= width + 0.5 ? measured.height : .infinity
    }
    guard let fit else { return nil }

    // `measured` is now the size of the fit that was chosen. It can be half a point too large.
    let size = CGSize(width: min(measured.width, space.width), height: min(measured.height, space.height))
    let x = isCentered ? english.midX - size.width / 2 : english.minX
    let y = paragraph.lineCount > 1 ? english.minY : english.midY - size.height / 2
    let textBox = CGRect(x: max(space.minX, min(x, space.maxX - size.width)),
                         y: max(space.minY, min(y, space.maxY - size.height)),
                         width: size.width, height: size.height)
    // The reader's box can cut off the edge of the English.
    let englishPatch = boxWithOverhang(english, window: window, isBackground: isBackground)
    return Placement(block: block, fit: fit, textBox: textBox, patches: [englishPatch, textBox],
                     isCentered: isCentered)
}

/// A single line is centered when its space grew on both sides, which `availableBox` always does by
/// the same amount. `Paragraph.isCentered` is only a guess for it.
private func isCentered(_ paragraph: Paragraph, in available: CGRect) -> Bool {
    guard !startsListItem(paragraph.text) else { return false }
    return paragraph.lineCount > 1
        ? paragraph.isCentered
        : available.minX < paragraph.box.minX
}
