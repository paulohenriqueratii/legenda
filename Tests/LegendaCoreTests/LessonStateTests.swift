#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import LegendaCore
import Testing

private func para(_ text: String, x: CGFloat = 40, y: CGFloat, lineHeight: CGFloat = 20) -> Paragraph {
    Paragraph(text: text, box: CGRect(x: x, y: y, width: 200, height: lineHeight),
              lineHeight: lineHeight, lineCount: 1, isCentered: false)
}

@Test private func newTextNeedsTranslating() {
    var s = LessonState()
    let paragraphs = [para("Question", y: 100), para("Continue", y: 500)]
    let new = s.apply(paragraphs)
    #expect(new == s.blocks)
    #expect(new.map(\.paragraph) == paragraphs)
    #expect(new.allSatisfy { $0.portuguese == nil })
    #expect(Set(new.map(\.id)).count == 2)
}

@Test private func resultIsStored() {
    var s = LessonState()
    let block = s.apply([para("Continue learning", y: 100)])[0]
    let stored = s.setPortuguese("Continue aprendendo", for: block.id)
    #expect(stored)
    #expect(s.blocks.map(\.portuguese) == ["Continue aprendendo"])
}

// The learner taps Continue before the translation returns.
@Test private func lateResultIsRejected() {
    var s = LessonState()
    let old = s.apply([para("Continue learning", y: 100)])[0]
    _ = s.apply([para("A new screen", y: 100)])
    let stored = s.setPortuguese("Continue aprendendo", for: old.id)
    #expect(!stored)
    #expect(s.blocks.allSatisfy { $0.portuguese == nil })
}

@Test private func unchangedTextIsNotTranslatedAgain() {
    var s = LessonState()
    let block = s.apply([para("Continue", y: 100), para("Why?", y: 200)])[0]
    s.setPortuguese("Continuar", for: block.id)
    let before = s.blocks
    // "Why?" still waits for its translation, and is not asked for twice.
    #expect(s.apply(before.map(\.paragraph)).isEmpty)
    #expect(s.blocks == before)
}

@Test private func movedTextKeepsTranslationAndNewBox() {
    var s = LessonState()
    let block = s.apply([para("Continue", y: 180)])[0]
    s.setPortuguese("Continuar", for: block.id)
    let scrolled = para("Continue", y: 100, lineHeight: 24)
    #expect(s.apply([scrolled]).isEmpty)
    #expect(s.blocks.map(\.id) == [block.id])
    #expect(s.blocks.map(\.paragraph) == [scrolled])
    #expect(s.blocks.map(\.portuguese) == ["Continuar"])
}

@Test private func repeatedTextKeepsSeparateBlocks() {
    var s = LessonState()
    let new = s.apply([para("True", y: 100), para("True", y: 200)])
    #expect(new.count == 2)
    #expect(new[0].id != new[1].id)
    s.setPortuguese("first", for: new[0].id)
    s.setPortuguese("second", for: new[1].id)
    // Listed bottom first: the nearest box decides, not the order.
    #expect(s.apply([para("True", y: 205), para("True", y: 105)]).isEmpty)
    #expect(s.blocks.map(\.id) == [new[1].id, new[0].id])
    #expect(s.blocks.map(\.portuguese) == ["second", "first"])
}

@Test private func repeatedTextSideBySideIsMatchedByHorizontalDistance() {
    var s = LessonState()
    let old = s.apply([para("True", x: 40, y: 100), para("True", x: 400, y: 100)])
    // Listed right first.
    #expect(s.apply([para("True", x: 390, y: 100), para("True", x: 50, y: 100)]).isEmpty)
    #expect(s.blocks.map(\.id) == [old[1].id, old[0].id])
}

@Test private func closestPairIsMatchedFirst() {
    var s = LessonState()
    let old = s.apply([para("True", y: 100), para("True", y: 200)])
    // 160 is nearer to 200 than to 100, but 210 is nearer still.
    #expect(s.apply([para("True", y: 160), para("True", y: 210)]).isEmpty)
    #expect(s.blocks.map(\.id) == [old[0].id, old[1].id])
}

@Test private func eachOldBlockIsUsedOnce() {
    var s = LessonState()
    let old = s.apply([para("True", y: 100)])[0]
    s.setPortuguese("Verdadeiro", for: old.id)
    let new = s.apply([para("True", y: 300), para("True", y: 110)])
    #expect(new.map(\.paragraph.box.minY) == [300])
    #expect(s.blocks.map(\.id) == [new[0].id, old.id])
    #expect(s.blocks.map(\.portuguese) == [nil, "Verdadeiro"])
}

@Test private func idsAreNeverReused() {
    var s = LessonState()
    let first = s.apply([para("Continue", y: 100), para("Why?", y: 200)])
    #expect(s.apply([]).isEmpty)
    #expect(s.blocks.isEmpty)
    let again = s.apply([para("Continue", y: 100)])
    #expect(again.count == 1)
    #expect(again[0].id > first.map(\.id).max()!)
    let stored = s.setPortuguese("Continuar", for: first[0].id)
    #expect(!stored)
}
