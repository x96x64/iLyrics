import Testing
import Foundation
@testable import AlignmentCore

/// Japanese alignment units of original text.
struct JapaneseUnitTests {
    let vocabulary = Set("今日名前はまだない2".map(String.init))
    func words(_ s: String, _ pairs: [(String, String)]) -> [(range: Range<String.Index>, reading: String)] {
        pairs.map { (s.range(of: $0.0)!, $0.1) }
    }

    @Test func knownCharactersAreUnitsAndUnknownWordsUseReadings() throws {
        // Natsume Soseki, "Wagahai wa neko de aru" (1905), chapter 1; public domain.
        let line = "名前はまだ無い"
        let units = try japaneseUnits(line, vocabulary: vocabulary, words: words(line, [("無い", "ない")]))
        #expect(units.map(\.labels) == [["名"], ["前"], ["は"], ["ま"], ["だ"], ["な", "い"]])
        #expect(units.last!.startUTF16 == 5 && units.last!.lengthUTF16 == 2)
    }

    @Test func latinRunsAreInterpolatedAndKnownDigitsAligned() throws {
        let line = "Good morning 2 今日"
        let units = try japaneseUnits(line, vocabulary: vocabulary, words: [])
        #expect(units.map(\.labels) == [[], [], ["2"], ["今"], ["日"]])
        #expect(units[0].lengthUTF16 == 4 && units[1].lengthUTF16 == 7)
    }

    @Test func latinUnitsTakeTheGapBetweenAlignedNeighbours() {
        let units = [
            JapaneseUnit(startUTF16: 0, lengthUTF16: 1, labels: ["今"]),
            JapaneseUnit(startUTF16: 1, lengthUTF16: 4, labels: []),
            JapaneseUnit(startUTF16: 5, lengthUTF16: 1, labels: ["日"]),
        ]
        let words = japaneseWordProposals(
            units, labelUnits: [0, 2], indices: [0, 1], spans: [[10, 20], [40, 50]], duration: 10_000_000)
        #expect(words.map(\.interval) == [[200_000, 400_000], [400_000, 800_000], [800_000, 1_000_000]])
    }

    @Test func linesOfOnlyLatinWordsHaveNoLabels() throws {
        let source = try LyricSource(Data("Yeah\n今日\n".utf8))
        let targets = try japaneseTextTargets(source, vocabulary: vocabulary) { _ in [] }
        #expect(targets.tokens == ["今", "日"] && targets.owners == [1, 1])
        #expect(targets.japaneseUnits?[0]?.map(\.labels) == [[]])
    }
    @Test func leadingLatinWordsStartBeforeTheFirstAlignedCharacter() {
        let text = "I love 今日"
        let units = [
            JapaneseUnit(startUTF16: 0, lengthUTF16: 1, labels: []),
            JapaneseUnit(startUTF16: 2, lengthUTF16: 4, labels: []),
            JapaneseUnit(startUTF16: 7, lengthUTF16: 1, labels: ["今"]),
            JapaneseUnit(startUTF16: 8, lengthUTF16: 1, labels: ["日"]),
        ]
        let words = japaneseWordProposals(
            units, labelUnits: [2, 3], indices: [0, 1], spans: [[100, 110], [115, 125]], duration: 10_000_000,
            bounds: [1_000_000, 9_000_000], text: text)
        // "I" and "love" (its final "e" silent) are one estimated syllable each, 450 ms apiece before 2 s, whatever
        // the pace of the aligned characters.
        #expect(words[0].interval == [1_100_000, 1_550_000] && words[1].interval == [1_550_000, 2_000_000])
        // The first character's fill continues until the next character begins.
        #expect(words[2].interval == [2_000_000, 2_300_000] && words[3].interval == [2_300_000, 2_500_000])
    }
}
