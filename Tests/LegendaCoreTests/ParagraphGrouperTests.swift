import Foundation
import LegendaCore
import Testing

private func line(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> TextLine {
    TextLine(text: text, box: CGRect(x: x, y: y, width: width, height: height), confidence: 1)
}

/// Makes the box `k` times taller around its center.
private func grown(_ line: TextLine, by k: Double) -> TextLine {
    var result = line
    result.box = line.box.insetBy(dx: 0, dy: -line.box.height * (k - 1) / 2)
    return result
}

// Measured on the real screenshot, inside the Brilliant window.
private let lesson: [TextLine] = [
    line("How can we leverage AI?", 714, 285, 234, 20),
    line("View Cube", 1020, 303, 83, 14),
    line("LLMs are the future!", 1031, 339, 188, 15),
    line("Just ask ChatGPT", 827, 466, 162, 16),
    line("Intro to Language Models", 679, 602, 473, 36),
    line("Lately, it seems like generative AI models like ChatGPT and Midjourney", 677, 677, 632, 18),
    line("are everywhere.", 677, 708, 139, 18),
    line("Understanding what's happening “under the hood” of generative AI", 677, 765, 600, 19),
    line("models will be key to navigating the digital world.", 677, 796, 435, 18),
    line("This course will focus first on language models, then dive into image", 676, 854, 606, 18),
    line("models.", 677, 885, 68, 14),
    line("Continue", 959, 1034, 83, 14),
]

@Test func joinsWrappedLinesOnly() {
    let p = groupParagraphs(lesson)
    #expect(p.count == 9)
    #expect(p.contains { $0.text.hasSuffix("Midjourney are everywhere.") && $0.lineCount == 2 })
    #expect(p.contains { $0.text.hasSuffix("then dive into image models.") })
    #expect(p.contains { $0.text == "Intro to Language Models" && $0.lineCount == 1 })
}

// OCR boxes are taller than the ink. Grow each box around its center.
@Test(arguments: [1.2, 1.35, 1.5]) func toleratesTallerBoxes(_ k: Double) {
    #expect(groupParagraphs(lesson.map { grown($0, by: k) }).count == 9)
}

@Test func joinsHyphenatedWord() {
    let p = groupParagraphs([line("under-", 10, 10, 60, 18), line("standing", 10, 34, 80, 18)])
    #expect(p.map(\.text) == ["understanding"])
}

@Test func keepsHyphenBeforeCapital() {
    let p = groupParagraphs([line("Jean-", 10, 10, 60, 18), line("Paul", 10, 34, 40, 18)])
    #expect(p.map(\.text) == ["Jean- Paul"])
}

@Test func measuresJoinedParagraph() {
    let p = groupParagraphs([line("one", 10, 10, 100, 16), line("two", 12, 34, 120, 18)])
    #expect(p == [Paragraph(text: "one two", box: CGRect(x: 10, y: 10, width: 122, height: 42),
                            lineHeight: 17, lineCount: 2, isCentered: false)])
}

@Test func joinedLinesWithSharedCenterAreCentered() {
    let p = groupParagraphs([line("a longer first line", 100, 10, 200, 18), line("short", 170, 34, 60, 18)])
    #expect(p.map(\.isCentered) == [true])
}

@Test func singleLineIsCenteredWhenNoLineSharesItsLeftEdge() {
    let p = groupParagraphs([
        line("left", 10, 10, 50, 18),
        line("also left", 12, 100, 90, 18),
        line("alone", 300, 200, 50, 18),
    ])
    #expect(p.map(\.isCentered) == [false, false, true])
}

// Side-by-side columns: the third line could continue either one.
@Test func joinsParagraphWithSmallestGap() {
    let p = groupParagraphs([
        line("far", 100, 10, 100, 20),
        line("near", 112, 14, 100, 20),
        line("next", 106, 40, 100, 20),
    ])
    #expect(p.map(\.text) == ["far", "near next"])
}

@Test func inputOrderDoesNotMatter() {
    #expect(groupParagraphs(lesson.reversed()) == groupParagraphs(lesson))
}

@Test func emptyInputGivesNothing() {
    #expect(groupParagraphs([]).isEmpty)
}
