#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Lines that were wrapped from one piece of text.
public struct Paragraph: Equatable, Sendable {
    public var text: String
    public var box: CGRect
    public var lineHeight: CGFloat
    public var lineCount: Int
    public var isCentered: Bool

    public init(text: String, box: CGRect, lineHeight: CGFloat, lineCount: Int, isCentered: Bool) {
        self.text = text
        self.box = box
        self.lineHeight = lineHeight
        self.lineCount = lineCount
        self.isCentered = isCentered
    }
}

/// Joins wrapped lines into paragraphs, ordered top to bottom.
public func groupParagraphs(_ lines: [TextLine]) -> [Paragraph] {
    let sorted = lines.sorted { ($0.box.minY, $0.box.minX) < ($1.box.minY, $1.box.minX) }
    var groups: [[TextLine]] = []
    for line in sorted {
        // Side-by-side columns can leave several paragraphs open; take the nearest.
        let nearest = groups.indices
            .filter { continues(groups[$0].last!, with: line) }
            .min { gap(groups[$0].last!, line) < gap(groups[$1].last!, line) }
        if let nearest {
            groups[nearest].append(line)
        } else {
            groups.append([line])
        }
    }
    return groups.map { paragraph($0, among: sorted) }
}

private func tolerance(_ a: TextLine, _ b: TextLine) -> CGFloat {
    0.4 * max(a.box.height, b.box.height)
}

private func gap(_ upper: TextLine, _ lower: TextLine) -> CGFloat {
    lower.box.minY - upper.box.maxY
}

private func sharesLeftEdge(_ a: TextLine, _ b: TextLine) -> Bool {
    abs(a.box.minX - b.box.minX) <= tolerance(a, b)
}

private func sharesCenter(_ a: TextLine, _ b: TextLine) -> Bool {
    abs(a.box.midX - b.box.midX) <= tolerance(a, b)
}

private func continues(_ upper: TextLine, with lower: TextLine) -> Bool {
    let h = max(upper.box.height, lower.box.height)
    return h <= 1.35 * min(upper.box.height, lower.box.height)
        && gap(upper, lower) >= -0.3 * h
        && gap(upper, lower) <= 0.9 * h
        && (sharesLeftEdge(upper, lower) || sharesCenter(upper, lower)
            || hangs(lower, under: upper, within: 2 * h))
        && !startsListItem(lower.text)
        // Lines of code are separate statements. Last, because it is the slowest check.
        && (shouldTranslate(upper.text) || shouldTranslate(lower.text))
}

/// Whether the line is indented under a list item, as the item's wrapped text is.
private func hangs(_ lower: TextLine, under upper: TextLine, within limit: CGFloat) -> Bool {
    let indent = lower.box.minX - upper.box.minX
    return indent >= 0 && indent <= limit && startsListItem(upper.text)
}

/// Starts with a bullet, or with a number such as "1." or "2)". A longer number can be a year that
/// ends a sentence, and "–" is a dash inside one.
func startsListItem(_ text: String) -> Bool {
    text.prefixMatch(of: #/[•◦▪‣]|[-*]\s|\d{1,2}[.)]\s/#) != nil
}

private func paragraph(_ group: [TextLine], among all: [TextLine]) -> Paragraph {
    let first = group[0]
    var text = first.text
    for line in group.dropFirst() {
        // Browsers break lines at hyphens that are already in the text, so the hyphen stays.
        let splitsWord = text.hasSuffix("-") && line.text.first?.isLowercase == true
        text += (splitsWord ? "" : " ") + line.text
    }

    let pairs = zip(group, group.dropFirst())
    let isCentered = group.count > 1
        ? pairs.allSatisfy(sharesCenter) && !pairs.allSatisfy(sharesLeftEdge)
        // `all` includes the line itself, so one match means no other line shares the edge.
        : all.count { sharesLeftEdge(first, $0) } == 1

    return Paragraph(
        text: text,
        box: group.dropFirst().reduce(first.box) { $0.union($1.box) },
        lineHeight: group.reduce(0) { $0 + $1.box.height } / CGFloat(group.count),
        lineCount: group.count,
        isCentered: isCentered
    )
}
