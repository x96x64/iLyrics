import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import LyricsScreenCore
import LyricsScreenMac
import TimelineCore
import VideoExport
import Vision

@main struct Probe {
    @MainActor static func main() async {
        do {
            let args = CommandLine.arguments
            if args.count == 2 && args[1] == "timeline" {
                let screen = try LyricsScreen.synthetic()
                let rows = (0..<360).map { i -> [String: Any] in
                    let state = screen.evaluate(Time(Int64(i), 60))
                    return [
                        "frame": i, "scroll": state.lyrics.scroll, "velocity": state.lyrics.velocity,
                        "focus": state.lyrics.focus, "media": state.lyrics.media.seconds,
                        "visible": state.components.filter(\.visible).map { $0.part.rawValue },
                        "opacity": state.lyrics.paragraphs.map(\.opacity),
                        "translation": state.lyrics.paragraphs.map(\.translationY),
                    ]
                }
                print(
                    String(
                        data: try JSONSerialization.data(withJSONObject: rows, options: [.sortedKeys]), encoding: .utf8)!
                )
                return
            }
            if args.count == 3 && args[1] == "ocr" {
                // Development qualification: recognized text lines of a native frame, in native pixels with a top-left
                // origin, printed as JSON.
                guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: args[2]) as CFURL, nil),
                    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
                else { throw ScreenError.invalid("ocr IMAGE.png") }
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["en-US"]
                request.usesLanguageCorrection = false
                try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
                let w = Double(image.width)
                let h = Double(image.height)
                let lines: [[String: Any]] = (request.results ?? []).compactMap { o in
                    guard let c = o.topCandidates(1).first else { return nil }
                    let b = o.boundingBox
                    return [
                        "text": c.string, "confidence": Double(c.confidence),
                        "box": [b.minX * w, (1 - b.maxY) * h, b.maxX * w, (1 - b.minY) * h],
                    ]
                }
                print(
                    String(
                        data: try JSONSerialization.data(withJSONObject: lines, options: [.sortedKeys]), encoding: .utf8
                    )!)
                return
            }
            if args.count == 3 && args[1] == "layout-balanced" {
                // Development experiment: keep the greedy line count of each explicit line, then choose the breaks
                // that minimise the longest line, and print the balanced text with explicit breaks.
                let base = ParagraphInput.supplied(text: "x", japanese: false).parameters
                let font = CTFontCreateUIFontForLanguage(.system, base.size, nil)!
                let bold = CTFontCreateCopyWithSymbolicTraits(font, base.size, nil, .traitBold, .traitBold)!
                func width(_ t: String) -> Double {
                    let line = CTLineCreateWithAttributedString(
                        NSAttributedString(
                            string: t, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): bold]))
                    return CTLineGetTypographicBounds(line, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(line)
                }
                var out = [String]()
                for explicitLine in args[2].components(separatedBy: "\n") {
                    let words = explicitLine.split(separator: " ").map(String.init)
                    var greedy = 1
                    var current = ""
                    for w in words {
                        let next = current.isEmpty ? w : current + " " + w
                        if !current.isEmpty && width(next) > base.width {
                            greedy += 1
                            current = w
                        } else {
                            current = next
                        }
                    }
                    if greedy == 1 || words.count < 2 {
                        out.append(explicitLine)
                        continue
                    }
                    var best: [Int]? = nil
                    var bestWidth = Double.infinity
                    func search(_ start: Int, _ remaining: Int, _ cuts: [Int]) {
                        if remaining == 1 {
                            let all = cuts + [words.count]
                            var s = 0
                            var widest = 0.0
                            for e in all {
                                widest = max(widest, width(words[s..<e].joined(separator: " ")))
                                s = e
                            }
                            if widest <= base.width && widest < bestWidth {
                                bestWidth = widest
                                best = cuts
                            }
                            return
                        }
                        for c in (start + 1)..<words.count { search(c, remaining - 1, cuts + [c]) }
                    }
                    search(0, greedy, [])
                    guard let cuts = best else {
                        out.append(explicitLine)
                        continue
                    }
                    var s = 0
                    var parts = [String]()
                    for e in cuts + [words.count] {
                        parts.append(words[s..<e].joined(separator: " "))
                        s = e
                    }
                    out.append(parts.joined(separator: "\n"))
                }
                print(out.joined(separator: "\n"))
                return
            }
            if args.count == 3 && args[1] == "layout" {
                // Development qualification: iLyrics's wrapping and per-line ink extents for a paragraph, as JSON.
                let input = ParagraphInput.supplied(text: args[2], japanese: false)
                let paragraph = try ParagraphLayout(input)
                let p = input.parameters
                let image = try paragraph.render(input.evaluate(Time(0)), coverage: true)
                let data = image.dataProvider!.data! as Data
                let text = args[2] as NSString
                let lines: [[String: Any]] = paragraph.lines.enumerated().map { k, line in
                    let top = Int(p.originY + Double(k) * p.lineAdvance)
                    let bottom = min(image.height, top + Int(p.size * 1.3))
                    var lo = image.width
                    var hi = 0
                    for y in max(0, top)..<bottom {
                        for x in 0..<image.width where data[y * image.bytesPerRow + x * 4 + 3] > 127 {
                            lo = min(lo, x)
                            hi = max(hi, x + 1)
                        }
                    }
                    return [
                        "text": text.substring(with: NSRange(location: line.start, length: line.length))
                            .trimmingCharacters(in: .whitespacesAndNewlines),
                        "ink": [lo, hi],
                    ]
                }
                print(
                    String(
                        data: try JSONSerialization.data(withJSONObject: lines, options: [.sortedKeys]), encoding: .utf8
                    )!)
                return
            }
            if args.count == 4 && args[1] == "color-field" {
                // Development calibration: the colour field that the backdrop draws for a supplied artwork, as PNG.
                guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: args[2]) as CFURL, nil),
                    let art = CGImageSourceCreateImageAtIndex(source, 0, nil),
                    let out = CGImageDestinationCreateWithURL(
                        URL(fileURLWithPath: args[3]) as CFURL, "public.png" as CFString, 1, nil)
                else {
                    throw ScreenError.invalid("color-field ARTWORK.png OUTPUT.png")
                }
                CGImageDestinationAddImage(out, ArtworkBackdrop.colorField(art), nil)
                guard CGImageDestinationFinalize(out) else { throw ScreenError.invalid("Field writing failed") }
                return
            }
            if args.count == 5 && args[1] == "background-frames" {
                // Development parity check: background-only frames from a supplied artwork, 5 fps, raw RGB at 295×639.
                guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: args[2]) as CFURL, nil),
                    let art = CGImageSourceCreateImageAtIndex(source, 0, nil), let seconds = Int(args[3]),
                    (1...60).contains(seconds)
                else {
                    throw ScreenError.invalid("background-frames ARTWORK.png SECONDS OUTPUT.raw")
                }
                let backdrop = ArtworkBackdrop(.fitted, artwork: art, canvasWidth: 1180, canvasHeight: 2556)
                var bytes = Data()
                for i in 0..<(seconds * 5) {
                    let image = backdrop.image(at: Time(Int64(i), 5))
                    let c = CGContext(
                        data: nil, width: 295, height: 639, bitsPerComponent: 8, bytesPerRow: 295 * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
                    c.interpolationQuality = .high
                    c.draw(image, in: CGRect(x: 0, y: 0, width: 295, height: 639))
                    let rgba = [UInt8](Data(bytes: c.data!, count: 295 * 639 * 4))
                    for p in 0..<(295 * 639) { bytes.append(contentsOf: rgba[(p * 4)..<(p * 4 + 3)]) }
                }
                try bytes.write(to: URL(fileURLWithPath: args[4]), options: .withoutOverwriting)
                return
            }
            guard args.count >= 3 else {
                throw ScreenError.invalid(
                    "Usage: LyricsScreenProbe timeline | native[-inactive][-background]|still[-inactive][-background] numerator denominator output.png | video[-inactive][-progression][-background] output.mp4"
                )
            }
            let output = URL(fileURLWithPath: args.last!).standardizedFileURL
            let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(
                "artifacts"
            ).resolvingSymlinksInPath()
            let parent = output.deletingLastPathComponent().resolvingSymlinksInPath()
            guard parent.path == root.path || parent.path.hasPrefix(root.path + "/"),
                FileManager.default.fileExists(atPath: parent.path),
                !FileManager.default.fileExists(atPath: output.path)
            else { throw ScreenError.invalid("Use a new output in an existing artifacts directory") }
            var commands: Set<String> = []
            for base in ["native", "still", "video"] {
                for mode in ["", "-inactive", "-progression", "-inactive-progression"] {
                    for suffix in ["", "-background", "-symbols", "-background-symbols"] {
                        commands.insert(base + mode + suffix)
                        commands.insert(base + mode + "-gap" + suffix)
                    }
                }
            }
            guard commands.contains(args[1]) else { throw ScreenError.invalid("Invalid experimental command") }
            let calibrated = args[1].contains("-inactive")
            let progression = args[1].contains("-progression")
            let gap = args[1].contains("-gap")
            let background = args[1].contains("-background") ? ArtworkBackground.fitted : nil
            let icons: ScreenIconSet = args[1].hasSuffix("-symbols") ? .systemSymbols : .original
            let command = args[1].replacingOccurrences(of: "-inactive", with: "").replacingOccurrences(
                of: "-progression", with: ""
            ).replacingOccurrences(of: "-background", with: "").replacingOccurrences(of: "-symbols", with: "")
                .replacingOccurrences(of: "-gap", with: "")
            let scene =
                try gap
                ? LyricsScreen(
                    composition: .gapDemonstration(), title: "Example Song", artist: "Example Artist",
                    duration: Time(14),
                    volume: 0.62,
                    events: [.init(Time(0), order: 0, controls: .init())], background: background)
                : progression
                    ? LyricsScreen(
                        composition: .progressionDemonstration(), title: "Example Song", artist: "Example Artist",
                        duration: Time(8), volume: 0.62,
                        events: [.init(Time(0), order: 0, controls: .init())], background: background)
                    : .synthetic(background: background)
            let renderer = try ScreenRenderer(scene, calibratedInactive: calibrated, icons: icons)
            if icons == .systemSymbols {
                FileHandle.standardError.write(
                    Data(
                        "LyricsScreenProbe: SF Symbols are resolved at runtime; Apple terms do not expressly license them in exported videos.\n"
                            .utf8))
            }
            if ["still", "native"].contains(command), args.count == 5, let n = Int64(args[2]), let d = Int64(args[3]) {
                let time = try ParagraphTime(n, d).validated()
                let image =
                    try (command == "native" ? renderer.native(renderer.screen.evaluate(time)) : renderer.frame(time))
                guard
                    let writer = CGImageDestinationCreateWithURL(
                        output as CFURL, UTType.png.identifier as CFString, 1, nil)
                else { throw ScreenError.invalid("PNG output") }
                CGImageDestinationAddImage(writer, image, nil)
                guard CGImageDestinationFinalize(writer) else { throw ScreenError.invalid("PNG write") }
                let state = renderer.screen.composition.evaluate(time)
                let record: [String: Any] = [
                    "status": "experimental", "width": image.width, "height": image.height,
                    "numerator": time.numerator, "denominator": time.denominator, "focus": state.focus,
                    "scroll": state.scroll, "velocity": state.velocity, "media_seconds": state.media.seconds,
                    "components": try JSONSerialization.jsonObject(
                        with: JSONEncoder().encode(renderer.screen.evaluate(time).components)),
                ]
                print(
                    String(
                        data: try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys]),
                        encoding: .utf8)!)
            } else if command == "video", args.count == 3 {
                let result = try await Exporter.video(
                    width: 1080, height: 1920, to: output, frames: progression ? 480 : 360,
                    draw: { try renderer.draw($0, into: $1) },
                    audioSample: { renderer.screen.composition.audioSample($0) })
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                print(String(data: try encoder.encode(result), encoding: .utf8)!)
            } else {
                throw ScreenError.invalid("Invalid experimental invocation")
            }
        } catch {
            FileHandle.standardError.write(Data("LyricsScreenProbe: \(error)\n".utf8))
            exit(1)
        }
    }
}
