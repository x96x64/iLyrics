import Testing

@testable import AlignmentCore

/// Open boundary blanks on synthetic emissions: label 0 is blank, 1 and 2 are the lyric letters, and 3 stands for
/// sung material missing from the lyrics.
struct BoundaryBlankTests {
    /// Two frames of label 1, ten frames of unlisted singing, then two frames of label 2. During the unlisted frames,
    /// label 1 scores slightly better than blank, so a closed path stretches the first line over them.
    private func emissions() -> [[Double]] {
        func frame(_ best: Int, first: Double = -5) -> [Double] {
            (0..<4).map { $0 == best ? 0 : ($0 == 1 ? first : -5) }
        }
        return [frame(1), frame(1)] + Array(repeating: frame(3, first: -4), count: 10) + [frame(2), frame(2)]
    }

    @Test func closedPathStretchesTheFirstLine() throws {
        let spans = try #require(try ctcPath(emissions(), targets: [1, 2]))
        #expect(spans == [[0, 12], [12, 14]])
    }

    @Test func openBoundaryAbsorbsUnlistedSinging() throws {
        let spans = try #require(try ctcPath(emissions(), targets: [1, 2], openBlanks: [1], openPenalty: 1))
        #expect(spans == [[0, 2], [12, 14]])
    }

    @Test func penaltyAboveTheDeficitKeepsTheClosedPath() throws {
        let spans = try #require(try ctcPath(emissions(), targets: [1, 2], openBlanks: [1], openPenalty: 4.5))
        #expect(spans == [[0, 12], [12, 14]])
    }

    @Test func englishBoundariesPrecedeLineSeparators() {
        let targets = TextTargets(tokens: ["A", "|", "B", "|", "C", "D"], owners: [0, 0, 0, nil, 1, 1])
        #expect(lineBoundaryBlanks(targets) == [0, 3, 6])
    }

    @Test func japaneseBoundariesFollowOwnerChanges() {
        let targets = TextTargets(tokens: ["a", "i", "u", "e"], owners: [0, 0, 1, 2])
        #expect(lineBoundaryBlanks(targets) == [0, 2, 3, 4])
    }
}
