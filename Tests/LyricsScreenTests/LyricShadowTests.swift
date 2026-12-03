import Testing
import Foundation
import CoreGraphics
import TimelineCore
import LyricsScreenCore
import LyricsScreenMac

struct LyricShadowTests {
    /// Sum of layer alpha, the total ink of white text plus any shadow, at one time.
    static func alphaMass(_ shadow: LyricShadow?, at time: Time) throws -> (mass: Double, bytes: Data) {
        let screen = try LyricsScreen.synthetic()
        let renderer = try ScreenRenderer(screen, lyricShadow: shadow)
        let layer = try renderer.lyricLayer(screen.evaluate(time).lyrics)
        let data = layer.dataProvider!.data! as Data
        var mass = 0.0
        for i in stride(from: 3, to: data.count, by: 4) { mass += Double(data[i]) }
        return (mass, data)
    }

    @Test func shadowOpacityIsConstantAndScalesWithParagraphOpacity() {
        let shadow = LyricShadow.candidate
        #expect(shadow.opacity(paragraphOpacity: 1) == shadow.opacity)
        #expect(shadow.opacity(paragraphOpacity: 0.4) == shadow.opacity * 0.4)
        #expect(shadow.opacity(paragraphOpacity: 0) == 0)
        #expect(shadow.opacity(paragraphOpacity: 2) == shadow.opacity)
        #expect(shadow.opacity(paragraphOpacity: -1) == 0)
    }
    @Test func shadowAddsDarkInkAndIsDeterministic() throws {
        let time = Time(3, 2)
        let none = try Self.alphaMass(nil, at: time)
        let some = try Self.alphaMass(.candidate, at: time)
        #expect(some.mass > none.mass)
        #expect(try Self.alphaMass(.candidate, at: time).bytes == some.bytes)
        // Dark shadow pixels exist: opaque-enough alpha with all colour channels at zero.
        var dark = 0
        for i in stride(from: 0, to: some.bytes.count, by: 4) where some.bytes[i + 3] > 3 && some.bytes[i] == 0 {
            dark += 1
        }
        #expect(dark > 100)
    }
    @Test func shadowStrengthFollowsConfiguredOpacity() throws {
        let time = Time(3, 2)
        let base = try Self.alphaMass(nil, at: time).mass
        var weak = LyricShadow()
        weak.opacity = 0.1
        var strong = LyricShadow()
        strong.opacity = 0.2
        let a = try Self.alphaMass(weak, at: time).mass - base
        let b = try Self.alphaMass(strong, at: time).mass - base
        #expect(a > 0 && b > 1.7 * a && b < 2.3 * a)
    }
    @Test func rendererDrawsNoShadowByDefault() throws {
        // Native Music shows no measurable shadow, so the default renderer has none and equals an explicit nil.
        let screen = try LyricsScreen.synthetic()
        #expect(try ScreenRenderer(screen).lyricShadow == nil)
        let time = Time(3, 2)
        let plain = try ScreenRenderer(screen).lyricLayer(screen.evaluate(time).lyrics)
        #expect(try Self.alphaMass(nil, at: time).bytes == plain.dataProvider!.data! as Data)
    }
}
