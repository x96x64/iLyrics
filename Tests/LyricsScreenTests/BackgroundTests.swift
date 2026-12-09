import Testing
import Foundation
import CoreGraphics
import TimelineCore
import LyricsScreenCore
import LyricsScreenMac

struct BackgroundTests {
    static func model() throws -> ArtworkBackground {
        try ArtworkBackground(
            scale: 1.6, orbit: 0.18, orbitRate: 0.12, rotationRate: 0.03, blur: 160, saturation: 1.2, gain: 0.8,
            gradient: 0.35)
    }
    static func screen(_ background: ArtworkBackground?, hidden: Bool = false) throws -> LyricsScreen {
        let base = try LyricsScreen.synthetic()
        let visibility =
            hidden
            ? ScreenVisibility(
                artwork: false, metadata: false, progress: false, transport: false, volume: false,
                bottom: false, handle: false, translation: false, sing: false) : base.visibility
        return try LyricsScreen(
            composition: base.composition, title: base.title, artist: base.artist, duration: base.duration,
            volume: base.volume, events: base.events, visibility: visibility, background: background)
    }
    /// Rows below the lyric viewport with every optional component hidden contain only the background.
    static func backgroundRows(_ renderer: ScreenRenderer, _ screen: LyricsScreen, _ time: Time) throws -> [UInt8] {
        let bytes = [UInt8](try renderer.native(screen.evaluate(time)).dataProvider!.data! as Data)
        return Array(bytes[(1600 * 1179 * 4)..<(2556 * 1179 * 4)])
    }

