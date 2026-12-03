import Testing

@testable import AlignmentCore

/// Lyric-error detection on synthetic evidence: label 0 is blank, 1 is the word separator, 2 to 4 are "a", "b", "c".
struct LyricChecksTests {
    private let frame = 20_000

    private func row(
        _ id: Int, text: String = "abc abc", estimate: [Int]?, support: Double? = -1, similarity: Double? = 0.9,
        flags: [String] = []
    ) -> LineAlignment {
        LineAlignment(
            id: id, text: text, alignmentText: text, proposal: nil, estimate: estimate, flags: flags,
            support: support, similarity: similarity, words: nil, wordEstimates: nil, onsetTrim: nil,
            offsetExtension: nil)
    }

    /// 600 frames (12 s). Frames in `active` are loud and spell "abc abc ..."; the others are silent and blank.
    private func evidence(active: [Range<Int>], japanese: Bool = false) -> AlignmentEvidence {
        var level = [Double](repeating: -60, count: 600)
        var emissions = [[Double]](repeating: [0, -9, -9, -9, -9], count: 600)
        for range in active {
            for f in range {
                level[f] = 0
                let k = f % 10
                let best = k < 3 ? 2 : k < 6 ? 3 : k < 9 ? 4 : 1
                emissions[f] = (0..<5).map { $0 == best ? 0 : -9 }
            }
        }
        return AlignmentEvidence(
            emissions: emissions, level: level, reference: 0,
            vocabulary: ["_": 0, "|": 1, "a": 2, "b": 3, "c": 4], blank: 0, japanese: japanese)
    }

    private func detect(
        _ rows: [LineAlignment], _ intervals: [[Int]], _ evidence: AlignmentEvidence, skipped: Set<Int> = []
    ) -> [LyricWarning] {
        LyricChecks.detect(
            rows: rows, intervals: Dictionary(uniqueKeysWithValues: zip(rows.map(\.id), intervals)),
            evidence: evidence, skipped: skipped)
    }

    @Test func coveredSingingGivesNoWarning() {
        let rows = [row(0, estimate: [0, 4_000_000])]
        #expect(detect(rows, [[0, 4_000_000]], evidence(active: [0..<200])).isEmpty)
    }

    @Test func uncoveredSingingWithLyricWordsIsAMissingLine() {
        let rows = [row(0, estimate: [0, 4_000_000])]
        let found = detect(rows, [[0, 4_000_000]], evidence(active: [0..<200, 300..<450]))
        #expect(found == [LyricWarning(kind: .missingLine, line: nil, interval: [300 * frame, 450 * frame])])
    }

    @Test func shortUncoveredSingingIsIgnored() {
        let rows = [row(0, estimate: [0, 4_000_000])]
        #expect(detect(rows, [[0, 4_000_000]], evidence(active: [0..<200, 300..<400])).isEmpty)
    }

    @Test func uncoveredSingingWithoutLyricWordsIsIgnored() {
        let rows = [row(0, text: "xyz xyz", estimate: [0, 4_000_000])]
        #expect(detect(rows, [[0, 4_000_000]], evidence(active: [0..<200, 300..<450])).isEmpty)
    }

    @Test func silentLineIsExtra() {
        let rows = [row(0, estimate: [0, 4_000_000]), row(1, estimate: [5_000_000, 9_000_000])]
        let found = detect(rows, [[0, 4_000_000], [5_000_000, 9_000_000]], evidence(active: [0..<200]))
        #expect(found == [LyricWarning(kind: .extraLine, line: 1, interval: [5_000_000, 9_000_000])])
    }

    @Test func poorlySupportedAcceptedLineIsExtra() {
        let rows = [row(0, estimate: [0, 4_000_000], support: -6, similarity: 0.05)]
        let found = detect(rows, [[0, 4_000_000]], evidence(active: [0..<200]))
        #expect(found == [LyricWarning(kind: .extraLine, line: 0, interval: [0, 4_000_000])])
    }

    @Test func repeatedPlacedAndBackgroundLinesAreNotReported() {
        let weak = (support: -6.0, similarity: 0.05)
        let repeated = row(
            0, estimate: [0, 4_000_000], support: weak.support, similarity: weak.similarity,
            flags: ["repeated_occurrence_requires_review"])
        let placed = row(1, estimate: nil, support: weak.support, similarity: weak.similarity)
        let background = row(2, estimate: [0, 4_000_000], support: weak.support, similarity: weak.similarity)
        let intervals = [[0, 4_000_000], [0, 4_000_000], [0, 4_000_000]]
        let found = detect([repeated, placed, background], intervals, evidence(active: [0..<200]), skipped: [2])
        #expect(found.isEmpty)
    }

