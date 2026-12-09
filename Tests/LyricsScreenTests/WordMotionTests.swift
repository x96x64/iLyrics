import Testing
import Foundation
import CoreGraphics
import TimelineCore
import LyricsScreenCore
import LyricsScreenMac

struct WordMotionTests {
    let m = WordMotion.measured
    /// Measured motion without lift, so that equal fronts give equal pixels.
    var still: WordMotion {
        var motion = m
        motion.lift = 0
        return motion
    }
    static func input(_ motion: WordMotion?) -> ParagraphInput {
        // Original fixture: a short word followed by a sustained word.
        .suppliedTimed(
            text: "Mother Mary", japanese: false,
            events: [
                AppearanceEvent(
                    start: 0, length: 7, begin: ParagraphTime(1), end: ParagraphTime(13, 10), verticalEvent: nil),
                AppearanceEvent(
                    start: 7, length: 4, begin: ParagraphTime(14, 10), end: ParagraphTime(34, 10), verticalEvent: nil),
            ], motion: motion)
    }
    @Test func plainLiftIsCriticallyDampedFromTheOnset() {
        // Measured: A = 6.03 px, tau = 0.250 s, onset delay 7 ms; layout pixels equal capture pixels.
        #expect(m.lift == 6.03 && m.liftTime == 0.25 && WordMotion.liftDelay == 0.007)
        #expect(m.liftOffset(begin: 1, at: 1) == 0 && m.liftOffset(begin: 1, at: 1.007) == 0)
        #expect(m.liftOffset(begin: 1, at: 0.5) == 0)
        let x = 1.0
        #expect(abs(m.liftOffset(begin: 1, at: 1.007 + 0.25) - m.lift * (1 - 2 * exp(-x))) < 1e-12)
        #expect(abs(m.liftOffset(begin: 1, at: 1.007 + 0.5) - m.lift * (1 - 3 * exp(-2))) < 1e-12)
        // Monotonic rise without overshoot, and it persists long after the word ends.
        let samples = stride(from: 1.0, through: 9, by: 0.05).map { m.liftOffset(begin: 1, at: $0) }
        #expect(zip(samples, samples.dropFirst()).allSatisfy { $0 <= $1 } && samples.allSatisfy { $0 <= m.lift })
        #expect(abs(m.liftOffset(begin: 1, at: 10) - m.lift) < 1e-9)
        #expect(m.liftOffset(begin: 1, at: 2.3) == m.liftOffset(begin: 1, at: 2.3))
    }
    @Test func emphasisThresholdAndRangeAreValidated() {
        #expect(!m.qualifies(begin: 0, end: 0.5) && m.qualifies(begin: 0, end: 2))
        #expect(m.qualifies(begin: 0, end: 0.5, propagated: true) && !m.qualifies(begin: 1, end: 1, propagated: true))
        #expect(throws: ScreenError.self) {
            try WordMotion(
                edge: -1, lift: 0, liftTime: 0.1, emphasisDuration: 1, emphasisScale: 1, emphasisLift: 0,
                emphasisGlow: 0, glowRadius: 0, release: 0.1)
        }
    }
    @Test func snapshotsCarryLiftScaleAndGlow() throws {
        let i = Self.input(m)
        try i.validate()
        let s = i.evaluate(Time(34, 10))
        #expect(s.spans[0].glyphs.isEmpty && s.spans[0].scale == 1 && s.spans[0].glow == 0)
        #expect(abs(s.spans[0].displacement + m.lift) < 0.01)
        #expect(s.spans[1].glyphs.count == 4 && s.spans[1].glyphs.allSatisfy(\.isLetter))
        #expect(s.spans[1].scale > 1 && s.spans[1].glow > 0 && s.spans[1].glow <= m.emphasisGlow)
        let time = m.waveTime(begin: 1.4, end: 3.4, index: 3, count: 4)
        #expect(abs(s.spans[1].glyphs[3].lift - m.waveLift(since: 3.4 - time)) < 1e-12)
        #expect(abs(s.spans[1].displacement + m.liftOffset(begin: 1.4, at: 3.4)) < 1e-9)
        #expect(Self.input(nil).evaluate(Time(34, 10)).spans[1].scale == 1)
        #expect(throws: ScreenError.self) {
            try ParagraphInput(text: "A\nB", events: [], paragraphStyle: .latinStatic, motion: m).validate()
        }
    }
    @Test func softFillIsExactAtEndpointsAndDeterministic() throws {
        let moving = try ParagraphLayout(Self.input(m))
        let hard = try ParagraphLayout(Self.input(nil))
        // Before any word begins, output equals the hard wipe; afterwards both words are filled.
        let before = try moving.raw(Time(1, 2))
        let hardBefore = try hard.raw(Time(1, 2))
        #expect(before == hardBefore)
        let mid = try moving.raw(Time(115, 100))
        let again = try moving.raw(Time(115, 100))
        let hardMid = try hard.raw(Time(115, 100))
        #expect(mid == again && mid != hardMid)
        // A partially filled word contains intermediate alpha from the soft edge.
        let alphas = Set(stride(from: 3, to: mid.count, by: 4).map { mid[$0] })
        #expect(alphas.count > 20)
    }
    @Test func shortWordsFillOverTheSmoothingWindow() throws {
        // A 20-ms word: without smoothing it is full 30 ms after it begins; with it, it is still filling.
        var instant = m
        instant.smoothing = 0
        func input(_ motion: WordMotion) -> ParagraphInput {
            .suppliedTimed(
                text: "I know you", japanese: false,
                events: [
                    AppearanceEvent(
                        start: 0, length: 2, begin: ParagraphTime(1), end: ParagraphTime(12, 10), verticalEvent: nil),
                    AppearanceEvent(
                        start: 2, length: 5, begin: ParagraphTime(12, 10), end: ParagraphTime(122, 100),
                        verticalEvent: nil),
                    AppearanceEvent(
                        start: 7, length: 3, begin: ParagraphTime(13, 10), end: ParagraphTime(2), verticalEvent: nil),
                ], motion: motion)
        }
        let smooth = try ParagraphLayout(input(m))
        let hard = try ParagraphLayout(input(instant))
        let t = Time(123, 100)
        #expect(try smooth.raw(t) != hard.raw(t))
        // Long before and after every word, smoothing changes nothing.
        let early = try smooth.raw(Time(1, 2))
        let earlyHard = try hard.raw(Time(1, 2))
        let late = try smooth.raw(Time(3))
        let lateHard = try hard.raw(Time(3))
        #expect(early == earlyHard && late == lateHard)
        #expect(throws: ScreenError.self) {
            try WordMotion(
                edge: 30, lift: 0, liftTime: 0.1, emphasisDuration: 1, emphasisScale: 1, emphasisLift: 0,
                emphasisGlow: 0, glowRadius: 0, release: 0.1, smoothing: 2)
        }
    }
    /// Two words of 1 s each; the second begins `gap` seconds after the first ends at 2 s.
    func twoWords(gap: Time, motion: WordMotion? = nil) -> ParagraphInput {
        let nextBegin = Time(2) + gap
        return .suppliedTimed(
            text: "Mother Mary", japanese: false,
            events: [
                AppearanceEvent(
                    start: 0, length: 7, begin: ParagraphTime(1), end: ParagraphTime(2), verticalEvent: nil),
                AppearanceEvent(
                    start: 7, length: 4, begin: ParagraphTime(nextBegin.numerator, nextBegin.denominator),
                    end: ParagraphTime(nextBegin.numerator + nextBegin.denominator, nextBegin.denominator),
                    verticalEvent: nil),
            ], motion: motion ?? m)
    }
    /// Two words of the given texts, the first lasting `first` seconds from 1 s and the second `second` seconds.
    static func pair(_ a: String, _ b: String, first: Time, second: Time, motion: WordMotion) -> ParagraphInput {
        let split = (a as NSString).length + 1
        let firstEnd = Time(1) + first
        let secondBegin = firstEnd + Time(1)
        return .suppliedTimed(
            text: "\(a) \(b)", japanese: false,
            events: [
                AppearanceEvent(
                    start: 0, length: split, begin: ParagraphTime(1),
                    end: ParagraphTime(firstEnd.numerator, firstEnd.denominator), verticalEvent: nil),
                AppearanceEvent(
                    start: split, length: (b as NSString).length,
                    begin: ParagraphTime(secondBegin.numerator, secondBegin.denominator),
                    end: ParagraphTime(
                        (secondBegin + second).numerator, (secondBegin + second).denominator),
                    verticalEvent: nil),
            ], motion: motion)
    }
    @Test func sustainedWordsAreEmphasizedAtAnyPosition() throws {
        // Two 2-second short words: the mid-line one is emphasized as well as the final one.
        let input = Self.pair("Come", "now", first: Time(2), second: Time(2), motion: m)
        try input.validate()
        let s = input.evaluate(Time(3))
        #expect(!s.spans[0].glyphs.isEmpty && s.spans[0].glow > 0)
        #expect(s.spans[1].scale == 1 && s.spans[1].glow == 0)
        #expect(!input.evaluate(Time(6)).spans[1].glyphs.isEmpty)
        var finalOnly = m
        finalOnly.emphasisFinalOnly = true
        let kept = Self.pair("Come", "now", first: Time(2), second: Time(2), motion: finalOnly)
        #expect(kept.evaluate(Time(3)).spans[0].glyphs.isEmpty && !kept.evaluate(Time(6)).spans[1].glyphs.isEmpty)
    }
    @Test func emphasisThresholdIsHalfOpenAtTheDuration() {
        #expect(m.emphasisDuration == 1.3)
        #expect(!m.qualifies(begin: 0, end: 1.29) && m.qualifies(begin: 0, end: 1.3))
        let at = Self.pair("Come", "now", first: Time(1301, 1000), second: Time(1), motion: m)
        let below = Self.pair("Come", "now", first: Time(1299, 1000), second: Time(1), motion: m)
        #expect(!at.evaluate(Time(2301, 1000)).spans[0].glyphs.isEmpty)
        #expect(below.evaluate(Time(2299, 1000)).spans[0].glyphs.isEmpty)
    }
    @Test func letterCapCountsLettersOnly() {
        #expect(m.emphasisMaxLetters == 7)
        func emphasized(_ word: String) -> Bool {
            !Self.pair(word, "x", first: Time(2), second: Time(1), motion: m).evaluate(Time(3)).spans[0].glyphs.isEmpty
        }
        #expect(emphasized("seventh") && !emphasized("eighthly"))
        #expect(emphasized("\"sevens,\"") && !emphasized("don't-go-away!") && emphasized("it's..."))
        var uncapped = m
        uncapped.emphasisMaxLetters = nil
        var zero = m
        zero.emphasisMaxLetters = 0
        for motion in [uncapped, zero] {
            let input = Self.pair("eighthly", "x", first: Time(2), second: Time(1), motion: motion)
            #expect(!input.evaluate(Time(3)).spans[0].glyphs.isEmpty)
        }
        #expect(throws: ScreenError.self) {
            try WordMotion(
                edge: 30, lift: 0, liftTime: 0.1, emphasisDuration: 1, emphasisScale: 1, emphasisLift: 0,
                emphasisGlow: 0, glowRadius: 0, release: 0.1, emphasisMaxLetters: -1)
        }
    }
    @Test func lineLevelSpanIsNeverEmphasized() {
        // A whole line as one span holds several words and is not a sustained word.
        let line = ParagraphInput.suppliedTimed(
            text: "Mother Mary", japanese: false,
            events: [
                AppearanceEvent(
                    start: 0, length: 11, begin: ParagraphTime(1), end: ParagraphTime(5), verticalEvent: nil)
            ], motion: m)
        #expect(line.evaluate(Time(5)).spans[0].scale == 1)
    }
    @Test func emphasisIsDeterministicAcrossEvaluationOrder() {
        let input = Self.pair("Come", "now", first: Time(2), second: Time(2), motion: m)
        let times = [Time(3), Time(5), Time(7, 2), Time(3)]
        let forward = times.map { input.evaluate($0) }
        let backward = times.reversed().map { input.evaluate($0) }.reversed()
        #expect(forward == Array(backward))
    }
    @Test func defaultMinimumPauseIsNamedAndMeasuredMotionUsesIt() {
        #expect(WordMotion.defaultMinimumPause == 0.15 && m.minimumPause == 0.15)
        #expect(throws: ScreenError.self) {
            try WordMotion(
                edge: 30, lift: 0, liftTime: 0.1, emphasisDuration: 1, emphasisScale: 1, emphasisLift: 0,
                emphasisGlow: 0, glowRadius: 0, release: 0.1, minimumPause: -1)
        }
    }
    @Test func gapShorterThanMinimumPauseIsBridged() throws {
        // A 0.1 s gap: the front runs on to the next begin at 2.1 s, unlike a front that ends at 2 s (minimumPause 0).
        var plain = still
        plain.minimumPause = 0
        let bridged = try ParagraphLayout(twoWords(gap: Time(1, 10), motion: still))
        let paused = try ParagraphLayout(twoWords(gap: Time(1, 10), motion: plain))
        // The bridged word is still filling at 1.9 s, where a front that ends at 2 s has finished sooner.
        #expect(try bridged.raw(Time(19, 10)) != paused.raw(Time(19, 10)))
        #expect(try bridged.raw(Time(2)) != paused.raw(Time(2)))
    }
    @Test func longerGapHoldsTheFrontAtThePreviousWordEnd() throws {
        // A 1 s gap: from just after the word end until the next begin the picture does not change, and the
        // smoothing window does not carry the next word's ramp into the hold.
        let layout = try ParagraphLayout(twoWords(gap: Time(1), motion: still))
        let held = try layout.raw(Time(21, 10))
        for t in [Time(5, 2), Time(29, 10), Time(299, 100), Time(2999, 1000)] {
            #expect(try layout.raw(t) == held)
        }
        #expect(try layout.raw(Time(31, 10)) != held)
        // The same holds for a gap just at the minimum pause.
        let edge = try ParagraphLayout(twoWords(gap: Time(15, 100), motion: still))
        let edgeHeld = try edge.raw(Time(211, 100))
        #expect(try edge.raw(Time(2149, 1000)) == edgeHeld)
    }
    @Test func boundariesAreHalfOpenAndRandomAccessIsDeterministic() throws {
        let layout = try ParagraphLayout(twoWords(gap: Time(1), motion: still))
        let times = [Time(2), Time(3), Time(29, 10), Time(4), Time(1)]
        let first = try times.map { try layout.raw($0) }
        let again = try ParagraphLayout(twoWords(gap: Time(1), motion: still))
        // Evaluate in reverse order on a fresh layout: no previous-frame state may matter.
        let second = try times.reversed().map { try again.raw($0) }.reversed()
        #expect(first == Array(second))
        // Just before the next begin the front is exactly at the hold; the centered smoothing window may lead
        // only from the begin itself, so a later time has moved on.
        #expect(try layout.raw(Time(2999, 1000)) == layout.raw(Time(29, 10)))
        #expect(try layout.raw(Time(31, 10)) != layout.raw(Time(3)))
        // The line end is reached and held once the smoothing window has passed the last word end.
        #expect(try layout.raw(Time(41, 10)) == layout.raw(Time(5)))
    }
    @Test func japaneseAndLineLevelSpansUseTheSamePause() throws {
        let line = ParagraphInput.suppliedTimed(
            text: "Mother Mary", japanese: false,
            events: [
                AppearanceEvent(
                    start: 0, length: 11, begin: ParagraphTime(1), end: ParagraphTime(2), verticalEvent: nil)
            ], motion: still)
        let layout = try ParagraphLayout(line)
        #expect(try layout.raw(Time(21, 10)) == layout.raw(Time(5)))
        let japanese = ParagraphInput.suppliedTimed(
            text: "さくら", japanese: true,
            events: [
                AppearanceEvent(
                    start: 0, length: 2, begin: ParagraphTime(1), end: ParagraphTime(2), verticalEvent: nil),
                AppearanceEvent(
                    start: 2, length: 1, begin: ParagraphTime(3), end: ParagraphTime(4), verticalEvent: nil),
            ], motion: still)
        let jp = try ParagraphLayout(japanese)
        #expect(try jp.raw(Time(21, 10)) == jp.raw(Time(2999, 1000)))
    }
    @Test func lineLevelSpansAreNeverEmphasized() {
        let line = ParagraphInput.suppliedTimed(
            text: "Mother Mary", japanese: false,
            events: [
                AppearanceEvent(
                    start: 0, length: 11, begin: ParagraphTime(1), end: ParagraphTime(4), verticalEvent: nil)
            ], motion: m)
        #expect(line.evaluate(Time(4)).spans[0].glyphs.isEmpty && line.evaluate(Time(4)).spans[0].glow == 0)
    }
}
