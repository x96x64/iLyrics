import Testing
import Foundation
import TimelineCore
import LyricsScreenCore

struct RepeatedEmphasisTests {
    let m = WordMotion.measured
    /// A timed line of original synthetic words; each word is (text, duration in tenths of a second).
    static func line(
        _ words: [(String, Int64)], japanese: Bool = false, gap: Int64 = 1, motion: WordMotion?
    ) -> ParagraphInput {
        var events: [AppearanceEvent] = []
        var start = 0
        var clock: Int64 = 10
        for (word, tenths) in words {
            let length = word.utf16.count
            events.append(
                AppearanceEvent(
                    start: start, length: length, begin: ParagraphTime(clock, 10),
                    end: ParagraphTime(clock + tenths, 10), verticalEvent: nil))
            start += length + (japanese ? 0 : 1)
            clock += tenths + gap
        }
        let text = words.map(\.0).joined(separator: japanese ? "" : " ")
        return .suppliedTimed(text: text, japanese: japanese, events: events, motion: motion)
    }
    func decide(
        _ lines: [[(String, Int64)]], japanese: Bool = false, gap: Int64 = 1, motion: WordMotion? = nil
    ) -> [Set<Int>] {
        let motion = motion ?? m
        return motion.repeatedEmphasis(in: lines.map { Self.line($0, japanese: japanese, gap: gap, motion: motion) })
    }
    @Test func repeatedPhraseIsEmphasizedConsistently() {
        let lines: [[(String, Int64)]] = [
            [("we", 3), ("float", 13)], [("we", 3), ("float", 9)], [("we", 3), ("float", 7)],
        ]
        #expect(decide(lines) == [[1], [1], [1]])
    }
    @Test func occurrenceBelowTheRatioOfTheLongestIsNotEmphasized() {
        // The default ratio of 0.2 puts the limit at 0.26 s for a longest occurrence of 1.3 s.
        #expect(decide([[("we", 3), ("float", 13)], [("we", 3), ("float", 2)]]) == [[1], []])
        #expect(decide([[("we", 3), ("float", 13)], [("we", 3), ("float", 3)]]) == [[1], [1]])
    }
    @Test func differentPrecedingWordsFormDifferentGroups() {
        let lines: [[(String, Int64)]] = [[("we", 3), ("float", 13)], [("you", 3), ("float", 9)]]
        #expect(decide(lines) == [[1], []])
        // Only two preceding words are part of the key, and a shorter context is a different group.
        let long: [[(String, Int64)]] = [
            [("a", 3), ("b", 3), ("c", 3), ("float", 13)], [("z", 3), ("b", 3), ("c", 3), ("float", 9)],
            [("c", 3), ("float", 9)],
        ]
        #expect(decide(long) == [[3], [3], []])
    }
    @Test func caseAndPunctuationAreNormalized() {
        let lines: [[(String, Int64)]] = [[("We,", 3), ("Float!", 13)], [("we", 3), ("float", 9)]]
        #expect(decide(lines) == [[1], [1]])
    }
    @Test func groupWithoutQualifyingOccurrenceStaysPlain() {
        #expect(decide([[("we", 3), ("float", 11)], [("we", 3), ("float", 9)]]) == [[], []])
    }
    @Test func letterCapStillApplies() {
        #expect(decide([[("we", 3), ("floating", 13)], [("we", 3), ("floating", 9)]]) == [[], []])
    }
    @Test func lineLevelSpansAreExcluded() {
        let lines: [[(String, Int64)]] = [[("we float", 13)], [("we float", 9)]]
        #expect(decide(lines) == [[], []])
    }
    @Test func finalOnlyIsRespected() {
        var motion = m
        motion.emphasisFinalOnly = true
        let lines: [[(String, Int64)]] = [[("float", 13), ("on", 3)], [("float", 9), ("on", 3)]]
        #expect(decide(lines, motion: motion) == [[], []])
        let final: [[(String, Int64)]] = [[("on", 3), ("float", 13)], [("on", 3), ("float", 9)]]
        #expect(decide(final, motion: motion) == [[1], [1]])
    }
    @Test func ratioZeroOrNilDisablesPropagation() throws {
        var off = m
        off.emphasisRepeatRatio = 0
        var none = m
        none.emphasisRepeatRatio = nil
        let lines: [[(String, Int64)]] = [[("we", 3), ("float", 13)], [("we", 3), ("float", 9)]]
        // Without propagation only the directly qualifying occurrence remains.
        #expect(decide(lines, motion: off) == [[1], []] && decide(lines, motion: none) == [[1], []])
        #expect(throws: ScreenError.self) {
            try WordMotion(
                edge: 30, lift: 0, liftTime: 0.1, emphasisDuration: 1, emphasisScale: 1, emphasisLift: 0,
                emphasisGlow: 0, glowRadius: 0, release: 0.1, emphasisRepeatRatio: 1.5)
        }
        #expect(m.emphasisRepeatRatio == 0.2)
    }
    @Test func oldEncodingWithoutRatioStillDecodes() throws {
        var data = try JSONSerialization.jsonObject(with: JSONEncoder().encode(m)) as! [String: Any]
        data.removeValue(forKey: "emphasisRepeatRatio")
        let decoded = try JSONDecoder().decode(WordMotion.self, from: JSONSerialization.data(withJSONObject: data))
        #expect(decoded.emphasisRepeatRatio == nil)
    }
    @Test func oneWordPerLineEvenWhenTwoWordsExceedTheThreshold() {
        // Both words last at least 1.2 s; the longer one wins, and the later one on a tie.
        #expect(decide([[("we", 3), ("float", 14), ("down", 13)]]) == [[1]])
        #expect(decide([[("we", 3), ("float", 13), ("down", 13)]]) == [[2]])
    }
    @Test func identicalLinesDecideAlikeWhenDurationsFlip() {
        // Both words of every line are candidates; the pattern's sums tie, so the later index is preferred, also in the
        // first line where "go" is the longer word.
        let lines: [[(String, Int64)]] = [
            [("go", 9), ("home", 8)], [("go", 8), ("home", 9)], [("go", 13), ("home", 13)],
        ]
        #expect(decide(lines) == [[1], [1], [1]])
    }
    @Test func shortFillerNeverDisplacesTheHeldWord() {
        // "let it be, yeah": the held "be" is a propagated candidate in the second line, and "yeah" lasts 0.9 s.
        let lines: [[(String, Int64)]] = [
            [("let", 3), ("it", 3), ("be,", 13), ("yeah", 9)], [("let", 3), ("it", 3), ("be,", 5), ("yeah", 9)],
        ]
        #expect(decide(lines) == [[2], [2]])
    }
    @Test func longFillerAfterAPauseLongerThanTheHeldWordIsChosen() {
        let lines: [[(String, Int64)]] = [
            [("let", 3), ("it", 3), ("be,", 13), ("yeah", 4)], [("let", 3), ("it", 3), ("be,", 8), ("yeah", 14)],
        ]
        #expect(decide(lines, gap: 2) == [[2], [3]])
    }
    @Test func tailWordIsNeverEmphasized() {
        // A candidate that is not the longest word of the line is still the only emphasized one.
        let lines: [[(String, Int64)]] = [[("we", 3), ("float", 8), ("oh", 5)], [("we", 3), ("float", 8), ("oh", 5)]]
        #expect(decide(lines) == [[1], [1]])
    }
    @Test func decidedFlagMakesTheSetAuthoritative() {
        var input = Self.line([("we", 3), ("float", 20)], motion: m)
        let end = Time(3)
        #expect(!input.evaluate(end).spans[1].glyphs.isEmpty)
        input.emphasisDecided = true
        #expect(input.evaluate(end).spans[1].glyphs.isEmpty)
        input.repeatedEmphasis = [0]
        #expect(!input.evaluate(end).spans[0].glyphs.isEmpty)
        #expect(input.adapted(to: .native).emphasisDecided)
    }
    @Test func addedEmphasisIsLimitedPerLineNotPerParagraph() {
        let reference = Self.line([("we", 3), ("float", 13)], motion: m)
        let text = "we float\nwe float"
        func event(_ start: Int, _ length: Int, _ begin: Int64, _ end: Int64) -> AppearanceEvent {
            AppearanceEvent(
                start: start, length: length, begin: ParagraphTime(begin, 10), end: ParagraphTime(end, 10),
                verticalEvent: nil)
        }
        let events = [event(0, 2, 10, 13), event(3, 5, 14, 23), event(9, 2, 40, 43), event(12, 5, 44, 53)]
        let two = ParagraphInput.suppliedTimed(text: text, japanese: false, events: events, motion: m)
        #expect(m.repeatedEmphasis(in: [reference, two]) == [[1], [1, 3]])
    }
    @Test func japaneseSpansParticipateLikeWords() {
        let lines: [[(String, Int64)]] = [[("青", 3), ("い", 13)], [("青", 3), ("い", 9)]]
        #expect(decide(lines, japanese: true) == [[1], [1]])
        #expect(decide([[("さくら", 13)], [("さくら", 9)]], japanese: true) == [[], []])
    }
    @Test func propagatedSnapshotsAreDeterministicInAnyOrder() {
        let lines: [[(String, Int64)]] = [[("we", 3), ("float", 13)], [("we", 3), ("float", 9)]]
        let sets = decide(lines)
        var inputs = lines.map { Self.line($0, motion: m) }
        for i in inputs.indices { inputs[i].repeatedEmphasis = sets[i] }
        // The second line's word runs 1.4 to 2.3 s; it is emphasized at its end although shorter than 1.2 s.
        let end = Time(23, 10)
        #expect(!inputs[1].evaluate(end).spans[1].glyphs.isEmpty)
        #expect(inputs[1].evaluate(end).spans[0].glyphs.isEmpty)
        let times = [Time(5), Time(23, 10), Time(1), Time(15, 10), Time(23, 10)]
        let forward = times.map { inputs[1].evaluate($0) }
        let backward = times.reversed().map { inputs[1].evaluate($0) }.reversed()
        #expect(forward == Array(backward))
        #expect(inputs[1].adapted(to: .native).repeatedEmphasis == sets[1])
    }
    @Test func heldWordCarriesItsConnectedLineFinalTail() {
        // The held word and its tail last 0.8 + 0.1 + 0.5 s; the word alone is shorter than 1.2 s. Only the held word
        // is emphasized.
        #expect(decide([[("sun", 8), ("oh", 5)]]) == [[0]])
        #expect(decide([[("sun", 5), ("oh", 6)]]) == [[0]])
        #expect(decide([[("sun", 5), ("oh", 5)]]) == [[]])
    }
    @Test func connectedLineFinalFillerNeverDisplacesTheHeldWord() {
        // A line-final filler that the alignment stretched through unwritten vocalization lasts 1.3 s, so it is no
        // tail and forms a candidate of its own, but it is sung connected to the held word and cannot displace it.
        let lines: [[(String, Int64)]] = [
            [("let", 3), ("it", 1), ("be", 9), ("yeah", 4)], [("let", 3), ("it", 1), ("be", 9), ("yeah", 4)],
            [("let", 3), ("it", 1), ("be", 9), ("yeah", 13)],
        ]
        #expect(decide(lines) == [[2], [2], [2]])
    }
    @Test func fillerAfterARealPauseStillWinsWhenLonger() {
        // The same lines with a pause of 0.2 s between words: the long filler starts after a real pause, so it wins.
        let lines: [[(String, Int64)]] = [
            [("let", 3), ("it", 1), ("be", 12), ("yeah", 4)], [("let", 3), ("it", 1), ("be", 12), ("yeah", 4)],
            [("let", 3), ("it", 1), ("be", 12), ("yeah", 15)],
        ]
        #expect(decide(lines, gap: 2) == [[2], [2], [3]])
    }
    @Test func longConnectedRunIsNotATail() {
        // A connected word before a sustained final word is ordinary singing, not a held word with a tail.
        #expect(decide([[("we", 3), ("float", 13)]]) == [[1]])
        #expect(decide([[("sun", 8), ("oh", 7)]]) == [[]])
    }
    @Test func tailWithAPauseDoesNotCount() {
        #expect(decide([[("sun", 8), ("oh", 5)]], gap: 2) == [[]])
        #expect(decide([[("sun", 8), ("oh", 5)]], gap: 1) == [[0]])
    }
    @Test func tailNotReachingTheLineEndDoesNotCount() {
        // A pause before the last span breaks the tail even when the first gap is short.
        let input = Self.line([("sun", 8), ("oh", 3), ("yes", 2)], motion: m)
        #expect(m.repeatedEmphasis(in: [input]) == [[0]])
        let broken = ParagraphInput.suppliedTimed(
            text: "sun oh yes", japanese: false,
            events: [
                AppearanceEvent(
                    start: 0, length: 3, begin: ParagraphTime(10, 10), end: ParagraphTime(18, 10), verticalEvent: nil),
                AppearanceEvent(
                    start: 4, length: 2, begin: ParagraphTime(19, 10), end: ParagraphTime(24, 10), verticalEvent: nil),
                AppearanceEvent(
                    start: 7, length: 3, begin: ParagraphTime(30, 10), end: ParagraphTime(33, 10), verticalEvent: nil),
            ], motion: m)
        #expect(m.repeatedEmphasis(in: [broken]) == [[]])
        // A held word followed by the rest of a sentence on the next line is unaffected.
        let split = ParagraphInput.suppliedTimed(
            text: "sun\noh", japanese: false,
            events: [
                AppearanceEvent(
                    start: 0, length: 3, begin: ParagraphTime(10, 10), end: ParagraphTime(18, 10), verticalEvent: nil),
                AppearanceEvent(
                    start: 4, length: 2, begin: ParagraphTime(19, 10), end: ParagraphTime(24, 10), verticalEvent: nil),
            ], motion: m)
        #expect(m.repeatedEmphasis(in: [split]) == [[]])
    }
    @Test func tailOverTheLetterCapDoesNotCount() {
        #expect(decide([[("sun", 8), ("ohhhhhhh", 5)]]) == [[]])
        #expect(decide([[("sun", 8), ("ohhhhhh", 5)]]) == [[0]])
    }
    @Test func tailDoesNotCountTowardTheRatioTest() {
        // The ratio compares own durations: "float" alone lasts 0.2 s, under 0.2 times 1.3 s, although with its tail
        // it lasts 0.2 + 0.1 + 0.5 s.
        let lines: [[(String, Int64)]] = [[("we", 3), ("float", 13)], [("we", 3), ("float", 2), ("oh", 5)]]
        #expect(decide(lines) == [[1], []])
    }
}
