import Foundation
import Testing

@testable import AlignmentCore

/// Segmental re-placement of low-confidence runs on synthetic emissions: label 0 is blank, 1...26 are A...Z, 27 is the
/// apostrophe and 28 the word separator. Every token of a line is sung for three frames.
struct SegmentalPlacementTests {
    static let texts = ["ab cd", "ef gh", "ij kl", "mn op", "qr st", "uv wx", "yz ab"]
    static let vocabulary: [String: Int] = {
        var v = ["<pad>": 0, "'": 27, "|": 28]
        for (k, c) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ".enumerated() { v[String(c)] = k + 1 }
        return v
    }()

    struct Scene {
        var rows: [LineAlignment]
        var source: LyricSource
        var targets: TextTargets
        var emissions: [[Double]]
        var starts: [Int]
    }

    /// Each line follows the previous one after `gaps[line]` frames; lines in `silent` have no evidence.
    static func scene(gaps: [Int], silent: Set<Int> = [], flagged: Set<Int>, frames: Int) throws -> Scene {
        let source = try LyricSource(Data(texts.joined(separator: "\n\n").utf8))
        let targets = try textTargets(source)
        var emissions = [[Double]](repeating: (0..<29).map { $0 == 0 ? -0.05 : -8 }, count: frames)
        var starts = [Int]()
        var rows = [LineAlignment]()
        var cursor = 0
        for line in source.lines {
            cursor += gaps[line.id]
            starts.append(cursor)
            let begin = cursor
            for k in targets.tokens.indices where targets.owners[k] == line.id {
                if !silent.contains(line.id) {
                    let label = vocabulary[targets.tokens[k]]!
                    for f in cursor..<cursor + 3 {
                        emissions[f] = (0..<29).map { $0 == label ? -0.05 : ($0 == 0 ? -6 : -8) }
                    }
                }
                cursor += 3
            }
            rows.append(
                LineAlignment(
                    id: line.id, text: line.text, alignmentText: line.alignmentText,
                    proposal: nil, estimate: [begin * gridMicroseconds, cursor * gridMicroseconds],
                    flags: flagged.contains(line.id) ? ["repeated_occurrence_requires_review"] : [], support: nil,
                    similarity: nil, words: nil, wordEstimates: nil, onsetTrim: nil, offsetExtension: nil))
        }
        return Scene(rows: rows, source: source, targets: targets, emissions: emissions, starts: starts)
    }

    static func run(_ scene: Scene, level: [Double]? = nil) -> [LineAlignment] {
        var rows = scene.rows
        SegmentalPlacement.replace(
            &rows, source: scene.source, emissions: scene.emissions, targets: scene.targets,
            vocabulary: vocabulary, blank: 0, level: level ?? [Double](repeating: 0, count: scene.emissions.count),
            reference: 0)
        return rows
    }

    /// A stretched, late placement such as the ordinary path gives in sustained material.
    static func stretched(_ scene: Scene, line: Int, offset: Int, length: Int) -> Scene {
        var copy = scene
        copy.rows[line].estimate = [
            (scene.starts[line] + offset) * gridMicroseconds, (scene.starts[line] + offset + length) * gridMicroseconds,
        ]
        return copy
    }

    @Test func anchoredRunReturnsToTheSungSpan() throws {
        var scene = try Self.scene(gaps: [10, 10, 10, 40, 40, 10, 10], flagged: [3, 4], frames: 400)
        scene = Self.stretched(scene, line: 3, offset: 60, length: 100)
        scene = Self.stretched(scene, line: 4, offset: 80, length: 120)
        let rows = Self.run(scene)
        for line in [3, 4] {
            let start = try #require(rows[line].estimate)[0]
            #expect(abs(start - scene.starts[line] * gridMicroseconds) <= 40_000)
            #expect(rows[line].flags.contains(SegmentalPlacement.flag))
            #expect(rows[line].wordEstimates?.count == 2)
        }
        #expect(rows[3].estimate![1] <= rows[4].estimate![0])
        #expect(rows[2] == scene.rows[2] && rows[5] == scene.rows[5])
    }

    @Test func durationPriorStopsALineFromReachingAStrayPeak() throws {
        var scene = try Self.scene(gaps: [10, 10, 10, 10, 10, 200, 10], silent: [3, 4], flagged: [3, 4], frames: 500)
        // The last letter of line 3 ("p") is heard once, 70 frames after the line's slot begins.
        scene.emissions[scene.starts[3] + 70] = (0..<29).map { $0 == 16 ? -0.05 : -8 }
        let rows = Self.run(scene)
        // Firm lines sing four letters in fifteen frames, so a line may last at most three times as long.
        for line in [3, 4] {
            let e = try #require(rows[line].estimate)
            #expect((e[1] - e[0]) / gridMicroseconds <= 45)
        }
    }

    @Test func runAfterTheLastFirmLineStaysBeforeTheFinalActiveRegionEnds() throws {
        let scene = try Self.scene(gaps: [10, 10, 10, 10, 10, 20, 20], silent: [5, 6], flagged: [5, 6], frames: 800)
        let lastActive = 500
        let level = (0..<800).map { $0 < lastActive ? 0.0 : -100.0 }
        let rows = Self.run(scene, level: level)
        let end = try #require(rows[6].estimate)[1]
        let tolerance = SegmentalPlacement.edgeToleranceFrames * gridMicroseconds
        #expect(end <= lastActive * gridMicroseconds + tolerance)
        #expect(rows[5].estimate![1] <= rows[6].estimate![0])
    }

    @Test func introWithNonLyricActivityLeavesTheFirstLinesAlone() throws {
        // Frames 5...60 are active (an instrument), silence follows, and singing begins at frame 400.
        var scene = try Self.scene(gaps: [400, 10, 10, 10, 10, 10, 10], flagged: [0, 1], frames: 700)
        let level = (0..<700).map { ($0 >= 5 && $0 < 60) || $0 >= 400 ? 0.0 : -100.0 }
        scene = Self.stretched(scene, line: 0, offset: 0, length: 90)
        let rows = Self.run(scene, level: level)
        #expect(rows[0] == scene.rows[0] && rows[1] == scene.rows[1])
    }

    @Test func japaneseTargetsAreLeftUntouched() throws {
        var scene = try Self.scene(gaps: [10, 10, 10, 40, 40, 10, 10], flagged: [3, 4], frames: 400)
        scene.targets = TextTargets(
            tokens: scene.targets.tokens, owners: scene.targets.owners, units: nil, japaneseUnits: [:])
        scene = Self.stretched(scene, line: 3, offset: 60, length: 100)
        #expect(Self.run(scene) == scene.rows)
    }

    @Test func tooFewFirmLinesLeaveTheRowsAlone() throws {
        let scene = try Self.scene(gaps: [10, 10, 10, 40, 40, 10, 10], flagged: [0, 1, 2, 3, 4], frames: 400)
        #expect(Self.run(scene) == scene.rows)
    }

    @Test func placementIsDeterministic() throws {
        let scene = Self.stretched(
            try Self.scene(gaps: [10, 10, 10, 40, 40, 10, 10], flagged: [3, 4], frames: 400),
            line: 3, offset: 60, length: 100)
        #expect(Self.run(scene) == Self.run(scene))
    }
}
