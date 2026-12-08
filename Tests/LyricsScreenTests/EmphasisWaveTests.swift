import Testing
import Foundation
import CoreGraphics
import TimelineCore
import LyricsScreenCore
import LyricsScreenMac

/// The wave constants are measured on native captures (capture pixels equal layout pixels); the Japanese wave is
/// inferred by analogy and the release after a word is synthetic.
struct EmphasisWaveTests {
    let m = WordMotion.measured
    static func word(
        _ text: String, begin: Int64 = 1, end: Int64 = 3, japanese: Bool = false, motion: WordMotion = .measured
    ) -> ParagraphInput {
        let length = text.utf16.count
        let events = [
            AppearanceEvent(
                start: 0, length: length, begin: ParagraphTime(begin), end: ParagraphTime(end), verticalEvent: nil),
            AppearanceEvent(
                start: length + (japanese ? 0 : 1), length: 1, begin: ParagraphTime(end), end: ParagraphTime(end + 1),
                verticalEvent: nil),
        ]
        return .suppliedTimed(
            text: text + (japanese ? "x" : " x"), japanese: japanese, events: events, motion: motion)
    }
    @Test func waveTimesFollowTheMeasuredFit() {
        // Duration 1.2 s, four letters: T0 = 0.083 + 0.208 * 1.2, delta = 0.451 * 1.2 / 4 + 0.021.
        let t0 = 0.083 + 0.208 * 1.2
        let delta = 0.451 * 1.2 / 4 + 0.021
        for k in 0..<4 {
            #expect(abs(m.waveTime(begin: 5, end: 6.2, index: k, count: 4) - (5 + t0 + Double(k) * delta)) < 1e-12)
        }
        #expect(m.waveTime(begin: 5, end: 6.2, index: 3, count: 4) > m.waveTime(begin: 5, end: 6.2, index: 2, count: 4))
    }
    @Test func glyphLiftPeaksAboveTheSettleAndSettlesWithoutUndershoot() {
        let samples = stride(from: -0.3, through: 4, by: 0.001).map { (u: $0, lift: m.waveLift(since: $0)) }
        let peak = samples.max { $0.lift < $1.lift }!
        // The fitted constants peak at 8.83 px (single measured words near 9.2 px) and settle at 6.03 px.
        #expect(abs(peak.lift - 8.83) < 0.02 && abs(peak.u - 0.706) < 0.01)
        #expect(m.waveLift(since: -0.3) == 0 && m.waveLift(since: -0.057) == 0)
        #expect(samples.filter { $0.u > peak.u }.allSatisfy { $0.lift >= m.lift - 1e-9 })
        #expect(abs(m.waveLift(since: 20) - m.lift) < 1e-9)
    }
    @Test func glyphScalePeaksOnceAndReturnsToOne() {
        let samples = stride(from: -0.5, through: 6, by: 0.001).map { (u: $0, scale: m.waveScale(since: $0)) }
        let peak = samples.max { $0.scale < $1.scale }!
        #expect(abs(peak.scale - m.emphasisScale) < 1e-4 && abs(peak.u - (0.611 - 0.103)) < 0.002)
        #expect(m.waveScale(since: -0.103) == 1 && m.waveScale(since: -1) == 1)
        #expect(abs(m.waveScale(since: 30) - 1) < 1e-9 && samples.allSatisfy { $0.scale >= 1 })
    }
    @Test func shortEmphasizedWordsReachTheFullGlowByTheirEnd() {
        // A 0.6 s word compresses the 0.45 s delay and 1 s rise in proportion.
        let scale = 0.6 / 1.45
        #expect(m.glowStrength(begin: 1, end: 1.6, at: 1 + 0.45 * scale) == 0)
        #expect(m.glowStrength(begin: 1, end: 1.6, at: 1.3) > 0)
        #expect(m.glowStrength(begin: 1, end: 1.6, at: 1.6) == 1)
        #expect(abs(m.glowStrength(begin: 1, end: 1.6, at: 1.6 + m.release) - exp(-1)) < 1e-12)
        #expect(m.glowStrength(begin: 1, end: 1, at: 1.2) == 0)
    }

