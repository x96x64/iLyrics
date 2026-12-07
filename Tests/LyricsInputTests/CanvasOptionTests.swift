import Foundation
import Testing
import TimelineCore
import LyricsInputMac
import LyricsScreenCore

/// The `--canvas` and `--ui-language` options of `render`, using original synthetic inputs only.
@Suite(.serialized) struct CanvasOptionTests {
    @Test func iphoneCanvasHasThePublishedAspectRatioAndTheMeasuredLayoutWidth() {
        let canvas = LyricsCanvas.iphone
        #expect(canvas.exportSize == (1206, 2622))
        #expect(canvas.width == 1179 && canvas.widthExtension == 0 && canvas.inset == 0)
        #expect(canvas.height == 2563 && canvas.bottomExtension == 7)
        // The layout aspect ratio differs from 1206:2622 by less than one layout pixel of height.
        let exact = Double(canvas.width) * 2622 / 1206
        #expect(abs(exact - Double(canvas.height)) < 1)
        #expect(LyricsCanvas.forWidth(1179, height: 2563) == .iphone && LyricsCanvas.forWidth(1179) == .native)
        #expect(canvas.exportSize.width % 2 == 0 && canvas.exportSize.height % 2 == 0)
    }

    @Test func videoAndNativeLayoutsAreUnchanged() {
        #expect(LyricsCanvas.video.exportSize == (1080, 1920) && LyricsCanvas.video.bottomExtension == 4)
        #expect(LyricsCanvas.video.height == 2560 && LyricsCanvas.video.width == 1440)
        #expect(LyricsCanvas.reels.height == 2560 && LyricsCanvas.reels.bottomExtension == 4)
        #expect(LyricsCanvas.native.height == 2556 && LyricsCanvas.native.bottomExtension == 0)
        #expect(LyricsCanvas.selected(reelsSafeArea: false, environment: [:]) == .video)
        #expect(LyricsCanvas.selected(reelsSafeArea: true, environment: [:]) == .reels)
        #expect(LyricsCanvas.selected(reelsSafeArea: false, iphone: true, environment: [:]) == .iphone)
        let native = [LyricsCanvas.measurementVariable: "native"]
        #expect(LyricsCanvas.selected(reelsSafeArea: false, iphone: true, environment: native) == .native)
    }

    @Test func creditsLabelFollowsTheUserInterfaceLanguage() {
        #expect(LocalScene.defaultCreditsLabel(uiLanguage: "en") == "Written By:")
        #expect(LocalScene.defaultCreditsLabel(uiLanguage: "ja") == "作成:")
        // The five European labels are synthetic placeholders pending measurement on iOS 27.
        let labels = [
            "es": "Escrito por:", "fr": "Écrit par :", "de": "Geschrieben von:", "it": "Scritto da:",
            "pt": "Escrito por:",
        ]
        for (code, label) in labels {
            #expect(LocalScene.defaultCreditsLabel(uiLanguage: code) == label, "\(code)")
            #expect(LocalScene.uiLanguages.contains(code))
        }
    }

    @Test func optionsAreValidatedBeforeAnyWork() throws {
        let f = try CommandFixture()
        defer { f.remove() }
        let audio = try f.wav()
        let lyrics = try f.lrc()
        let base = ["render", audio, lyrics, "-o", f.path("v.mp4")]
        let cases: [([String], String)] = [
            (["--canvas", "square"], "--canvas takes video or iphone"),
            (["--ui-language", "ru"], "--ui-language takes en, ja, es, fr, de, it, pt"),
            (["--canvas", "iphone", "--safe-area", "reels"], "cannot be combined"),
        ]
        for (extra, message) in cases {
            let result = try f.run(base + extra)
            #expect(result.status == 2 && result.stderr.contains(message), "\(result.stderr)")
        }
        #expect(!FileManager.default.fileExists(atPath: f.path("v.mp4")))
        let help = try f.run(["render", "--help"])
        #expect(
            help.stdout.contains("--canvas video|iphone") && help.stdout.contains("--ui-language en|ja|es|fr|de|it|pt"))
    }

    @Test func iphoneRenderExportsTheStandardSize() throws {
        let f = try CommandFixture()
        defer { f.remove() }
        let result = try f.run(
            [
                "render", try f.wav(), try f.lrc(), "-o", f.path("v.mp4"), "--canvas", "iphone", "--ui-language", "ja",
                "--report", f.path("r.json"),
            ])
        #expect(result.status == 0, "\(result.stderr)")
        let report = try String(contentsOfFile: f.path("r.json"), encoding: .utf8)
        #expect(report.contains("1206") && report.contains("2622"), "\(report)")
    }
}
