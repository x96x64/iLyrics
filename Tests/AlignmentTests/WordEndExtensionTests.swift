import Testing

@testable import AlignmentCore

struct WordEndExtensionTests {
    /// Original synthetic activity: 20 ms frames, reference 0 dB so the offset threshold is -20 dB.
    static let loud = -5.0, quiet = -60.0
    func row(_ intervals: [[Int]], line: [Int]? = nil) -> LineAlignment {
        var r = LineAlignment(
            id: 0, text: "a b c", alignmentText: "a b c", proposal: nil,
            estimate: line ?? [intervals[0][0], intervals.last![1]],
            flags: [], support: nil, similarity: nil, words: nil,
            wordEstimates: intervals.enumerated().map {
                WordSpan(startUTF16: $0.offset * 2, lengthUTF16: 1, interval: $0.element)
            }, onsetTrim: nil, offsetExtension: nil)
        r.estimate = line ?? [intervals[0][0], intervals.last![1]]
        return r
    }
    /// Frames [0, 100) at 20 ms: active up to `until` microseconds, then quiet.
    func level(activeUntil until: Int, frames: Int = 100) -> [Double] {
        (0..<frames).map { $0 * 20_000 < until ? Self.loud : Self.quiet }
    }
    func ends(_ r: LineAlignment) -> [Int] { r.wordEstimates!.map { $0.interval[1] } }

    @Test func extensionStopsWhereTheActivityDrops() {
        var r = row([[0, 400_000], [1_000_000, 1_200_000]])
        VocalRules.extendWordEnds(&r, level: level(activeUntil: 700_000), reference: 0)
        #expect(ends(r) == [700_000, 1_200_000])
    }
    @Test func continuousActivityEndsTheWordAtTheNextBegin() {
        var r = row([[0, 400_000], [1_000_000, 1_200_000]])
        VocalRules.extendWordEnds(&r, level: level(activeUntil: 5_000_000), reference: 0)
        #expect(ends(r) == [1_000_000, 1_200_000])
    }
    @Test func silenceKeepsTheForcedEnd() {
        var r = row([[0, 400_000], [1_000_000, 1_200_000]])
        VocalRules.extendWordEnds(&r, level: level(activeUntil: 0), reference: 0)
        #expect(ends(r) == [400_000, 1_200_000])
    }
    @Test func theWordNeverCrossesTheNextBeginOrTheLineOffset() {
        var r = row([[0, 400_000], [1_000_000, 1_200_000], [1_200_000, 1_500_000]], line: [0, 1_500_000])
        VocalRules.extendWordEnds(&r, level: level(activeUntil: 9_000_000), reference: 0)
        #expect(ends(r) == [1_000_000, 1_200_000, 1_500_000])
        var short = row([[0, 400_000], [1_000_000, 1_200_000]], line: [0, 800_000])
        VocalRules.extendWordEnds(&short, level: level(activeUntil: 9_000_000), reference: 0)
        #expect(ends(short)[0] == 800_000)
    }
    @Test func theLastWordKeepsItsEnd() {
        var r = row([[0, 400_000], [1_000_000, 1_200_000]], line: [0, 2_000_000])
        VocalRules.extendWordEnds(&r, level: level(activeUntil: 9_000_000), reference: 0)
        #expect(ends(r)[1] == 1_200_000)
    }
    @Test func missingActivityLeavesWordsUnlessBridgingIsRequested() {
        var kept = row([[0, 400_000], [1_000_000, 1_200_000]])
        VocalRules.extendWordEnds(&kept, level: [], reference: 0)
        #expect(ends(kept) == [400_000, 1_200_000])
        var bridged = row([[0, 400_000], [1_000_000, 1_200_000]])
        VocalRules.extendWordEnds(&bridged, level: [], reference: 0, bridgesWithoutActivity: true)
        #expect(ends(bridged) == [1_000_000, 1_200_000])
    }
    @Test func japaneseUnitsKeepTheirForcedEndWhenBridgingIsOff() {
        let units = [
            JapaneseUnit(startUTF16: 0, lengthUTF16: 1, labels: ["今"]),
            JapaneseUnit(startUTF16: 1, lengthUTF16: 1, labels: ["日"]),
        ]
        let spans = [[10, 20], [40, 50]]
        let off = japaneseWordProposals(
            units, labelUnits: [0, 1], indices: [0, 1], spans: spans, duration: 10_000_000, bridgesAlignedUnits: false)
        let on = japaneseWordProposals(
            units, labelUnits: [0, 1], indices: [0, 1], spans: spans, duration: 10_000_000)
        #expect(off.map(\.interval) == [[200_000, 400_000], [800_000, 1_000_000]])
        #expect(on.map(\.interval) == [[200_000, 800_000], [800_000, 1_000_000]])
        var r = row(off.map(\.interval))
        VocalRules.extendWordEnds(&r, level: level(activeUntil: 600_000), reference: 0)
        #expect(ends(r) == [600_000, 1_000_000])
    }
}
