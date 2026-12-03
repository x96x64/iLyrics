import Testing
import Foundation
import TimelineCore
import LyricsScreenCore
import LyricsScreenMac

struct InactiveTests {
    @Test func boundariesAndInterruptedEvaluation() throws {
        let events = [
            FocusEvent(Time(0), order: 0, paragraph: 0), .init(Time(1), order: 1, paragraph: 1),
            .init(Time(21, 20), order: 2, paragraph: 0),
        ]
        let times = [Time(0), Time(1), Time(21, 20), Time(23, 20), Time(2)]
        let expected = times.map { InactiveTreatment.evaluate($0, paragraph: 0, events: events) }
        #expect(expected[0].opacity == 1 && expected[1].blur == 0)
        #expect(expected.last!.opacity == 1 && expected.last!.blur == 0)
        for i in [4, 1, 3, 0, 2, 1] {
            #expect(InactiveTreatment.evaluate(times[i], paragraph: 0, events: events) == expected[i])
        }
        let left = InactiveTreatment.evaluate(Time(1_049_999, 1_000_000), paragraph: 0, events: events)
        #expect(abs(left.opacity - expected[2].opacity) < 0.0001)
        for i in 0..<360 {
            let value = InactiveTreatment.evaluate(Time(Int64(i), 60), paragraph: 1, events: events)
            #expect(
                (0...12.2).contains(value.blur)
                    && (InactiveTreatment.belowOpacity[4] - 1e-12...1).contains(value.opacity))
            #expect((0...1).contains(value.focus))
        }
    }
    @Test func blurFollowsTheMeasuredDistanceProfileInLayoutPixels() throws {
        // Same-line matching on native iOS 27.2.1 recordings, in layout pixels (equal to native recording pixels).
        let expected: [(Double, Double)] = [(0, 0), (1, 7.5), (2, 10.2), (3, 12.2), (6, 12.2), (-1, 9.5), (-4, 9.5)]
        for (x, sigma) in expected { #expect(abs(InactiveTreatment.blur(distance: x) - sigma) < 1e-9) }
        #expect(abs(InactiveTreatment.blur(distance: 1.5) - 8.85) < 1e-9)
        for x in stride(from: 0.0, through: 5, by: 0.1) {
            #expect(InactiveTreatment.blur(distance: x + 0.1) >= InactiveTreatment.blur(distance: x) - 1e-12)
        }
        // Opacity falls with distance below focus, is constant beyond four lines, and is constant above focus.
        #expect(InactiveTreatment.opacity(distance: 0) == 1)
        for (x, alpha) in [(1.0, 0.33), (2, 0.285), (3, 0.255), (4, 0.225), (9, 0.225), (-1, 0.34), (-3, 0.34)] {
            #expect(abs(InactiveTreatment.opacity(distance: x) - alpha) < 1e-12)
        }
        #expect(abs(InactiveTreatment.opacity(distance: 1.5) - 0.3075) < 1e-12)
        for x in stride(from: 0.0, through: 5, by: 0.1) {
            #expect(InactiveTreatment.opacity(distance: x + 0.1) <= InactiveTreatment.opacity(distance: x) + 1e-12)
        }
    }
    @Test func linesAreBlurredByDistanceFromFocusAndAcrossInterludes() throws {
        let events = [
            FocusEvent(Time(0), order: 0, paragraph: -1), .init(Time(1), order: 1, paragraph: 1),
            .init(Time(4), order: 2, gap: 0), .init(Time(8), order: 3, paragraph: 2),
        ]
        func blur(_ paragraph: Int, _ time: Time) -> Double {
            InactiveTreatment.evaluate(time, paragraph: paragraph, events: events).blur
        }
        // Settled at 3 s with paragraph 1 focused: 0 -> above, 2 -> +1, 3 -> +2, 4 -> +3, 5 -> +4.
        let settled = [blur(0, Time(3)), blur(1, Time(3)), blur(2, Time(3)), blur(3, Time(3)), blur(4, Time(3))]
        #expect(abs(settled[0] - 9.5) < 1e-9 && settled[1] == 0)
        #expect(abs(settled[2] - 7.5) < 1e-9 && abs(settled[3] - 10.2) < 1e-9 && abs(settled[4] - 12.2) < 1e-9)
        // During the interlude (paragraph 1 above the indicator) the next line, paragraph 2, is one line below.
        #expect(abs(blur(1, Time(6)) - 9.5) < 1e-9 && abs(blur(2, Time(6)) - 7.5) < 1e-9)
        #expect(abs(blur(3, Time(6)) - 10.2) < 1e-9)
        // Before any focus, the first line is one line below.
        #expect(abs(blur(0, Time(1, 2)) - 7.5) < 1e-9)
        // A release keeps the distances and puts the released line above focus.
        let released = events + [FocusEvent(Time(10), order: 4, paragraph: -1)]
        #expect(abs(InactiveTreatment.evaluate(Time(11), paragraph: 2, events: released).blur - 9.5) < 1e-9)
        #expect(abs(InactiveTreatment.evaluate(Time(11), paragraph: 3, events: released).blur - 7.5) < 1e-9)
        // The change after an event is a deterministic, monotonic smoothstep of 0.15 s.
        var last = blur(2, Time(8))
        for i in 1...9 {
            let value = blur(2, Time(8) + Time(Int64(i), 60))
            #expect(value <= last + 1e-12)
            last = value
        }
        #expect(blur(2, Time(8) + Time(15, 100)) == 0)
        #expect(blur(2, Time(81, 10)) == blur(2, Time(81, 10)))
    }
    @Test func completeFixtureSchedule() throws {
        let screen = try LyricsScreen.synthetic()
        let states = (0..<360).map { screen.evaluate(Time(Int64($0), 60)) }
        let changes = (1..<360).filter { i in
            states[i].components.map(\.visible) != states[i - 1].components.map(\.visible)
        }
        #expect(changes == [120, 240, 300])
        #expect(abs(states[240].lyrics.scroll - 650) < 0.02)
        #expect(abs(states[359].lyrics.scroll - 650) < 1e-9)
        #expect(states[359].lyrics.focus == 2)
        #expect(states[180].lyrics.scroll < 326)
        for i in 1..<360 { #expect(states[i].lyrics.scroll >= states[i - 1].lyrics.scroll) }
    }
    @Test func cachedAppearanceRasterAndIsolation() throws {
        let screen = try LyricsScreen.synthetic()
        let old = try ScreenRenderer(screen)
        let r = try ScreenRenderer(screen, calibratedInactive: true)
        let fresh = try ScreenRenderer(screen, calibratedInactive: true)
        let times = [Time(0), Time(1), Time(21, 20), Time(3), Time(61, 20), Time(4)]
        let states = times.map(screen.evaluate)
        let pixels = try states.map { try r.native($0).dataProvider!.data! as Data }
        for i in [4, 0, 3, 1, 5, 2, 4] { #expect(try fresh.native(states[i]).dataProvider!.data! as Data == pixels[i]) }
        for i in times.indices {
            let before = try old.native(states[i]).dataProvider!.data! as Data
            let after = pixels[i]
            let row = 1179 * 4
            #expect(before[..<(550 * row)] == after[..<(550 * row)])
            #expect(before[(1500 * row)...] == after[(1500 * row)...])
            #expect(r.lyrics.paragraphs.map(\.lines) == old.lyrics.paragraphs.map(\.lines))
        }
        // The active Latin paragraph is unchanged before any outgoing event.
        let before = try old.native(states[0]).dataProvider!.data! as Data
        let row = 1179 * 4
        #expect(before[(680 * row)..<(970 * row)] == pixels[0][(680 * row)..<(970 * row)])
        // Source shaping is unchanged for every script.
        #expect(try r.lyrics.paragraphs[1].raw(Time(3, 2)) == old.lyrics.paragraphs[1].raw(Time(3, 2)))
    }
}
