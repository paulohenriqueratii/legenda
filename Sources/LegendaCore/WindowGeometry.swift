#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// A window frame measured from the top-left of the primary screen, as AppKit places it: from the
/// primary screen's bottom-left. `primaryScreenHeight` is that screen's height in points. The
/// primary screen is `NSScreen.screens[0]`, not `NSScreen.main`, which is the one with keyboard focus.
public func appKitFrame(fromTopLeft frame: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
    CGRect(x: frame.minX, y: primaryScreenHeight - frame.maxY,
           width: frame.width, height: frame.height)
}

/// A box from the text reader (0 to 1, origin bottom-left) in points from the window's top-left.
public func windowBox(fromNormalized box: CGRect, windowSize: CGSize) -> CGRect {
    CGRect(x: box.minX * windowSize.width, y: (1 - box.maxY) * windowSize.height,
           width: box.width * windowSize.width, height: box.height * windowSize.height)
}

/// Whether any one of the windows above overlaps more than 2% of the target.
public func isCovered(_ target: CGRect, by windowsAbove: [CGRect]) -> Bool {
    let area = target.width * target.height
    return windowsAbove.contains {
        let overlap = target.intersection($0)
        // Times 50 rather than 0.02 of the area, so that exactly 2% is not rounded.
        return !overlap.isNull && overlap.width * overlap.height * 50 > area
    }
}