    @Test func glowRisesMonotonicallyFromTheDelayAndReleasesAfterTheWord() {
        #expect(m.glowStrength(begin: 1, end: 3, at: 1.449) == 0 && m.glowStrength(begin: 1, end: 3, at: 1.45) == 0)
        let rise = stride(from: 1.4, through: 3, by: 0.01).map { m.glowStrength(begin: 1, end: 3, at: $0) }
        #expect(zip(rise, rise.dropFirst()).allSatisfy { $0 <= $1 })
        #expect(m.glowStrength(begin: 1, end: 3, at: 2.45) == 1 && m.glowStrength(begin: 1, end: 3, at: 3) == 1)
        #expect(abs(m.glowStrength(begin: 1, end: 3, at: 3 + m.release) - exp(-1)) < 1e-12)
    }
    @Test func punctuationFollowsThePlainLiftAlone() throws {
        let input = Self.word("\"Hi,\"")
        try input.validate()
        let t = 2.0
        let glyphs = input.evaluate(Time(2)).spans[0].glyphs
        #expect(glyphs.map(\.isLetter) == [false, true, true, false, false])
        let plain = m.liftOffset(begin: 1, at: t)
        for g in glyphs where !g.isLetter {
            #expect(g.lift == plain && g.scale == 1 && g.glow == 0)
        }
        // Only the two letters count: the wave runs over n = 2, and the first letter is index 0.
        let first = m.waveLift(since: t - m.waveTime(begin: 1, end: 3, index: 0, count: 2))
        let second = m.waveLift(since: t - m.waveTime(begin: 1, end: 3, index: 1, count: 2))
        #expect(glyphs[1].lift == first && glyphs[2].lift == second)
        #expect(glyphs[1].scale > 1 && glyphs[1].glow > 0)
        // The punctuation cluster of a word without letters is never emphasized.
        #expect(Self.word("...").evaluate(Time(2)).spans[0].glyphs.isEmpty)
    }
    @Test func japaneseCharactersFormTheWaveByAnalogy() {
        let two = [
            AppearanceEvent(start: 0, length: 3, begin: ParagraphTime(1), end: ParagraphTime(3), verticalEvent: nil),
            AppearanceEvent(start: 3, length: 1, begin: ParagraphTime(3), end: ParagraphTime(4), verticalEvent: nil),
        ]
        let input = ParagraphInput.suppliedTimed(text: "さくらよ", japanese: true, events: two, motion: m)
        let s = input.evaluate(Time(2))
        #expect(s.spans[0].glyphs.count == 3 && s.spans[0].glyphs.allSatisfy(\.isLetter) && s.spans[1].glyphs.isEmpty)
        let lifts = s.spans[0].glyphs.map(\.lift)
        #expect(lifts[0] > lifts[1] && lifts[1] > lifts[2])
        // A Japanese span with a punctuation mark: 「、」 take no part in the wave.
        let marked = Self.word("「さ、」", japanese: true).evaluate(Time(2)).spans[0].glyphs
        #expect(marked.map(\.isLetter) == [false, true, false, false])
    }
    @Test func snapshotsAreRandomAccessDeterministic() {
        let input = Self.word("Come")
        let times = [Time(9), Time(14, 10), Time(1), Time(25, 10), Time(14, 10), Time(0), Time(33, 10)]
        let forward = times.map { input.evaluate($0) }
        let backward = times.reversed().map { input.evaluate($0) }.reversed()
        #expect(forward == Array(backward))
        #expect(forward[1] == forward[4])
    }
    /// Alpha-weighted vertical centroid of the ink inside a band of columns.
    static func centroid(_ raw: Data, width: Int, rows: Int, columns: Range<Int>) -> Double {
        var weight = 0.0
        var moment = 0.0
        for y in 0..<rows {
            for x in columns {
                let a = Double(raw[(y * width + x) * 4 + 3])
                weight += a
                moment += a * Double(y)
            }
        }
        return weight > 0 ? moment / weight : .nan
    }
    @Test func firstGlyphLeadsTheLastEarlyInTheWord() throws {
        // A propagated 0.5 s word: before 0.45 s there is no glow, so the centroid shift is the lift alone.
        var input = ParagraphInput.suppliedTimed(
            text: "Come", japanese: false,
            events: [
                AppearanceEvent(
                    start: 0, length: 4, begin: ParagraphTime(1), end: ParagraphTime(3, 2), verticalEvent: nil)
            ], motion: m)
        input.repeatedEmphasis = [0]
        let layout = try ParagraphLayout(input)
        let width = input.canvasWidth
        let height = input.canvas.height
        let early = try layout.raw(Time(14, 10))
        let late = try layout.raw(Time(8))
        // The ink of the settled word: the left and the right fifth of its extent hold the first and the last glyph.
        var minX = width
        var maxX = 0
        for y in 0..<height {
            for x in 0..<width where late[(y * width + x) * 4 + 3] > 200 {
                minX = min(minX, x)
                maxX = max(maxX, x)
            }
        }
        let band = (maxX - minX) / 5
        #expect(band > 20)
        func drop(_ columns: Range<Int>) -> Double {
            Self.centroid(early, width: width, rows: height, columns: columns)
                - Self.centroid(late, width: width, rows: height, columns: columns)
        }
        // Early, the first glyph has risen nearly to its settled height and the last has not left the baseline.
        #expect(drop(minX + band * 4..<maxX + 1) - drop(minX..<minX + band) > 2)
        #expect(try layout.raw(Time(14, 10)) == early)
    }
}
