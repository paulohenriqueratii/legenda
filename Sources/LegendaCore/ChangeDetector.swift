import Foundation

/// Textless reads in a row after which a tile is quiet.
private let readsBeforeQuiet = 3

/// How long a quiet tile must stay unchanged. It is still read, because text can appear in it.
private let quietSettle: TimeInterval = 1.0

/// Absorbs rounding, so that 0.35 - 0.1 counts as 0.25.
private let timeTolerance: TimeInterval = 1e-9

/// Says which tiles of the captured window have stopped changing, and so are worth reading.
/// A tile that keeps turning out to have no text goes quiet and waits longer, so that
/// an animation does not cause constant re-reading.
public struct ChangeDetector: Sendable {
    private let tileCount: Int
    private let settle: TimeInterval
    private var hashes: [UInt64]?
    private var changedAt: [TimeInterval]
    private var textlessReads: [Int]

    /// Tiles that have changed and not yet settled.
    public private(set) var moving: Set<Int> = []

    /// Tiles that have changed since they were last read. What was read there may be out of date.
    public private(set) var unread: Set<Int> = []

    public init(tileCount: Int, settle: TimeInterval = 0.25) {
        self.tileCount = tileCount
        self.settle = settle
        changedAt = Array(repeating: 0, count: tileCount)
        textlessReads = Array(repeating: 0, count: tileCount)
    }

    /// Takes the tile hashes of a new frame and returns the tiles that just settled.
    public mutating func ingest(_ hashes: [UInt64], at time: TimeInterval) -> Set<Int> {
        precondition(hashes.count == tileCount, "Expected one hash per tile")
        // Every tile of the first frame counts as changed.
        let changed = (0..<tileCount).filter { self.hashes?[$0] != hashes[$0] }
        self.hashes = hashes
        for tile in changed {
            changedAt[tile] = time
            moving.insert(tile)
            unread.insert(tile)
        }
        // A change of 15% or more is a new screen, where nothing is known to be textless.
        if changed.count * 100 >= tileCount * 15 {
            textlessReads = Array(repeating: 0, count: tileCount)
        }
        return tick(at: time)
    }

    /// Returns the tiles that just settled. Call this when no new frame arrives.
    public mutating func tick(at time: TimeInterval) -> Set<Int> {
        let settled = moving.filter { tile in
            let wait = textlessReads[tile] >= readsBeforeQuiet ? quietSettle : settle
            return time - changedAt[tile] >= wait - timeTolerance
        }
        moving.subtract(settled)
        return settled
    }

    /// Records what reading the settled tiles found. `frameTime` is the time of the frame that was
    /// read. A tile that has changed since then stays unread, even if it has settled again.
    public mutating func noteRead(settled: Set<Int>, tilesWithText: Set<Int>, frameTime: TimeInterval) {
        for tile in settled.subtracting(moving) where changedAt[tile] <= frameTime {
            unread.remove(tile)
        }
        for tile in settled.subtracting(tilesWithText) {
            textlessReads[tile] += 1
        }
        for tile in tilesWithText {
            textlessReads[tile] = 0
        }
    }
}