    @Test func legitimateRepeatedChorusGivesNoWarning() {
        let rows = (0..<3).map { row($0, estimate: [$0 * 4_000_000, $0 * 4_000_000 + 3_900_000]) }
        let intervals = rows.map { $0.estimate! }
        #expect(detect(rows, intervals, evidence(active: [0..<200, 200..<400, 400..<590])).isEmpty)
    }

    private func copies(_ scores: [(Double, Double)], text: String = "abc abc") -> [LineAlignment] {
        scores.enumerated().map { index, score in
            row(
                index, text: text, estimate: nil, support: score.0, similarity: score.1,
                flags: ["repeated_occurrence_requires_review"])
        }
    }

    private func spans(_ count: Int) -> [[Int]] { (0..<count).map { [$0 * 2_800_000, $0 * 2_800_000 + 2_700_000] } }

    @Test func weakCopyBesideASupportedLineIsADuplicate() {
        let rows = copies([(-7, 0.05), (-0.5, 0.9), (-6, 0.1), (-5, 0.2)])
        let found = detect(rows, spans(4), evidence(active: [0..<580]))
        #expect(found.map(\.kind) == [.duplicateLine, .duplicateLine, .duplicateLine])
        #expect(found.map(\.line) == [0, 2, 3])
    }

    @Test func misreadCopyOfAnAdjacentLineIsADuplicate() {
        var rows = copies([(-0.8, 0.8), (-5.5, 0.1)], text: "abc abc abc abc")
        rows[1] = row(1, text: "abc abc abc abd", estimate: nil, support: -5.5, similarity: 0.1)
        let found = detect(rows, spans(2), evidence(active: [0..<280]))
        #expect(found == [LyricWarning(kind: .duplicateLine, line: 1, interval: spans(2)[1])])
    }

    @Test func repeatedLineThatIsSungEveryTimeIsNotADuplicate() {
        let rows = copies([(-0.3, 0.88), (-0.5, 0.84), (-2.2, 0.5), (-3.4, 0.14)])
        #expect(detect(rows, spans(4), evidence(active: [0..<590])).isEmpty)
    }

    @Test func weakCopiesWithoutASupportedOccurrenceAreNotDuplicates() {
        let rows = copies([(-7, 0.05), (-6, 0.1)])
        #expect(detect(rows, spans(2), evidence(active: [0..<280])).isEmpty)
    }

    @Test func weakLineBesideDifferentTextIsNotADuplicate() {
        var rows = copies([(-7, 0.05), (-0.5, 0.9)])
        rows[1] = row(1, text: "cab cab", estimate: nil, support: -0.5, similarity: 0.9)
        #expect(detect(rows, spans(2), evidence(active: [0..<280])).isEmpty)
    }

    @Test func duplicateIsReportedInsteadOfExtra() {
        let rows = [
            row(0, estimate: [0, 4_000_000], support: -7, similarity: 0),
            row(1, estimate: [4_000_000, 8_000_000], support: -0.5, similarity: 0.9),
        ]
        let found = detect(rows, [[0, 4_000_000], [4_000_000, 8_000_000]], evidence(active: [0..<400]))
        #expect(found.map(\.kind) == [.duplicateLine])
    }

    @Test func skippedCopiesAreNotReported() {
        let rows = copies([(-7, 0.05), (-0.5, 0.9)])
        #expect(detect(rows, spans(2), evidence(active: [0..<280]), skipped: [0]).isEmpty)
    }

    @Test func japaneseUsesOnlyActivityRules() {
        let weak = row(0, text: "abc", estimate: [0, 4_000_000], support: -9, similarity: 0)
        #expect(detect([weak], [[0, 4_000_000]], evidence(active: [0..<200], japanese: true)).isEmpty)
        let silent = row(0, text: "abc", estimate: [0, 4_000_000])
        let found = detect([silent], [[0, 4_000_000]], evidence(active: [300..<400], japanese: true))
        #expect(found.map(\.kind) == [.extraLine])
    }

    @Test func timesAreFormattedAsMinutesSecondsAndTenths() {
        #expect(LyricChecks.formatTime(0) == "0:00.0")
        #expect(LyricChecks.formatTime(65_340_000) == "1:05.3")
        #expect(LyricChecks.formatTime(599_960_000) == "10:00.0")
    }
}
