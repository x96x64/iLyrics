import Testing
import Foundation
import CoreGraphics
import TimelineCore
import LyricsScreenCore
import LyricsScreenMac

struct GapTests {
    @Test func indicatorIsHalfOpenAndOrdered() throws {
        let g = GapIndicator.fitted
        let end = 12 - g.exitLead
        #expect(g.evaluate(elapsed: -0.01, duration: 12) == nil && g.evaluate(elapsed: 12, duration: 12) == nil)
        // The indicator is half-open over [0, duration - exitLead): the dots are gone before the gap ends.
        #expect(g.evaluate(elapsed: end, duration: 12) == nil && g.evaluate(elapsed: end - 1e-9, duration: 12) != nil)
        let start = g.evaluate(elapsed: 0, duration: 12)!
        #expect(start.fills == [0, 0, 0] && start.visibility == 0)
        #expect(start.opacities.allSatisfy { abs($0 - g.unlit) < 1e-12 })
        // Fill completes in order and the third dot is full by the fixed lead before the dots vanish.
        var previous = [0.0, 0.0, 0.0]
        for i in 1..<110 {
            let s = g.evaluate(elapsed: Double(i) * 0.1, duration: 12)!
            #expect(
                zip(s.fills, previous).allSatisfy { $0 >= $1 } && s.fills[0] >= s.fills[1] && s.fills[1] >= s.fills[2])
            #expect(s.scale >= 1 - 2 * g.amplitude - 1e-12 && s.scale <= 1 + 1e-12)
            previous = s.fills
        }
        #expect(g.evaluate(elapsed: end - g.lead, duration: 12)!.fills.allSatisfy { abs($0 - 1) < 1e-9 })
        #expect(g.evaluate(elapsed: end - 1e-9, duration: 12)!.visibility < 1e-6)
    }
    @Test func shortGapsKeepHalfTheirDurationForFilling() throws {
        // The delay is capped at a quarter of the gap (0.5 s), so the fill runs over [0.5, 1.0).
        let s = GapIndicator.fitted.evaluate(elapsed: 0.8, duration: 2)!
        #expect(s.fills[0] == 1 && s.fills[1] > 0 && s.fills[1] < 1 && s.fills[2] == 0)
        #expect(GapIndicator.fitted.evaluate(elapsed: 1.1, duration: 2)!.fills == [1, 1, 1])
    }
    @Test func dotsAppearAfterTheDelayWithALinearFadeAndPulseFromItsMidpoint() throws {
        let g = GapIndicator.fitted
        // Measured on iOS 27.2.1: dots start to appear 0.87 s after the previous line leaves focus, fading in
        // linearly over about 0.8 s.
        #expect(g.delay == 0.87 && g.fadeIn == 0.8)
        #expect(g.evaluate(elapsed: g.delay - 1e-9, duration: 16)!.visibility < 1e-6)
        #expect(abs(g.evaluate(elapsed: g.delay + g.fadeIn / 2, duration: 16)!.visibility - 0.5) < 1e-9)
        #expect(abs(g.evaluate(elapsed: g.delay + g.fadeIn, duration: 16)!.visibility - 1) < 1e-9)
        #expect(g.evaluate(elapsed: g.delay, duration: 16)!.fills == [0, 0, 0])
        // Measured extrema: diameter 43.4 and spacing 68.5 at the largest size, 32.5 and 55.75 at the smallest.
        let samples = (0..<500).map { g.evaluate(elapsed: g.delay + 0.4 + Double($0) * 0.02, duration: 16)! }
        #expect(abs(samples.map(\.diameter).max()! - GapIndicator.diameter) < 0.05)
        #expect(abs(samples.map(\.diameter).min()! - 0.75 * GapIndicator.diameter) < 0.05)
        #expect(abs(samples.map(\.spacing).max()! - GapIndicator.maxSpacing) < 0.1)
        #expect(abs(samples.map(\.spacing).min()! - GapIndicator.minSpacing) < 0.1)
    }
    @Test func exitFadesLinearlyAndCompletesBeforeTheGapEnds() throws {
        let g = GapIndicator.fitted
        // Measured on 18 exits: the fade lasts about 0.22 s and is complete 0.40 s before the next line's first word.
        #expect(g.exitLead == 0.40 && g.fadeOut == 0.22)
        let vanish = 16 - g.exitLead
        let half = g.evaluate(elapsed: vanish - g.fadeOut / 2, duration: 16)!
        #expect(abs(half.visibility - 0.5) < 1e-9)
        let before = g.evaluate(elapsed: vanish - g.fadeOut, duration: 16)!
        let end = g.evaluate(elapsed: vanish - 1e-9, duration: 16)!
        #expect(before.visibility == 1 && end.visibility < 1e-6)
        #expect(abs(end.scale - GapIndicator.exitScale) < 1e-3 && before.scale > end.scale)
        #expect(g.evaluate(elapsed: vanish, duration: 16) == nil)
        #expect(g.evaluate(elapsed: 16 - 0.3, duration: 16) == nil)
    }
    @Test func exitGrowsToTheLargestSizeThenShrinksAndVanishes() throws {
        // Measured on 18 exits: smallest size (33 px) until 1.75 s before the next line, growth to 43.7 px, then
        // shrinking to about 0.64 while the fade completes. The pulse is locked to the exit for any gap length.
        let g = GapIndicator.fitted
        for duration in [9.5, 12.0, 16.0, 23.7, 61.0] {
            let vanish = duration - g.exitLead
            let low = vanish - GapIndicator.releaseLead
            let small = g.evaluate(elapsed: low, duration: duration)!
            #expect(abs(small.scale - (1 - 2 * g.amplitude)) < 1e-6)
            let peak = g.evaluate(elapsed: vanish - GapIndicator.shrinkDuration, duration: duration)!
            #expect(peak.scale > 0.995)
            // Growth is monotonic from the smallest size to the peak, then the group shrinks monotonically.
            var previous = small.scale
            for i in 1...20 {
                let t = low + Double(i) * (GapIndicator.releaseLead - GapIndicator.shrinkDuration) / 20
                let s = g.evaluate(elapsed: t, duration: duration)!.scale
                #expect(s >= previous - 1e-12)
                previous = s
            }
            for i in 1...20 {
                let t = vanish - GapIndicator.shrinkDuration + Double(i) * GapIndicator.shrinkDuration / 20 - 1e-9
                let s = g.evaluate(elapsed: t, duration: duration)!.scale
                #expect(s <= previous + 1e-12)
                previous = s
            }
        }
    }
    @Test func scrollLeavingAGapStartsLaterTheFartherBelowTheNextParagraph() throws {
        // Measured on 18 exits: the next paragraph starts first and each paragraph below follows 0.00022 s per pixel
        // later (0.046 s at 200 px, 0.142 s at 700 px); all end at the same rigid layout positions.
        let slot = GapIndicator.slotHeight
        let positions = [slot, slot + 200, slot + 400, slot + 900]
        let paragraphs = try positions.enumerated().map { i, y in
            CompositionParagraph(
                input: .latin(text: "Synthetic line \(i)"), position: y, begin: Time(20 + 3 * Int64(i)),
                end: Time(22 + 3 * Int64(i)))
        }
        let composition = try LyricsComposition(
            paragraphs: paragraphs,
            events: [
                .init(Time(0), order: 0, gap: 0), .init(Time(2000, 100) - Time(37, 100), order: 1, paragraph: 0),
            ],
            gaps: [.init(position: 0, begin: Time(0), end: Time(20))], stagger: .measured)
        let begin = 20 - GapIndicator.exitFocusLead
        func moved(_ i: Int, _ seconds: Double) -> Double {
            let before = composition.evaluate(Time(Int64((begin - 0.01) * 1000), 1000)).paragraphs[i].translationY
            return before - composition.evaluate(Time(Int64(seconds * 1000), 1000)).paragraphs[i].translationY
        }
        // Shortly after the start only the next paragraph has moved, and the farther ones start in order of distance.
        #expect(moved(0, begin + 0.04) > 20 && moved(1, begin + 0.04) < 1)
        #expect(moved(1, begin + 0.07) > 1 && moved(3, begin + 0.07) < 1)
        let delay = FocusStagger.exit.delay(below: 900)
        #expect(abs(delay - 0.198) < 1e-9 && abs(FocusStagger.exit.delay(below: 200) - 0.044) < 1e-9)
        // Once settled every paragraph has moved by the same amount, so spacing is preserved.
        let settled = begin + 1.5
        #expect(abs(moved(0, settled) - moved(3, settled)) < 1e-3)
        // A rigid composition keeps the exit rigid.
        let rigid = try LyricsComposition(
            paragraphs: paragraphs, events: composition.events,
            gaps: [.init(position: 0, begin: Time(0), end: Time(20))])
        let r0 = rigid.evaluate(Time(Int64((begin + 0.04) * 1000), 1000)).paragraphs
        #expect(abs((r0[0].translationY - r0[3].translationY) - (positions[0] - positions[3])) < 1e-6)
    }
    /// Four paragraphs around one interlude: line 0 is one row high, so the gap sits 200 px below it.
    private func entryComposition(stagger: FocusStagger = .measured) throws -> LyricsComposition {
        let positions = [
            0.0, 200 + GapIndicator.slotHeight, 400 + GapIndicator.slotHeight, 600 + GapIndicator.slotHeight,
        ]
        let paragraphs = try positions.enumerated().map { i, y in
            CompositionParagraph(
                input: .latin(text: "Synthetic line \(i)"), position: y, begin: Time(Int64(30 * i)),
                end: Time(Int64(30 * i + 2)))
        }
        return try LyricsComposition(
            paragraphs: paragraphs,
            events: [
                .init(Time(0), order: 0, paragraph: 0), .init(Time(10), order: 1, gap: 0),
                .init(Time(1800, 100), order: 2, paragraph: 1),
            ],
            gaps: [.init(position: 200, begin: Time(10), end: Time(18))], stagger: stagger, collapsesGaps: true)
    }
    @Test func entryDelayCountsOneStepPerParagraphBelowTheGap() {
        // Measured on 13 entries: 0.10, 0.15, 0.20 and 0.25 s after the line that was left, whatever the heights.
        #expect(FocusStagger.entryDelay(rank: 0) == 0 && FocusStagger.entryDelay(rank: -1) == 0)
        for (rank, seconds) in [(1, 0.10), (2, 0.15), (3, 0.20), (4, 0.25)] {
            #expect(abs(FocusStagger.entryDelay(rank: rank) - seconds) < 1e-12)
        }
        #expect(FocusStagger.entryDelay(rank: 1000) == FocusStagger.entryMaximum)
        #expect(GapIndicator.entryTau == 0.0625)
    }
    @Test func linesBelowAnInterludeAfterAOneRowLineDoNotDipBeforeSettling() throws {
        // Native: after a one-row line the lines below the dots stay put (net -2 px) and only the line that was
        // left rises; the slot opens inside the same staggered motion instead of pushing the lines down first.
        let c = try entryComposition()
        func y(_ i: Int, _ seconds: Double) -> Double {
            c.evaluate(Time(Int64((seconds * 1000).rounded()), 1000)).paragraphs[i].translationY
        }
        let rest = (1...3).map { y($0, 9.99) }
        for i in 1...3 {
            var previous = rest[i - 1]
            for step in 0..<150 {
                let now = y(i, 10 + Double(step) * 0.01)
                #expect(now - rest[i - 1] < 0.5, "paragraph \(i) dips down at step \(step)")
                #expect(now <= previous + 1e-9, "paragraph \(i) is not monotone at step \(step)")
                previous = now
            }
            // Settled: lines below move by slot - S = -2 px; the line that was left moves up by its 200 px.
            #expect(abs((y(i, 12) - rest[i - 1]) - (GapIndicator.slotHeight - 200)) < 1e-6)
        }
        #expect(abs((y(0, 12) - y(0, 9.99)) + 200) < 1e-3)
        // The rank offsets: the paragraph after the dots starts 0.10 s after the line that was left, the next 0.05 later.
        #expect(y(0, 10.04) < y(0, 9.99) - 10)
        #expect(abs(y(1, 10.09) - rest[0]) < 1e-9 && abs(y(2, 10.14) - rest[1]) < 1e-9)
        #expect(abs(y(3, 10.19) - rest[2]) < 1e-9 && y(1, 10.2) < rest[0])
    }
    @Test func entryMotionIsDeterministicAtAnyTimestampAndRigidWhenUnstaggered() throws {
        let c = try entryComposition()
        let t = Time(10_123, 1000)
        #expect(c.evaluate(t) == c.evaluate(t))
        // Half-open: at the gap event the new segment is in effect with no displacement yet.
        let at = c.evaluate(Time(10)).paragraphs
        let before = c.evaluate(Time(10) - Time(1, 1_000_000)).paragraphs
        #expect(zip(at, before).allSatisfy { abs($0.translationY - $1.translationY) < 1e-3 })
        // A rigid composition moves the lines below together.
        let rigid = try entryComposition(stagger: .rigid)
        let r = rigid.evaluate(Time(10_080, 1000)).paragraphs
        #expect(
            abs((r[1].translationY - r[3].translationY) - (rigid.paragraphs[1].position - rigid.paragraphs[3].position))
                < 1e-6)
    }
    @Test func gapThresholdAndExitScrollAreMeasuredConstants() throws {
        // Inferred between native observations: no dots for 4.5, 7.05 and 5.3 s silences, dots for 9.5 s.
        #expect(GapIndicator.minimumGap == 8)
        // The next line starts to move 0.03 s after the dots are gone, and the list moves 198 px (196-200 measured).
        #expect(abs(GapIndicator.exitFocusLead - (GapIndicator.fitted.exitLead - 0.03)) < 1e-9)
        #expect(GapIndicator.slotHeight == 198)
        // Critically damped remaining fraction of the exit scroll against the native 0.53/0.28/0.18/0.05/0.02.
        let tau = GapIndicator.exitTau
        let native: [(Double, Double)] = [(0.1, 0.53), (0.167, 0.28), (0.2, 0.18), (0.3, 0.05), (0.35, 0.02)]
        for (t, fraction) in native {
            #expect(abs((1 + t / tau) * exp(-t / tau) - fraction) < 0.035)
        }
    }
    @Test func openingGapShowsUnlitFullSizeDotsUntilTheOpeningDelay() throws {
        let g = GapIndicator.fitted
        #expect(g.openingDelay == 1.5)
        let first = g.evaluate(elapsed: 0, duration: 20, opening: true)!
        #expect(first.visibility == 1 && first.fills == [0, 0, 0] && first.scale == 1)
        #expect(g.evaluate(elapsed: g.openingDelay - 1e-9, duration: 20, opening: true)!.scale == 1)
        #expect(g.evaluate(elapsed: g.openingDelay - 1e-9, duration: 20, opening: true)!.fills == [0, 0, 0])
        // The first dot starts to fill at the opening delay, and the pulse shrinks from its largest size afterwards.
        let started = g.evaluate(elapsed: g.openingDelay + 0.2, duration: 20, opening: true)!
        #expect(started.fills[0] > 0 && started.fills[1] == 0)
        // The period is adjusted so that the pulse is smallest at the start of the release.
        let low = 20 - g.exitLead - GapIndicator.releaseLead
        #expect(abs(g.evaluate(elapsed: low, duration: 20, opening: true)!.scale - (1 - 2 * g.amplitude)) < 1e-6)
        #expect(g.evaluate(elapsed: 20, duration: 20, opening: true) == nil)
        #expect(
            g.evaluate(elapsed: 7, duration: 20, opening: true) == g.evaluate(elapsed: 7, duration: 20, opening: true))
    }
    @Test func invalidParametersAreRejected() {
        #expect(throws: ScreenError.self) {
            try GapIndicator(
                lead: 2, ramp: 0, unlit: 0.1, amplitude: 0.1, period: 5, phase: 0, fadeIn: 0.4, fadeOut: 0.15)
        }
        #expect(throws: ScreenError.self) {
            try GapIndicator(
                lead: 2, ramp: 0.7, unlit: 0.1, amplitude: 0.1, period: 0, phase: 0, fadeIn: 0.4, fadeOut: 0.15)
        }
    }
    @Test func gapFocusScrollsAndDimsParagraphs() throws {
        let c = try LyricsComposition.gapDemonstration()
        let during = c.evaluate(Time(9))
        let before = c.evaluate(Time(1))
        let after = c.evaluate(Time(13))
        #expect(during.focus == -1 && during.paragraphs.allSatisfy { $0.opacity < 1 })
        #expect(abs(during.scroll - c.gaps[0].position) < 1e-6 && abs(during.gaps[0].translationY) < 1e-6)
        #expect(before.gaps[0].state == nil && after.gaps[0].state == nil && during.gaps[0].state != nil)
        #expect(throws: ScreenError.self) {
            try LyricsComposition(paragraphs: c.paragraphs, events: [.init(Time(0), order: 0, gap: 3)], gaps: c.gaps)
        }
        #expect(throws: ScreenError.self) {
            try LyricsComposition(
                paragraphs: c.paragraphs, events: c.events, gaps: [.init(position: 0, begin: Time(3), end: Time(11))])
        }
    }
    @Test func markerEndsWhenFocusLeavesTheGapBeforeItsMediaEnd() throws {
        let c = try LyricsComposition.gapDemonstration()
        // Focus leads the next line by 0.9 s, as in rendered videos; the gap's media interval still ends at 11 s.
        let led = try LyricsComposition(
            paragraphs: c.paragraphs,
            events: [
                .init(Time(0), order: 0, paragraph: 0), .init(Time(3), order: 1, gap: 0),
                .init(Time(101, 10), order: 2, paragraph: 1),
            ], gaps: c.gaps)
        #expect(led.evaluate(Time(10)).gaps[0].state != nil)
        for time in [Time(101, 10), Time(105, 10), Time(1099, 100)] {
            #expect(led.evaluate(time).focus == 1 && led.evaluate(time).gaps[0].state == nil)
        }
    }
    @Test func indicatorRendersDeterministicallyAtTheFocusedSlot() throws {
        let c = try LyricsComposition.gapDemonstration()
        let r = try CompositionRenderer(c)
        let screen = try LyricsScreen(
            composition: c, title: "A", artist: "B", duration: Time(14), volume: 0.5,
            events: [.init(Time(0), order: 0, controls: .init())])
        let renderer = try ScreenRenderer(screen)
        let fresh = try ScreenRenderer(screen)
        _ = r
        let times = [Time(9), Time(39, 10), Time(10, 1)]
        let first = try times.map { [UInt8](try renderer.lyricLayer(c.evaluate($0)).dataProvider!.data! as Data) }
        for i in [2, 0, 1] {
            #expect([UInt8](try fresh.lyricLayer(c.evaluate(times[i])).dataProvider!.data! as Data) == first[i])
        }
        // During the gap the first dot is lit; its center pixel at the focused row is bright.
        let row = Int(GapIndicator.focusedCenterY)
        let x = Int(GapIndicator.middleCenterX - GapIndicator.minSpacing)
        let w = c.canvasWidth
        #expect(first[0][(row * w + x) * 4 + 3] > 200)
        #expect(first[1][(row * w + x) * 4 + 3] != first[0][(row * w + x) * 4 + 3])
    }
}
