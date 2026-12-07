import Foundation
import Testing
import LyricsInputMac
import LyricsScreenCore

/// The iPhone model table and the `--iphone` option of `render`. Sizes are published specifications, and the layout
/// adaptation is synthetic.
@Suite(.serialized) struct IPhoneModelTests {
    @Test func everySlugParsesAndHasAPublishedSize() throws {
        let expected: [String: (Int, Int)] = [
            "x": (1125, 2436), "xs": (1125, 2436), "11-pro": (1125, 2436), "xs-max": (1242, 2688),
            "11-pro-max": (1242, 2688), "xr": (828, 1792), "11": (828, 1792), "12-mini": (1080, 2340),
            "13-mini": (1080, 2340), "12": (1170, 2532), "12-pro": (1170, 2532), "13": (1170, 2532),
            "13-pro": (1170, 2532), "14": (1170, 2532), "16e": (1170, 2532), "17e": (1170, 2532),
            "12-pro-max": (1284, 2778), "13-pro-max": (1284, 2778), "14-plus": (1284, 2778),
            "14-pro": (1179, 2556), "15": (1179, 2556), "15-pro": (1179, 2556), "16": (1179, 2556),
            "14-pro-max": (1290, 2796), "15-plus": (1290, 2796), "15-pro-max": (1290, 2796),
            "16-plus": (1290, 2796), "16-pro": (1206, 2622), "17": (1206, 2622), "17-pro": (1206, 2622),
            "18-pro": (1206, 2622), "16-pro-max": (1320, 2868), "17-pro-max": (1320, 2868),
            "18-pro-max": (1320, 2868), "air": (1260, 2736),
        ]
        #expect(IPhoneModel.all.count == 35 && Set(IPhoneModel.slugs).count == 35)
        for (slug, size) in expected {
            let model = try #require(IPhoneModel.named(slug), "\(slug)")
            #expect(model.width == size.0 && model.height == size.1, "\(slug)")
        }
        #expect(Set(expected.keys) == Set(IPhoneModel.slugs))
        #expect(IPhoneModel.named("se") == nil && IPhoneModel.named("16 pro") == nil)
    }

    @Test func exportSizesAreEvenAndCoverTheRepresentativeModels() throws {
        func size(_ slug: String) throws -> (Int, Int) {
            let s = try #require(IPhoneModel.named(slug)).exportSize
            return (s.width, s.height)
        }
        #expect(try size("x") == (1126, 2436))
        #expect(try size("xr") == (828, 1792))
        #expect(try size("12-mini") == (1080, 2340))
        #expect(try size("16") == (1180, 2556))
        #expect(try size("air") == (1260, 2736))
        #expect(try size("18-pro-max") == (1320, 2868))
        for model in IPhoneModel.all {
            #expect(model.exportSize.width % 2 == 0 && model.exportSize.height % 2 == 0, "\(model.slug)")
        }
    }

    @Test func layoutKeepsTheMeasuredWidthAndAdaptsTheBottomDeterministically() throws {
        for model in IPhoneModel.all {
            let canvas = model.canvas
            let exact = 1179 * Double(model.height) / Double(model.width)
            #expect(canvas.width == 1179 && canvas.widthExtension == 0 && canvas.inset == 0, "\(model.slug)")
            #expect(abs(exact - Double(canvas.height)) <= 0.5, "\(model.slug)")
            #expect(canvas == model.canvas && canvas.height == model.layoutHeight, "\(model.slug)")
            #expect(LyricsCanvas.forWidth(1179, height: canvas.isPhone ? canvas.height : nil) == canvas)
        }
        #expect(try #require(IPhoneModel.named("16")).canvas == .native)
        #expect(try #require(IPhoneModel.named("18-pro")).canvas == .iphone)
        #expect(try #require(IPhoneModel.named("x")).canvas.bottomExtension == -3)
        #expect(try #require(IPhoneModel.named("xr")).canvas.bottomExtension == -4)
        #expect(try #require(IPhoneModel.named("18-pro-max")).canvas.bottomExtension == 6)
        #expect(try #require(IPhoneModel.named("air")).canvas.bottomExtension == 4)
        let selected = LyricsCanvas.selected(
            reelsSafeArea: false, model: IPhoneModel.named("x"), environment: [:])
        #expect(selected == IPhoneModel.named("x")?.canvas)
    }

    @Test func conflictsAndUnknownModelsAreRejected() throws {
        let f = try CommandFixture()
        defer { f.remove() }
        let base = ["render", try f.wav(), try f.lrc(), "-o", f.path("v.mp4")]
        let cases: [([String], String)] = [
            (["--iphone", "se"], "--iphone takes one of"),
            (["--iphone", "16", "--canvas", "video"], "--iphone cannot be combined with --canvas video"),
            (["--iphone", "16", "--safe-area", "reels"], "cannot be combined"),
        ]
        for (extra, message) in cases {
            let result = try f.run(base + extra)
            #expect(result.status == 2 && result.stderr.contains(message), "\(result.stderr)")
        }
        #expect(!FileManager.default.fileExists(atPath: f.path("v.mp4")))
        let help = try f.run(["render", "--help"])
        #expect(help.stdout.contains("--iphone MODEL") && help.stdout.contains("18-pro-max"))
    }

    @Test(arguments: [("x", "1126", "2436"), ("18-pro-max", "1320", "2868")])
    func renderExportsTheModelSize(slug: String, width: String, height: String) throws {
        let f = try CommandFixture()
        defer { f.remove() }
        let result = try f.run(
            ["render", try f.wav(), try f.lrc(), "-o", f.path("v.mp4"), "--iphone", slug, "--report", f.path("r.json")])
        #expect(result.status == 0, "\(result.stderr)")
        let report = try String(contentsOfFile: f.path("r.json"), encoding: .utf8)
        #expect(report.contains(width) && report.contains(height), "\(report)")
    }
}
