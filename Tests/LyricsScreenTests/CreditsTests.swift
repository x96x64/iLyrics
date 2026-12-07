import Testing
import Foundation
import TimelineCore
import LyricsScreenCore
import LyricsScreenMac

/// Credits drawn as the lowest list line. The focused credit opacity 0.32 was measured by visual inspection of one
/// native Music (iOS 27) recording; the blur and opacity profile is the synthetic calibration of `InactiveTreatment`;
/// the four short paragraphs and their 200 px spacing are a synthetic fixture.
struct CreditsTests {
    private static func screen() throws -> LyricsScreen {
        let paragraphs = (0..<4).map { i in
            CompositionParagraph(
                input: .latin(text: "Short line \(i)"), position: Double(i) * 200, begin: Time(Int64(i)),
                end: Time(Int64(i + 1)))
        }
        let composition = try LyricsComposition(
            paragraphs: paragraphs, events: (0..<4).map { .init(Time(Int64($0)), order: $0, paragraph: $0) })
        return try LyricsScreen(
            composition: composition, title: "Paper Skies", artist: "Field Notes", duration: Time(180), volume: 0.62,
            events: [.init(Time(0), order: 0, controls: .init(translation: true))])
    }
    /// Green channel of a render as bytes.
    private func green(_ r: ScreenRenderer, _ state: ScreenSnapshot) throws -> [UInt8] {
        let d = try r.native(state).dataProvider!.data! as Data
        return stride(from: 1, to: d.count, by: 4).map { d[$0] }
    }
    /// Difference with and without credits at a time: total ink, peak, and the number of rows that carry any ink.
    private func ink(_ t: Time, credits: String = "Written By: Jane Roe, John Doe") throws -> (
        sum: Int, peak: Int, rows: Int, bytes: [UInt8]
    ) {
        let screen = try Self.screen()
        let plain = try ScreenRenderer(screen, calibratedInactive: true)
        let credited = try ScreenRenderer(screen, calibratedInactive: true)
        credited.credits = credits
        let state = screen.evaluate(t)
        let a = try green(plain, state)
        let b = try green(credited, state)
        let width = screen.frameWidth
        var sum = 0
        var peak = 0
        var rows = Set<Int>()
        for i in a.indices where a[i] != b[i] {
            let d = abs(Int(b[i]) - Int(a[i]))
            sum += d
            peak = max(peak, d)
            rows.insert(i / width)
        }
        return (sum, peak, rows.count, b)
    }
    @Test func creditsAreVisibleBeforeTheLastParagraphIsFocused() throws {
        // Third-last paragraph focused (index 1 of 4): the credits are two lines below the last paragraph, inside
        // the canvas, and must be visible, so their weight must not be multiplied by the last paragraph's focus.
        let far = try ink(Time(3, 2))
        let focused = try ink(Time(7, 2))
        #expect(far.sum > 0 && far.peak > 0)
        // Dimmer and blurrier: lower peak, and the same ink spread over more rows.
        #expect(far.peak < focused.peak)
        #expect(far.rows > focused.rows)
    }
    @Test func creditsAreDeterministicPerTimestamp() throws {
        let first = try ink(Time(3, 2))
        let other = try ink(Time(7, 2))
        let again = try ink(Time(3, 2))
        #expect(first.bytes == again.bytes && first.sum == again.sum)
        #expect(first.bytes != other.bytes)
    }
    @Test func creditsKeepTheFocusedOpacityAndPositionWhenTheLastParagraphIsFocused() throws {
        // 0.32 of white over the unchanged background: the peak lies below 0.32 * 255 plus rounding only when sharp.
        let focused = try ink(Time(7, 2))
        #expect(focused.peak > 0 && Double(focused.peak) <= 0.32 * 255 + 2)
    }
    /// The synthetic placeholder labels of the European interface languages draw their accents through the runtime
    /// system font: a label with accents leaves ink that the same label without them does not.
    @Test func accentedCreditLabelsDrawInk() throws {
        let accented = try ink(Time(7, 2), credits: "Écrit par : Jane Roe")
        let plain = try ink(Time(7, 2), credits: "Ecrit par : Jane Roe")
        #expect(accented.sum > 0 && accented.bytes != plain.bytes)
    }
}