    @Test func layerEvaluationIsAnalytic() throws {
        let m = try Self.model()
        let a = m.layers(at: Time(0), width: 1179, height: 2556)
        let b = m.layers(at: Time(5, 2), width: 1179, height: 2556)
        #expect(a.count == 3 && a == m.layers(at: Time(0), width: 1179, height: 2556))
        #expect(abs(a[0].centerX - (1179 / 2 + 0.18 * 2556)) < 1e-9 && abs(a[0].centerY - 2556 / 2) < 1e-9)
        #expect(a[0].side == 1.6 * 2556 && a[0].angle == 0)
        #expect(abs(b[0].angle - 0.075) < 1e-12 && abs(b[1].angle - (-0.075 + 2.1 * 1.7)) < 1e-12)
        #expect(abs(b[2].angle - (0.075 + 4.2 * 1.7)) < 1e-12)
    }
    @Test func invalidParametersAreRejected() {
        #expect(throws: ScreenError.self) {
            try ArtworkBackground(
                scale: 0.1, orbit: 0.1, orbitRate: 0, rotationRate: 0, blur: 100, saturation: 1, gain: 1, gradient: 0)
        }
        #expect(throws: ScreenError.self) {
            try ArtworkBackground(
                scale: 1.6, orbit: 0.1, orbitRate: 0, rotationRate: 0, blur: .nan, saturation: 1, gain: 1, gradient: 0)
        }
        #expect(throws: ScreenError.self) {
            try ArtworkBackground(
                scale: 1.6, orbit: 0.1, orbitRate: 0, rotationRate: 0, blur: 100, saturation: 1, gain: 1, gradient: 1)
        }
    }
    @Test func randomAccessDeterminismAndMotion() throws {
        let s = try Self.screen(Self.model(), hidden: true)
        let r = try ScreenRenderer(s)
        let fresh = try ScreenRenderer(s)
        let times = [Time(0), Time(3, 2), Time(5), Time(59, 60)]
        let first = try times.map { try Self.backgroundRows(r, s, $0) }
        for i in [2, 0, 3, 1, 2] { #expect(try Self.backgroundRows(fresh, s, times[i]) == first[i]) }
        #expect(first[0] != first[2])
        // Large blur leaves no hard artwork edges: adjacent columns differ by at most a few code values.
        let row = 400 * 1179 * 4
        let maxStep = (1..<1179).map { abs(Int(first[0][row + $0 * 4]) - Int(first[0][row + ($0 - 1) * 4])) }.max()!
        #expect(maxStep <= 4)
    }
    /// A synthetic artwork with hard structure: a black and white checkerboard of 16-pixel cells plus a red disc.
    static func structuredArtwork() -> CGImage {
        let n = 256
        let c = CGContext(
            data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        for y in 0..<16 {
            for x in 0..<16 {
                c.setFillColor(CGColor(gray: (x + y) % 2 == 0 ? 1 : 0, alpha: 1))
                c.fill(CGRect(x: x * 16, y: y * 16, width: 16, height: 16))
            }
        }
        c.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        c.fillEllipse(in: CGRect(x: 40, y: 40, width: 120, height: 120))
        return c.makeImage()!
    }
    static func pixels(_ image: CGImage) -> [UInt8] {
        let c = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return [UInt8](Data(bytes: c.data!, count: image.width * image.height * 4))
    }
    @Test func backdropKeepsNoArtworkStructure() throws {
        let art = Self.structuredArtwork()
        // The colour grid is a pure function of the artwork and has no hard edges, unlike the checkerboard.
        let grid = Self.pixels(ArtworkBackdrop.colorGrid(art))
        #expect(grid == Self.pixels(ArtworkBackdrop.colorGrid(art)))
        let step = (0..<127).map { abs(Int(grid[64 * 128 * 4 + ($0 + 1) * 4]) - Int(grid[64 * 128 * 4 + $0 * 4])) }
        #expect(step.max()! <= 40)
        let model = try ArtworkBackground.fitted
        let backdrop = ArtworkBackdrop(model, artwork: art, canvasWidth: 1180, canvasHeight: 2556)
        let a = Self.pixels(backdrop.image(at: Time(3, 2)))
        #expect(
            a
                == Self.pixels(
                    ArtworkBackdrop(model, artwork: art, canvasWidth: 1180, canvasHeight: 2556).image(at: Time(3, 2))))
        // Low spatial frequency: neighbouring pixels differ by at most 2 code values, in every row and column.
        let w = 1180 / 8
        let h = 2556 / 8
        func green(_ x: Int, _ y: Int) -> Int { Int(a[(y * w + x) * 4 + 1]) }
        var worst = 0
        for y in 0..<h {
            for x in 0..<w {
                if x > 0 { worst = max(worst, abs(green(x, y) - green(x - 1, y))) }
                if y > 0 { worst = max(worst, abs(green(x, y) - green(x, y - 1))) }
            }
        }
        #expect(worst <= 2)
    }
    @Test func staticBackdropRemainsDefault() throws {
        let original = try LyricsScreen.synthetic()
        let explicit = try Self.screen(nil)
        let a = try ScreenRenderer(original).native(original.evaluate(Time(3, 2))).dataProvider!.data! as Data
        let b = try ScreenRenderer(explicit).native(explicit.evaluate(Time(3, 2))).dataProvider!.data! as Data
        #expect(a == b)
        #expect(original.evaluate(Time(0)).components[0].evidence.contains("static"))
        #expect(try Self.screen(Self.model()).evaluate(Time(0)).components[0].evidence.contains("unmatched phase"))
    }
    @Test func saturationAdaptsToArtworkChroma() throws {
        // Neutral pixels have near-zero chroma with the 4-digit matrix; sRGB red has CIELAB chroma of about 104.55.
        #expect(ArtworkBackground.meanChroma(rgb: [128, 128, 128, 255, 255, 255]) < 0.02)
        #expect(abs(ArtworkBackground.meanChroma(rgb: [255, 0, 0]) - 104.55) < 0.1)
        let m = try ArtworkBackground(
            scale: 1.5, orbit: 0.1, orbitRate: 0.1, rotationRate: -0.03, blur: 100, saturation: 4, gain: 0.4,
            gradient: 0.4, lift: 0.2, chromaHalf: 10)
        #expect(
            m.saturation(artworkChroma: 10) == 2 && m.saturation(artworkChroma: 0) == 0
                && m.saturation(artworkChroma: 1000) > 3.9)
        #expect(
            try ArtworkBackground(
                scale: 1.5, orbit: 0.1, orbitRate: 0.1, rotationRate: 0, blur: 100, saturation: 2, gain: 1, gradient: 0
            ).saturation(artworkChroma: 3) == 2)
        #expect(throws: ScreenError.self) {
            try ArtworkBackground(
                scale: 1.5, orbit: 0.1, orbitRate: 0, rotationRate: 0, blur: 100, saturation: 2, gain: 0, gradient: 0,
                lift: 0.1)
        }
        #expect(throws: ScreenError.self) {
            try ArtworkBackground(
                scale: 1.5, orbit: 0.1, orbitRate: 0, rotationRate: 0, blur: 100, saturation: 2, gain: 1, gradient: 0,
                chromaHalf: -1)
        }
    }
}
