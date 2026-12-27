import LegendaCore
import Testing

private let allTiles = Set(0..<10)

/// Ten tiles, all 0 except those given.
private func frame(_ changed: [Int: UInt64] = [:]) -> [UInt64] {
    (0..<10).map { changed[$0] ?? 0 }
}

/// A detector whose first frame, at 0 s, has settled.
private func settledDetector() -> ChangeDetector {
    var detector = ChangeDetector(tileCount: 10)
    _ = detector.ingest(frame(), at: 0)
    _ = detector.tick(at: 0.25)
    return detector
}

/// A detector where tile 0 has had `reads` textless reads in a row. The last one ends before `reads` s.
private func detectorWithTextlessReads(_ reads: Int) -> ChangeDetector {
    var detector = settledDetector()
    for read in 0..<reads {
        let start = Double(read) + 0.5
        _ = detector.ingest(frame([0: UInt64(read + 1)]), at: start)
        let settled = detector.tick(at: start + 0.25)
        detector.noteRead(settled: settled, tilesWithText: [])
    }
    return detector
}

@Test private func firstFrameSettlesAfterQuarterSecond() {
    var detector = ChangeDetector(tileCount: 10)
    #expect(detector.ingest(frame(), at: 0).isEmpty)
    #expect(detector.moving == allTiles)
    #expect(detector.tick(at: 0.24).isEmpty)
    #expect(detector.tick(at: 0.25) == allTiles)
    #expect(detector.moving.isEmpty)
}

// SCStream sends no frame when nothing changes.
@Test private func settlesOnTickWithoutNewFrame() {
    var detector = settledDetector()
    #expect(detector.ingest(frame([4: 1]), at: 1).isEmpty)
    #expect(detector.moving == [4])
    #expect(detector.tick(at: 1.25) == [4])
    #expect(detector.tick(at: 2).isEmpty)
}

@Test private func unchangedFrameLetsTimePass() {
    var detector = settledDetector()
    _ = detector.ingest(frame([4: 1]), at: 1)
    #expect(detector.ingest(frame([4: 1]), at: 1.25) == [4])
    #expect(detector.tick(at: 1.5).isEmpty)
}

@Test private func movingTileDoesNotDelayOthers() {
    var detector = ChangeDetector(tileCount: 10)
    var settled: Set<Int> = []
    for step in 0...5 {
        settled.formUnion(detector.ingest(frame([0: UInt64(step)]), at: Double(step) * 0.1))
    }
    #expect(settled == allTiles.subtracting([0]))
    #expect(detector.moving == [0])
}

@Test private func changeRestartsTheWait() {
    var detector = ChangeDetector(tileCount: 10)
    _ = detector.ingest(frame(), at: 0)
    _ = detector.ingest(frame([0: 1]), at: 0.2)
    #expect(detector.tick(at: 0.25) == allTiles.subtracting([0]))
    #expect(detector.tick(at: 0.44).isEmpty)
    #expect(detector.tick(at: 0.45) == [0])
}

// 0.35 - 0.1 is slightly under 0.25 as a Double.
@Test private func roundingDoesNotDelaySettling() {
    var detector = ChangeDetector(tileCount: 10)
    _ = detector.ingest(frame(), at: 0.1)
    #expect(detector.tick(at: 0.35) == allTiles)
}

@Test private func textlessTileGoesQuiet() {
    var twice = detectorWithTextlessReads(2)
    _ = twice.ingest(frame([0: 9]), at: 5)
    #expect(twice.tick(at: 5.25) == [0])

    var thrice = detectorWithTextlessReads(3)
    _ = thrice.ingest(frame([0: 9]), at: 5)
    #expect(thrice.tick(at: 5.25).isEmpty)
    #expect(thrice.moving == [0])
}

// Answer feedback can appear where the mascot was.
@Test private func quietTileIsStillReadAfterOneSecond() {
    var detector = detectorWithTextlessReads(3)
    _ = detector.ingest(frame([0: 9]), at: 5)
    #expect(detector.tick(at: 5.99).isEmpty)
    #expect(detector.tick(at: 6) == [0])
}

@Test private func newScreenWakesQuietTiles() {
    var detector = detectorWithTextlessReads(3)
    _ = detector.ingest(frame([0: 9, 1: 9, 2: 9]), at: 5)
    #expect(detector.tick(at: 5.25) == [0, 1, 2])
    // The count starts again, so the next change is not quiet either.
    detector.noteRead(settled: [0], tilesWithText: [])
    _ = detector.ingest(frame([0: 10, 1: 9, 2: 9]), at: 6)
    #expect(detector.tick(at: 6.25) == [0])
}

@Test private func smallChangeDoesNotWakeQuietTiles() {
    var detector = detectorWithTextlessReads(3)
    _ = detector.ingest(frame([0: 9, 1: 9]), at: 5)
    #expect(detector.tick(at: 5.25) == [1])
}

@Test private func readingTextWakesQuietTile() {
    var detector = detectorWithTextlessReads(3)
    detector.noteRead(settled: [], tilesWithText: [0])
    _ = detector.ingest(frame([0: 9]), at: 5)
    #expect(detector.tick(at: 5.25) == [0])
}

@Test private func textBreaksTheRunOfTextlessReads() {
    var detector = detectorWithTextlessReads(2)
    detector.noteRead(settled: [0], tilesWithText: [0])
    detector.noteRead(settled: [0], tilesWithText: [])
    _ = detector.ingest(frame([0: 9]), at: 5)
    #expect(detector.tick(at: 5.25) == [0])
}

@Test private func onlySettledTilesCountAsTextless() {
    var detector = settledDetector()
    for _ in 0..<3 { detector.noteRead(settled: [1], tilesWithText: []) }
    _ = detector.ingest(frame([0: 1, 1: 1]), at: 1)
    #expect(detector.tick(at: 1.25) == [0])
}
