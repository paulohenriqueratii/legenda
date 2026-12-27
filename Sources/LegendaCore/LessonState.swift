#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// A paragraph on the screen and, once it arrives, its translation.
public struct Block: Identifiable, Equatable, Sendable {
    public let id: Int
    public var paragraph: Paragraph
    public var portuguese: String?
}

/// What is on the screen now. A translation that arrives after its block has gone is dropped,
/// so that old Portuguese never appears on a new screen.
public struct LessonState: Sendable {
    /// In the order of the paragraphs last applied.
    public private(set) var blocks: [Block] = []
    private var lastID = 0

    public init() {}

    /// Replaces the screen's paragraphs and returns the new blocks, which need translating.
    public mutating func apply(_ paragraphs: [Paragraph]) -> [Block] {
        let kept = matches(for: paragraphs)
        var new: [Block] = []
        blocks = paragraphs.enumerated().map { index, paragraph in
            if var block = kept[index] {
                block.paragraph = paragraph
                return block
            }
            lastID += 1
            let block = Block(id: lastID, paragraph: paragraph)
            new.append(block)
            return block
        }
        return new
    }

    /// Returns false when the block is gone.
    @discardableResult
    public mutating func setPortuguese(_ text: String, for id: Int) -> Bool {
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return false }
        blocks[index].portuguese = text
        return true
    }

    /// The old block that each paragraph continues, by paragraph index. The text must be identical.
    /// Where text repeats, the closest pair is matched first, and each old block is used once.
    private func matches(for paragraphs: [Paragraph]) -> [Int: Block] {
        let pairs = paragraphs.enumerated()
            .flatMap { index, paragraph in
                blocks.filter { $0.paragraph.text == paragraph.text }.map { block in
                    (index: index, block: block, distance: distance(block.paragraph.box, paragraph.box))
                }
            }
            .sorted { $0.distance < $1.distance }

        var matches: [Int: Block] = [:]
        var used: Set<Int> = []
        for pair in pairs where matches[pair.index] == nil && !used.contains(pair.block.id) {
            matches[pair.index] = pair.block
            used.insert(pair.block.id)
        }
        return matches
    }
}

/// Between box centers.
private func distance(_ a: CGRect, _ b: CGRect) -> CGFloat {
    hypot(a.midX - b.midX, a.midY - b.midY)
}
