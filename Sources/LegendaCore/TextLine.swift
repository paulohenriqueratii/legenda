#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// One line of text read from the window, in points from the window's top-left corner.
public struct TextLine: Equatable, Sendable {
    public var text: String
    public var box: CGRect
    public var confidence: Float

    public init(text: String, box: CGRect, confidence: Float) {
        self.text = text
        self.box = box
        self.confidence = confidence
    }
}
