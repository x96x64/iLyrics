import Testing
import Foundation
import TimelineCore
import LyricsScreenCore
import LyricsScreenMac

struct JapaneseWipeTests {
    private func events(_ spans: Int) -> [AppearanceEvent] {
        (0..<spans).map { i in
            AppearanceEvent(
                start: i * 2, length: 2, begin: ParagraphTime(Int64(i)), end: ParagraphTime(Int64(i + 1)),
                verticalEvent: nil)
        }
    }
    @Test func timedJapaneseUsesTheMovingEdgeWipeInsteadOfASoftFade() throws {
        let input = ParagraphInput.suppliedTimed(
            text: "見わたす", japanese: true, events: events(2), motion: .measured)
        #expect(input.appearance == nil && input.motion != nil && input.paragraphStyle == .japaneseTimed)
        try input.validate()
        // Without motion the earlier soft appearance remains.
        #expect(
            ParagraphInput.suppliedTimed(text: "見わたす", japanese: true, events: events(2)).appearance != nil)
        let layout = try ParagraphLayout(input)
        // Half-way through the first span the first glyphs are partly drawn: the rendered image differs from
        // both the unfilled and the completed states, and the evaluation is a pure function of time.
        let start = try layout.raw(Time(0))
        let middle = try layout.raw(Time(1, 2))
        let done = try layout.raw(Time(2))
        #expect(start != middle && middle != done)
        #expect(try layout.raw(Time(1, 2)) == middle)
    }
    @Test func shortJapaneseSpansAreEmphasizedByDurationWhenTheLineHasSeveral() {
        let two = [
            AppearanceEvent(start: 0, length: 2, begin: ParagraphTime(0), end: ParagraphTime(2), verticalEvent: nil),
            AppearanceEvent(start: 2, length: 2, begin: ParagraphTime(2), end: ParagraphTime(3), verticalEvent: nil),
        ]
        let input = ParagraphInput.suppliedTimed(text: "見わたす", japanese: true, events: two, motion: .measured)
        let s = input.evaluate(Time(2))
        #expect(s.spans[0].scale == WordMotion.measured.emphasisScale && s.spans[1].scale == 1)
    }
    @Test func lineOnlyTimingWipesAndASingleJapaneseSpanIsNotEmphasized() throws {
        let single = ParagraphInput.suppliedTimed(
            text: "見わたす", japanese: true,
            events: [
                AppearanceEvent(start: 0, length: 4, begin: ParagraphTime(0), end: ParagraphTime(4), verticalEvent: nil)
            ], motion: .measured)
        let a = try ParagraphLayout(single).raw(Time(1))
        let b = try ParagraphLayout(single).raw(Time(2))
        #expect(a != b)
        for t in [Time(1, 2), Time(3)] {
            let spans = single.evaluate(t).spans
            #expect(spans.allSatisfy { $0.scale == 1 && $0.glow == 0 })
        }
    }
}
