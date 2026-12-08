// Extracts lyric timing from an iPhone screen recording of native Music in the full-screen lyrics view.
//
// Usage:
//   swift -O scripts/extract_music_reference.swift VIDEO OUTDIR [options]
//   swift scripts/extract_music_reference.swift --self-test
//
// Options:
//   --ocr-step N     OCR every Nth frame of the lyrics region (default 6, about 10 Hz at 60 fps)
//   --start S        first recording time (seconds) to analyze (default 0)
//   --end S          last recording time (seconds) to analyze (default: end of video)
//   --debug          also write samples.json (per-sample OCR result of the active line)
//
// The output is copyrighted lyrics text and timing. OUTDIR must be under the git-ignored reference-private/
// directory; the script refuses to run otherwise, before it creates anything.
// Times in the outputs are song times: song_time = recording_time - offset.
//
// Method summary: (0) OCR the elapsed/remaining labels and track the play/pause button while the player controls
// are visible, to estimate the recording-to-song offset; (1) OCR the lyrics region at a low rate and pick the active
// line (highest local contrast); consecutive samples with the same text and the same position form a segment;
// (2) decode every frame again and measure the brightness of each character box of each segment, then locate
// threshold crossings with linear interpolation between frames.

import AVFoundation
import CoreImage
import Foundation
import Vision

// MARK: - Pure logic

/// First upward crossing of `level` at or after index `from`, with linear interpolation between samples.
/// Returns nil if the series never reaches `level`.
func upwardCrossing(times: [Double], values: [Double], level: Double, from: Int = 0) -> Double? {
    guard times.count == values.count, !times.isEmpty, from < times.count else { return nil }
    if values[from] >= level { return times[from] }
    var i = from + 1
    while i < values.count {
        if values[i] >= level {
            let v0 = values[i - 1]
            let v1 = values[i]
            let f = v1 > v0 ? (level - v0) / (v1 - v0) : 1.0
            return times[i - 1] + f * (times[i] - times[i - 1])
        }
        i += 1
    }
    return nil
}

func median(_ xs: [Double]) -> Double {
    guard !xs.isEmpty else { return .nan }
    let s = xs.sorted()
    let n = s.count
    return n % 2 == 1 ? s[n / 2] : 0.5 * (s[n / 2 - 1] + s[n / 2])
}

/// Smooths with a 3-point median to suppress isolated compression artifacts.
func median3(_ v: [Double]) -> [Double] {
    guard v.count >= 3 else { return v }
    var out = v
    for i in 1..<(v.count - 1) {
        out[i] = [v[i - 1], v[i], v[i + 1]].sorted()[1]
    }
    return out
}

struct CharTiming {
    var onset: Double
    var full: Double
    var valid: Bool
    var censoredOnset: Bool
}

/// Onset and full times of one character from its brightness trace (10% and 90% between the level just before its
/// wipe and its lit level). The dim level is taken from the `plateauWindow` seconds before the rough 90% crossing, so
/// that a slow fade-in of the whole line (before the wipe) does not count as the onset.
func charTiming(
    times: [Double], values raw: [Double], lowFraction: Double = 0.1, highFraction: Double = 0.9,
    plateauWindow: Double = 0.6
) -> (timing: CharTiming, range: Double, dim: Double, lit: Double) {
    let invalid = (CharTiming(onset: .nan, full: .nan, valid: false, censoredOnset: false), 0.0, 0.0, 0.0)
    let values = median3(raw)
    guard let dim0 = values.min(), let lit = values.max(), times.count >= 2, lit > dim0 else { return invalid }
    guard let rough = upwardCrossing(times: times, values: values, level: dim0 + highFraction * (lit - dim0)) else {
        return invalid
    }
    let startIndex = times.firstIndex { $0 >= rough - plateauWindow } ?? 0
    var dim = Double.infinity
    for i in startIndex..<times.count where times[i] <= rough { dim = min(dim, values[i]) }
    let range = lit - dim
    guard range > 0 else { return invalid }
    let lowLevel = dim + lowFraction * range
    let highLevel = dim + highFraction * range
    let onset = upwardCrossing(times: times, values: values, level: lowLevel, from: startIndex)
    let full = upwardCrossing(times: times, values: values, level: highLevel, from: startIndex)
    let censored = startIndex == 0 && values[0] >= lowLevel
    let ok = onset != nil && full != nil
    return (
        CharTiming(onset: onset ?? .nan, full: full ?? .nan, valid: ok, censoredOnset: censored), range, dim, lit
    )
}

/// Normalized Levenshtein similarity in [0, 1].
func similarity(_ a: String, _ b: String) -> Double {
    let x = Array(a)
    let y = Array(b)
    if x.isEmpty && y.isEmpty { return 1 }
    if x.isEmpty || y.isEmpty { return 0 }
    var prev = Array(0...y.count)
    var cur = [Int](repeating: 0, count: y.count + 1)
    for i in 1...x.count {
        cur[0] = i
        for j in 1...y.count {
            cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
        }
        swap(&prev, &cur)
    }
    return 1 - Double(prev[y.count]) / Double(max(x.count, y.count))
}

struct LabelSample {
    var time: Double
    var value: Int
}

struct OffsetEstimate {
    var label: Int
    var intervalStart: Double
    var intervalEnd: Double
    var offset: Double { 0.5 * (intervalStart + intervalEnd) - Double(label) }
    var halfWidth: Double { 0.5 * (intervalEnd - intervalStart) }
}

/// Each change of the elapsed label from k-1 to k between two parsed frames bounds the update time; the song time at
/// that update is assumed to be k seconds (label shows floor of the song time, update latency unknown).
func offsetEstimates(from samples: [LabelSample]) -> [OffsetEstimate] {
    var out: [OffsetEstimate] = []
    guard samples.count >= 2 else { return out }
    for i in 1..<samples.count where samples[i].value == samples[i - 1].value + 1 {
        out.append(
            OffsetEstimate(label: samples[i].value, intervalStart: samples[i - 1].time, intervalEnd: samples[i].time))
    }
    return out
}

/// Indices of characters whose onsets break reading order: the complement of a longest run of onsets that never
/// falls by more than `tolerance`. A wipe moves in reading order, so an onset outside that run was measured while
/// the line was still scrolling into place or blurred, and the caller re-estimates it from its neighbors. NaN entries
/// are skipped and never reported. Ties are broken toward the earliest characters.
func outOfOrderIndices(_ onsets: [Double], tolerance: Double = 0.034) -> Set<Int> {
    let idx = onsets.indices.filter { !onsets[$0].isNaN }
    guard idx.count > 1 else { return [] }
    var length = [Int](repeating: 1, count: idx.count)
    var previous = [Int](repeating: -1, count: idx.count)
    for b in idx.indices {
        for a in 0..<b where onsets[idx[a]] <= onsets[idx[b]] + tolerance && length[a] + 1 > length[b] {
            length[b] = length[a] + 1
            previous[b] = a
        }
    }
    var k = length.indices.max { length[$0] < length[$1] || (length[$0] == length[$1] && $0 > $1) }!
    var kept = Set<Int>()
    while k >= 0 {
        kept.insert(idx[k])
        k = previous[k]
    }
    return Set(idx).subtracting(kept)
}

/// OCR languages that re-read the text of each extracted line for a lyric language code, or an empty list when the
/// detection OCR (Japanese, then English) already reads that language; nil for an unsupported code. The detection OCR
/// returns a box for every character but misreads Latin diacritics (a capital O with circumflex as "0", "ß" as "B"),
/// while these languages read them correctly but return one box per word, so they supply the text only.
func labelLanguages(for code: String) -> [String]? {
    let regions = ["en": "en-US", "es": "es-ES", "fr": "fr-FR", "de": "de-DE", "it": "it-IT", "pt": "pt-BR"]
    if code == "ja" { return [] }
    guard let primary = regions[code] else { return nil }
    return primary == "en-US" ? ["en-US"] : [primary, "en-US"]
}

/// Folds case and diacritics, for comparing characters read by different OCR languages.
func folded(_ s: String) -> String {
    s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
}

/// For every character of `target`, the indices of the `source` characters whose boxes it takes, from a minimum edit
/// alignment in which characters equal after folding cost nothing. A source character left unaligned (for example one
/// "i" of "ii" read for "ü") joins the box of an adjacent target character, preferring one that was misread, else the
/// one before it; a target character left unaligned shares the box of its neighbor. Returns nil when the texts are less than half similar after folding.
func transferMap(source: [String], target: [String]) -> [[Int]]? {
    guard !source.isEmpty, !target.isEmpty else { return nil }
    let a = source.map(folded)
    let b = target.map(folded)
    let n = a.count
    let m = b.count
    var cost = [[Int]](repeating: [Int](repeating: 0, count: m + 1), count: n + 1)
    for i in 0...n { cost[i][0] = i }
    for j in 0...m { cost[0][j] = j }
    for i in stride(from: 1, through: n, by: 1) {
        for j in stride(from: 1, through: m, by: 1) {
            let substitution = cost[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)
            cost[i][j] = min(cost[i - 1][j] + 1, cost[i][j - 1] + 1, substitution)
        }
    }
    guard 2 * cost[n][m] <= max(n, m) else { return nil }
    var map = [[Int]](repeating: [], count: m)
    var misread = Set<Int>()
    // Unaligned source characters with the number of target characters aligned before them.
    var unaligned: [(source: Int, before: Int)] = []
    var i = n
    var j = m
    while i > 0 || j > 0 {
        if i > 0, j > 0, cost[i][j] == cost[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1) {
            map[j - 1].insert(i - 1, at: 0)
            if a[i - 1] != b[j - 1] { misread.insert(j - 1) }
            i -= 1
            j -= 1
        } else if i > 0, cost[i][j] == cost[i - 1][j] + 1 {
            unaligned.append((i - 1, j))
            i -= 1
        } else {
            j -= 1
        }
    }
    for (source, before) in unaligned {
        let next = before < m ? before : nil
        let previous = before > 0 ? before - 1 : nil
        let k = next.map { misread.contains($0) } == true ? next! : (previous ?? next!)
        map[k].append(source)
        map[k].sort()
    }
    for k in map.indices where map[k].isEmpty {
        if let left = map[..<k].last(where: { !$0.isEmpty }) {
            map[k] = [left.last!]
        } else if let right = map[(k + 1)...].first(where: { !$0.isEmpty }) {
            map[k] = [right.first!]
        }
    }
    return map
}

/// Maps whitespace-separated words of `text` to ranges of the non-whitespace character list.
func wordRanges(text: String) -> [Range<Int>] {
    var out: [Range<Int>] = []
    var position = 0
    for word in text.split(whereSeparator: { $0.isWhitespace }) {
        out.append(position..<(position + word.count))
        position += word.count
    }
    return out
}

func selfTest() -> Bool {
    var failures = 0
    func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("FAIL: \(message)")
        }
    }
    // Slow fade-in (50 -> 100 over 0.5..1.0 s), plateau, then a wipe 100 -> 250 over 2.0..2.3 s.
    let times = (0..<240).map { Double($0) / 60.0 + 0.004 }
    let values: [Double] = times.map { t in
        if t < 0.5 { return 50 }
        if t < 1.0 { return 50 + (t - 0.5) * 100 }
        if t < 2.0 { return 100 }
        return t < 2.3 ? 100 + (t - 2.0) / 0.3 * 150 : 250
    }
    let r = charTiming(times: times, values: values)
    check(abs(r.timing.onset - 2.03) < 1e-6, "onset \(r.timing.onset)")
    check(abs(r.timing.full - 2.27) < 1e-6, "full \(r.timing.full)")
    check(r.timing.valid && !r.timing.censoredOnset, "valid")
    check(abs(r.range - 150) < 1e-9, "range \(r.range)")
    // A flat trace is invalid.
    let lit = charTiming(times: [0, 1, 2], values: [10, 10, 10])
    check(!lit.timing.valid, "flat trace invalid")
    let crossing = upwardCrossing(times: [0, 1], values: [0, 10], level: 2.5)
    check(crossing != nil && abs(crossing! - 0.25) < 1e-12, "interpolation")
    check(upwardCrossing(times: [0, 1], values: [0, 1], level: 5) == nil, "no crossing")
    // Median smoothing removes a one-sample spike.
    check(median3([0, 0, 9, 0, 0]) == [0, 0, 0, 0, 0], "median3")
    // Offsets: label k appears at 10.0 + k + 0.2 (+ jitter); estimates cluster at 10.2.
    var labels: [LabelSample] = []
    for k in 0...4 {
        for f in 0..<60 {
            let t = 10.0 + Double(k) + 0.2 + Double(f) / 60.0 - 0.5
            if t >= 10.0 { labels.append(LabelSample(time: t, value: k)) }
        }
    }
    labels.sort { $0.time < $1.time }
    let estimates = offsetEstimates(from: labels).map { $0.offset }
    check(estimates.count == 4, "estimate count \(estimates.count)")
    check(estimates.allSatisfy { abs($0 - 9.7) < 0.02 }, "estimates \(estimates)")
    // Words and characters.
    let ranges = wordRanges(text: "Got to be a joker, he")
    check(ranges.count == 6 && ranges[4] == 8..<14, "word ranges \(ranges)")
    check(wordRanges(text: "  ").isEmpty, "blank")
    check(outOfOrderIndices([1.0, 1.1, 1.2, 1.3]).isEmpty, "monotonic onsets")
    check(outOfOrderIndices([1.0, 1.1, 1.13, 1.12]).isEmpty, "jitter within tolerance")
    check(outOfOrderIndices([2.0, 1.0, 1.1, 1.2]) == [0], "early outlier \(outOfOrderIndices([2.0, 1.0, 1.1, 1.2]))")
    check(outOfOrderIndices([1.0, 1.1, 0.5, 1.2, .nan, 1.3]) == [2], "late dip, NaN skipped")
    check(outOfOrderIndices([1.0, 0.9]) == [1], "tie keeps the earlier character")
    check(labelLanguages(for: "de") == ["de-DE", "en-US"] && labelLanguages(for: "ja") == [], "languages")
    check(labelLanguages(for: "en") == ["en-US"] && labelLanguages(for: "xx") == nil, "unknown language")
    let chars: (String) -> [String] = { $0.filter { !$0.isWhitespace }.map { String($0) } }
    check(transferMap(source: chars("groBer"), target: chars("großer")) == [[0], [1], [2], [3], [4], [5]], "ß")
    check(transferMap(source: chars("0 ma"), target: chars("Ô ma")) == [[0], [1], [2]], "O circumflex")
    let umlaut = transferMap(source: chars("Diisen"), target: chars("Düsen"))
    check(umlaut == [[0], [1, 2], [3], [4], [5]], "ii read for ü \(String(describing: umlaut))")
    check(transferMap(source: chars("fur"), target: chars("für")) == [[0], [1], [2]], "u read for ü")
    check(transferMap(source: chars("Krieger"), target: chars("Feuerwerk")) == nil, "unrelated rows")
    check(isCreditRow("Text von: A, B") && isCreditRow("Écriture : A") && !isCreditRow("Dentro de mi"), "credit rows")
    check(similarity("abcd", "abcd") == 1 && similarity("abcd", "wxyz") == 0, "similarity")
    print(failures == 0 ? "self-test passed" : "self-test failed: \(failures)")
    return failures == 0
}

// MARK: - Geometry and pixels

struct Rect {
    var x0: Double
    var y0: Double
    var x1: Double
    var y1: Double
    var width: Double { x1 - x0 }
    var height: Double { y1 - y0 }
}

/// Read-only view of a locked BGRA pixel buffer.
struct Pixels {
    let base: UnsafePointer<UInt8>
    let width: Int
    let height: Int
    let stride: Int

    /// 256-bin luma histogram of the clamped rectangle (top-left pixel coordinates).
    func histogram(_ r: Rect, whiteness: Bool = false) -> (bins: [Int], count: Int) {
        var bins = [Int](repeating: 0, count: 256)
        let xa = max(0, Int(r.x0.rounded(.down)))
        let xb = min(width, Int(r.x1.rounded(.up)))
        let ya = max(0, Int(r.y0.rounded(.down)))
        let yb = min(height, Int(r.y1.rounded(.up)))
        guard xb > xa, yb > ya else { return (bins, 0) }
        var count = 0
        for y in ya..<yb {
            let row = base + y * stride
            for x in xa..<xb {
                let p = row + x * 4
                let l =
                    whiteness
                    ? Int(min(p[0], p[1], p[2])) : (77 * Int(p[2]) + 150 * Int(p[1]) + 29 * Int(p[0])) >> 8
                bins[l] += 1
                count += 1
            }
        }
        return (bins, count)
    }
}

/// Mean of the brightest `fraction` of pixels; robust to box size and to thin glyphs.
func brightMean(_ h: (bins: [Int], count: Int), fraction: Double) -> Double {
    guard h.count > 0 else { return 0 }
    let need = max(1, Int(Double(h.count) * fraction))
    var taken = 0
    var sum = 0.0
    var level = 255
    while level >= 0 && taken < need {
        let n = min(h.bins[level], need - taken)
        sum += Double(n * level)
        taken += n
        level -= 1
    }
    return sum / Double(taken)
}

func percentile(_ h: (bins: [Int], count: Int), _ p: Double) -> Double {
    guard h.count > 0 else { return 0 }
    let target = Int(Double(h.count - 1) * p)
    var acc = 0
    for level in 0..<256 {
        acc += h.bins[level]
        if acc > target { return Double(level) }
    }
    return 255
}

struct VideoError: Error, CustomStringConvertible {
    var description: String
}

/// Decodes all frames of the first video track in presentation order. The handler returns false to stop.
func forEachFrame(
    url: URL, startTime: Double, endTime: Double, handler: (Int, Double, CVPixelBuffer) -> Bool
) async throws {
    let asset = AVURLAsset(url: url)
    guard let track = try await asset.loadTracks(withMediaType: .video).first else {
        throw VideoError(description: "no video track")
    }
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(
        track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    output.alwaysCopiesSampleData = false
    reader.add(output)
    guard reader.startReading() else {
        throw VideoError(description: "cannot read: \(String(describing: reader.error))")
    }
    var index = 0
    var first: Double?
    while let sample = output.copyNextSampleBuffer() {
        let pts = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
        if first == nil { first = pts }
        let t = pts - (first ?? 0)
        defer { index += 1 }
        if t < startTime { continue }
        if t > endTime { break }
        guard let pb = CMSampleBufferGetImageBuffer(sample) else { continue }
        if !handler(index, t, pb) { break }
    }
    reader.cancelReading()
}

func withPixels<T>(_ pb: CVPixelBuffer, _ body: (Pixels) -> T) -> T {
    CVPixelBufferLockBaseAddress(pb, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
    let p = Pixels(
        base: CVPixelBufferGetBaseAddress(pb)!.assumingMemoryBound(to: UInt8.self),
        width: CVPixelBufferGetWidth(pb), height: CVPixelBufferGetHeight(pb),
        stride: CVPixelBufferGetBytesPerRow(pb))
    return body(p)
}

// MARK: - OCR

let ciContext = CIContext(options: [.useSoftwareRenderer: false])

func cropImage(_ pb: CVPixelBuffer, _ r: Rect, scale: Double = 1) -> CGImage? {
    let h = Double(CVPixelBufferGetHeight(pb))
    let ciRect = CGRect(x: r.x0, y: h - r.y1, width: r.width, height: r.height)
    var image = CIImage(cvPixelBuffer: pb).cropped(to: ciRect)
    image = image.transformed(by: CGAffineTransform(translationX: -ciRect.minX, y: -ciRect.minY))
    if scale != 1 { image = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale)) }
    return ciContext.createCGImage(image, from: image.extent)
}

struct CharBox {
    var ch: String
    var box: Rect
    var estimated: Bool
}

/// Advance width of a character in em for a bold proportional sans-serif face (approximate, Latin); CJK is 1.
func nominalAdvance(_ ch: String) -> Double {
    guard let c = ch.first else { return 1 }
    if isCJK(c) { return 1 }
    switch c {
    case "i", "j", "l", ".", ",", ":", ";", "'", "’", "!", "|": return 0.28
    case "f", "t", "r", "I", "(", ")", "-", "\"", "“", "”": return 0.37
    case "m": return 0.9
    case "w", "W", "M": return 0.82
    case "?", "？": return 0.56
    case "a", "b", "c", "d", "e", "g", "h", "k", "n", "o", "p", "q", "s", "u", "v", "x", "y", "z": return 0.58
    default: return c.isUppercase ? 0.68 : (c.isNumber ? 0.6 : 0.58)
    }
}

struct Row {
    var text: String
    var confidence: Double
    var box: Rect
    var chars: [CharBox]  // non-whitespace graphemes only
    /// Median of box width over the nominal advance width of the character: an estimate of the font size in pixels
    /// that does not depend on whether the row happens to hold narrow letters such as i and t.
    var fontSize: Double { median(chars.map { $0.box.width / nominalAdvance($0.ch) }) }
}

func recognize(_ cg: CGImage, languages: [String], fast: Bool = false) -> [VNRecognizedTextObservation] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = fast ? .fast : .accurate
    request.recognitionLanguages = languages
    request.usesLanguageCorrection = !fast
    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
    try? handler.perform([request])
    return request.results ?? []
}

func toFull(_ n: CGRect, in crop: Rect) -> Rect {
    let x0 = crop.x0 + Double(n.minX) * crop.width
    let x1 = crop.x0 + Double(n.maxX) * crop.width
    let y0 = crop.y0 + (1 - Double(n.maxY)) * crop.height
    let y1 = crop.y0 + (1 - Double(n.minY)) * crop.height
    return Rect(x0: x0, y0: y0, x1: x1, y1: y1)
}

func makeRow(_ obs: VNRecognizedTextObservation, crop: Rect) -> Row? {
    guard let cand = obs.topCandidates(1).first else { return nil }
    let s = cand.string
    let rowBox = toFull(obs.boundingBox, in: crop)
    var chars: [CharBox] = []
    var idx = s.startIndex
    var graphemeIndex = 0
    let total = max(1, s.count)
    while idx < s.endIndex {
        let next = s.index(after: idx)
        let g = String(s[idx..<next])
        if !g.allSatisfy({ $0.isWhitespace }) {
            if let bb = try? cand.boundingBox(for: idx..<next) {
                chars.append(CharBox(ch: g, box: toFull(bb.boundingBox, in: crop), estimated: false))
            } else {
                let w = rowBox.width / Double(total)
                let box = Rect(
                    x0: rowBox.x0 + w * Double(graphemeIndex), y0: rowBox.y0,
                    x1: rowBox.x0 + w * Double(graphemeIndex + 1), y1: rowBox.y1)
                chars.append(CharBox(ch: g, box: box, estimated: true))
            }
        }
        idx = next
        graphemeIndex += 1
    }
    return Row(text: s, confidence: Double(cand.confidence), box: rowBox, chars: chars)
}

/// The row read in the lyric language that covers `row`, with its text and the character boxes of `row` mapped onto
/// its characters, and for every new character the indices of the old characters whose boxes it took. Nil when no
/// candidate overlaps the row or the texts are too different.
func relabel(_ row: Row, from candidates: [Row]) -> (row: Row, map: [[Int]])? {
    func overlap(_ c: Row) -> Double { min(row.box.y1, c.box.y1) - max(row.box.y0, c.box.y0) }
    guard
        let match = candidates.filter({
            overlap($0) > 0.5 * min(row.box.height, $0.box.height) && abs($0.box.x0 - row.box.x0) < 60
        }).max(by: { overlap($0) < overlap($1) })
    else { return nil }
    let target = match.text.filter { !$0.isWhitespace }.map { String($0) }
    guard let map = transferMap(source: row.chars.map { $0.ch }, target: target) else { return nil }
    let chars = zip(target, map).map { ch, sources -> CharBox in
        let boxes = sources.map { row.chars[$0].box }
        let box = Rect(
            x0: boxes.map { $0.x0 }.min()!, y0: boxes.map { $0.y0 }.min()!, x1: boxes.map { $0.x1 }.max()!,
            y1: boxes.map { $0.y1 }.max()!)
        let estimated = sources.count != 1 || sources.contains { row.chars[$0].estimated }
        return CharBox(ch: ch, box: box, estimated: estimated)
    }
    return (Row(text: match.text, confidence: row.confidence, box: row.box, chars: chars), map)
}

func isCJK(_ c: Character) -> Bool {
    c.unicodeScalars.contains { s in
        (0x3040...0x30FF).contains(s.value) || (0x3400...0x9FFF).contains(s.value)
            || (0xFF00...0xFFEF).contains(s.value)
    }
}

/// Joins visual rows of one lyric line: no space between CJK text, one space otherwise.
func joinRows(_ rows: [String]) -> String {
    var out = ""
    for row in rows {
        let t = row.trimmingCharacters(in: .whitespaces)
        if let last = out.last, let first = t.first, !(isCJK(last) || isCJK(first)) {
            out += " "
        }
        out += t
    }
    return out
}

// MARK: - Active line detection

/// 8x8 grid of mean luma over the artwork thumbnail in the header; a large change means the track changed.
func artworkSignature(_ pb: CVPixelBuffer) -> [Double] {
    withPixels(pb) { px in
        var v: [Double] = []
        for by in 0..<8 {
            for bx in 0..<8 {
                let r = Rect(
                    x0: 100 + Double(bx) * 26, y0: 280 + Double(by) * 26, x1: 126 + Double(bx) * 26,
                    y1: 306 + Double(by) * 26)
                let h = px.histogram(r)
                var sum = 0.0
                for l in 0..<256 { sum += Double(l * h.bins[l]) }
                v.append(sum / Double(max(1, h.count)))
            }
        }
        return v
    }
}

/// Fewest characters on each side for a font-size comparison. The width-based estimate of a short row, such as the
/// last word of a wrapped line, is unreliable, so a wrapped continuation never counts as a different font.
let minCharsForSize = 8

/// True when `small` is set in a clearly smaller font than `large`. Sizes are medians over all characters of the
/// rows (see `Row.fontSize`); background vocals are about 0.7 of the lead size, and rows of one lead line differ by
/// far less. Both sides need `minCharsForSize` characters, otherwise the evidence is too weak and the answer is no.
func isSmallerFont(_ small: [Row], than large: [Row]) -> Bool {
    let a = small.flatMap { $0.chars }
    let b = large.flatMap { $0.chars }
    guard a.count >= minCharsForSize, b.count >= minCharsForSize else { return false }
    func size(_ chars: [CharBox]) -> Double { median(chars.map { $0.box.width / nominalAdvance($0.ch) }) }
    return size(a) < 0.8 * size(b)
}

/// A block of visual rows is a lead line, optionally with the smaller background vocals shown next to it.
struct ActiveLine {
    var time: Double
    var rows: [Row]
    var score: Double
    /// Rows of the background vocals shown with this lead line, in reading order; empty when there are none.
    var background: [Row] = []
    var text: String { joinRows(rows.map { $0.text }) }
    var backgroundText: String { joinRows(background.map { $0.text }) }
    var backgroundChars: [CharBox] { background.flatMap { $0.chars } }
    var confidence: Double { rows.map { $0.confidence }.reduce(0, +) / Double(max(1, rows.count)) }
    var top: Double { rows[0].box.y0 }
    var chars: [CharBox] { rows.flatMap { $0.chars } }
}

/// Detection OCR languages; `labelLanguages(for:)` re-reads the text of Latin languages.
let recognitionLanguages = ["ja-JP", "en-US"]

/// Credit labels of native Music on iOS 27 that precede the songwriter names after the last lyric line, in the
/// interface languages measured so far (`docs/measurements.md`).
func isCreditRow(_ text: String) -> Bool {
    let lower = text.lowercased()
    let prefixes = ["作成", "written by", "de:", "écriture", "ecriture", "text von", "scritto da", "autoria"]
    return prefixes.contains { lower.hasPrefix($0) }
}

let lyricsTop = 500.0
let lyricsBottom = 2450.0

func detectActiveLine(_ pb: CVPixelBuffer, time: Double, controlsVisible: Bool, verbose: Bool = false)
    -> (active: ActiveLine?, all: [ActiveLine])
{
    let width = Double(CVPixelBufferGetWidth(pb))
    let bottom = controlsVisible ? 1650.0 : lyricsBottom
    let crop = Rect(x0: 0, y0: lyricsTop, x1: width, y1: bottom)
    guard let cg = cropImage(pb, crop) else { return (nil, []) }
    var rows: [Row] = []
    for obs in recognize(cg, languages: recognitionLanguages) {
        guard let row = makeRow(obs, crop: crop) else { continue }
        guard row.text.contains(where: { $0.isLetter }), !row.chars.isEmpty, row.confidence >= 0.3 else { continue }
        // Player badge shown below the progress bar when the controls reappear.
        guard !row.text.contains("ロスレス"), !row.text.lowercased().contains("lossless") else { continue }
        // Songwriter credits shown after the last lyric line.
        guard !isCreditRow(row.text) else { continue }
        guard row.box.y0 > lyricsTop + 4, row.box.y1 < bottom - 4 else { continue }
        rows.append(row)
    }
    rows.sort { $0.box.y0 < $1.box.y0 }
    // Contrast of every row: the active line is sharp and bright, the other lines are blurred and dimmed.
    let rowScores: [Double] = withPixels(pb) { px in
        rows.map { r in
            let h = px.histogram(r.box)
            return percentile(h, 0.97) - percentile(h, 0.10)
        }
    }
    // Group visual rows into lyric lines: small vertical gap, the same left edge, a similar contrast and the same
    // font size. The gap is compared with the font size rather than the row height, which depends on the glyphs of the
    // row: a wrapped row with tall glyphs would otherwise join the next line.
    var groups: [[Int]] = []
    for i in rows.indices {
        if let last = groups.last, let p = last.last,
            rows[i].box.y0 - rows[p].box.y1 < 0.5 * max(rows[p].fontSize, rows[i].fontSize),
            abs(rows[i].box.x0 - rows[p].box.x0) < 60,
            min(rowScores[i], rowScores[p]) >= 0.3 * max(rowScores[i], rowScores[p]),
            !isSmallerFont([rows[i]], than: last.map { rows[$0] }),
            !isSmallerFont(last.map { rows[$0] }, than: [rows[i]])
        {
            groups[groups.count - 1].append(i)
        } else {
            groups.append([i])
        }
    }
    // A group in a smaller font right next to a group in a larger font is the background vocals of the larger one
    // (the nearer one when both neighbors qualify). Its contrast is not compared: it may be lit while the lead is not.
    var backgroundOf = [Int: [[Int]]]()
    var isBackground = Set<Int>()
    func lead(of k: Int, step: Int) -> Int? {
        let n = k + step
        guard groups.indices.contains(n) else { return nil }
        let (above, below) = step < 0 ? (groups[n], groups[k]) : (groups[k], groups[n])
        let gap = rows[below[0]].box.y0 - rows[above.last!].box.y1
        let tight = 0.8 * min(rows[above.last!].box.height, rows[below[0]].box.height)
        guard gap < tight, abs(rows[groups[n][0]].box.x0 - rows[groups[k][0]].box.x0) < 60,
            isSmallerFont(groups[k].map { rows[$0] }, than: groups[n].map { rows[$0] })
        else { return nil }
        return n
    }
    func gapBetween(_ a: Int, _ b: Int) -> Double {
        let (u, d) = a < b ? (a, b) : (b, a)
        return rows[groups[d][0]].box.y0 - rows[groups[u].last!].box.y1
    }
    for k in groups.indices {
        let candidates = [lead(of: k, step: -1), lead(of: k, step: 1)].compactMap { $0 }
        guard let n = candidates.min(by: { gapBetween(k, $0) < gapBetween(k, $1) }) else { continue }
        isBackground.insert(k)
        backgroundOf[n, default: []].append(groups[k])
    }
    // A group that is itself a background of a neighbor never takes background groups of its own.
    for k in isBackground { backgroundOf[k] = nil }
    let scored: [(Double, [Row], [Row])] = groups.indices.compactMap { k in
        guard !isBackground.contains(k) else { return nil }
        let g = groups[k]
        let bg = (backgroundOf[k] ?? []).flatMap { $0 }.sorted { $0 < $1 }.map { rows[$0] }
        return (g.map { rowScores[$0] }.reduce(0, +) / Double(g.count), g.map { rows[$0] }, bg)
    }
    if verbose {
        for (score, g, bg) in scored {
            for r in g + bg {
                print(
                    String(
                        format: "  score %.0f conf %.2f y %.0f-%.0f x %.0f-%.0f size %.0f %@", score, r.confidence,
                        r.box.y0, r.box.y1, r.box.x0, r.box.x1, r.fontSize, r.text))
            }
        }
    }
    let all = scored.map { ActiveLine(time: time, rows: $0.1, score: $0.0, background: $0.2) }
    guard let best = scored.max(by: { $0.0 < $1.0 }) else { return (nil, all) }
    // The active line is sharp and bright; the other lines are blurred and dimmed.
    let others = scored.filter { $0.0 != best.0 || $0.1[0].box.y0 != best.1[0].box.y0 }.map { $0.0 }
    guard best.0 >= 70, best.0 >= 1.8 * (others.max() ?? 0) else { return (nil, all) }
    return (ActiveLine(time: time, rows: best.1, score: best.0, background: best.2), all)
}

struct Segment {
    var samples: [ActiveLine] = []
    var extendedStart: Double?
    var startTime: Double { extendedStart ?? samples.first!.time }
    var endTime: Double { samples.last!.time }

    /// Most frequent text; ties broken by confidence. Returns the best sample for that text.
    var representative: ActiveLine {
        var counts: [String: (Int, Double)] = [:]
        for s in samples {
            let c = counts[s.text] ?? (0, 0)
            counts[s.text] = (c.0 + 1, max(c.1, s.confidence))
        }
        let bestText = counts.max { a, b in
            a.value.0 != b.value.0 ? a.value.0 < b.value.0 : a.value.1 < b.value.1
        }!.key
        // Background vocals may be missed in single samples: prefer samples that show them when most of them do.
        let sameText = samples.filter { $0.text == bestText }
        let withBackground = sameText.filter { !$0.background.isEmpty }
        let pool = withBackground.count * 2 >= sameText.count ? withBackground : sameText.filter { $0.background.isEmpty }
        return pool.max { $0.confidence < $1.confidence }!
    }
}

/// Splits time-ordered active-line samples (nil = none found) into segments of one stationary line.
func buildSegments(_ samples: [(Double, ActiveLine?)]) -> [Segment] {
    var segments: [Segment] = []
    var current = Segment()
    var misses = 0
    func close() {
        if current.samples.count >= 2 { segments.append(current) }
        current = Segment()
        misses = 0
    }
    for (_, active) in samples {
        guard let a = active else {
            misses += 1
            if misses > 2 { close() }
            continue
        }
        if current.samples.isEmpty {
            current.samples.append(a)
            continue
        }
        let ref = current.samples.last!
        let samePosition = abs(a.top - ref.top) < 20
        let sameText = similarity(a.text, ref.text) >= 0.5
        if samePosition && sameText {
            current.samples.append(a)
            misses = 0
        } else if samePosition && misses < 2 {
            // One or two mis-recognized samples at the same position do not split the segment.
            misses += 1
        } else {
            close()
            current.samples.append(a)
        }
    }
    close()
    // A short fragment followed shortly by the same text at the same position belongs to one line whose active
    // detection dropped out for a moment (for example while the wipe passes a bold word).
    var merged: [Segment] = []
    for seg in segments {
        if var prev = merged.last, prev.endTime - prev.startTime < 1.0,
            seg.startTime - prev.endTime <= 1.5,
            abs(seg.samples[0].top - prev.samples[0].top) < 20,
            similarity(seg.representative.text, prev.representative.text) >= 0.5
        {
            prev.samples += seg.samples
            merged[merged.count - 1] = prev
        } else {
            merged.append(seg)
        }
    }
    return merged
}

// MARK: - Sync from the player controls

struct SyncResult {
    var elapsed: [LabelSample] = []
    var remaining: [LabelSample] = []
    var estimates: [OffsetEstimate] = []
    var tapStart: Double?
    var tapEnd: Double?
    var controlsHiddenAt: Double?
}

func parseClock(_ raw: String) -> (negative: Bool, seconds: Int)? {
    let t = raw.replacingOccurrences(of: " ", with: "")
        .replacingOccurrences(of: "\u{2212}", with: "-").replacingOccurrences(of: "\u{2013}", with: "-")
    let parts = t.split(separator: ":")
    guard parts.count == 2 else { return nil }
    var minutesText = String(parts[0])
    let negative = minutesText.hasPrefix("-")
    if negative { minutesText.removeFirst() }
    guard let m = Int(minutesText), let s = Int(parts[1]), parts[1].count == 2, s < 60, m < 600 else { return nil }
    return (negative, m * 60 + s)
}

func analyzeControls(url: URL, startTime: Double) async throws -> SyncResult {
    var result = SyncResult()
    var features: [(Double, [Double])] = []
    var lastParsedTime: Double?
    var lastIndexWithLabel = -1
    try await forEachFrame(url: url, startTime: startTime, endTime: 20) { index, t, pb in
        let strip = Rect(x0: 40, y0: 1710, x1: 1160, y1: 1810)
        if let cg = cropImage(pb, strip, scale: 2) {
            for obs in recognize(cg, languages: ["en-US"]) {
                guard let text = obs.topCandidates(1).first?.string, let clock = parseClock(text) else { continue }
                let centerX = obs.boundingBox.midX
                if centerX < 0.3 && !clock.negative {
                    result.elapsed.append(LabelSample(time: t, value: clock.seconds))
                    lastParsedTime = t
                    lastIndexWithLabel = index
                } else if centerX > 0.7 && clock.negative {
                    result.remaining.append(LabelSample(time: t, value: clock.seconds))
                }
            }
        }
        // Play/pause button: coarse block means of the luma of a 140 px square at the bottom center.
        let button = withPixels(pb) { px -> [Double] in
            var v: [Double] = []
            for by in 0..<10 {
                for bx in 0..<10 {
                    let r = Rect(
                        x0: 520 + Double(bx) * 14, y0: 1880 + Double(by) * 14, x1: 534 + Double(bx) * 14,
                        y1: 1894 + Double(by) * 14)
                    let h = px.histogram(r)
                    var s = 0.0
                    for l in 0..<256 { s += Double(l * h.bins[l]) }
                    v.append(s / Double(max(1, h.count)))
                }
            }
            return v
        }
        features.append((t, button))
        if let last = lastParsedTime, t - last > 1.5, index - lastIndexWithLabel > 90 {
            result.controlsHiddenAt = last
            return false
        }
        return true
    }
    result.estimates = offsetEstimates(from: result.elapsed)
    // Tap: frames where the button region changes between consecutive frames (play icon morphs to pause icon),
    // limited to the period before the controls fade.
    var diffs: [(Double, Double)] = []
    for i in 1..<max(1, features.count) {
        let d = zip(features[i].1, features[i - 1].1).map { abs($0 - $1) }.reduce(0, +) / 100
        diffs.append((features[i].0, d))
    }
    let limit = result.elapsed.first(where: { $0.value >= 2 })?.time ?? 5.0
    let window = diffs.filter { $0.0 <= limit }
    if let peak = window.map({ $0.1 }).max(), peak > 1 {
        let active = window.filter { $0.1 > 0.2 * peak }
        result.tapStart = active.first?.0
        result.tapEnd = active.last?.0
    }
    return result
}

// MARK: - Output helpers

func csvEscape(_ s: String) -> String {
    s.contains(",") || s.contains("\"") ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s
}

func fmt(_ x: Double) -> String { String(format: "%.3f", x) }

func writeJSON(_ obj: Any, to url: URL) throws {
    let data = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: url)
}

func isGitIgnored(_ path: String) -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    p.arguments = ["check-ignore", "-q", path]
    p.standardError = FileHandle.nullDevice
    p.standardOutput = FileHandle.nullDevice
    do {
        try p.run()
        p.waitUntilExit()
        return p.terminationStatus == 0
    } catch { return false }
}

// MARK: - Main

struct LineResult {
    var segment: Segment
    var text: String
    var chars: [CharBox]
    var timings: [CharTiming]
    var confidence: Double
    var flags: [String]
    var backgroundText = ""
    var backgroundChars: [CharBox] = []
    var backgroundTimings: [CharTiming] = []
}

/// Timings of the background characters of one line. Characters without a measurable wipe take the interpolation of
/// their neighbors; when none is measurable the result is empty and the background gets no timing.
func backgroundTimings(times: [Double], traces: [[Double]]) -> [CharTiming] {
    var timings: [CharTiming] = []
    var ranges: [Double] = []
    for trace in traces {
        let r = charTiming(times: times, values: trace)
        timings.append(r.timing)
        ranges.append(r.range)
    }
    let typical = median(ranges)
    for c in timings.indices where !timings[c].valid || ranges[c] < 0.4 * typical { timings[c].valid = false }
    let validIdx = timings.indices.filter { timings[$0].valid }
    guard !validIdx.isEmpty else { return [] }
    for c in timings.indices where !timings[c].valid {
        let a = validIdx.last { $0 < c }.map { timings[$0] }
        let b = validIdx.first { $0 > c }.map { timings[$0] }
        let onset = [a?.full, b?.onset].compactMap { $0 }
        timings[c].onset = onset.reduce(0, +) / Double(onset.count)
        timings[c].full = onset.reduce(0, +) / Double(onset.count)
    }
    return timings
}

func main() async throws {
    var args = Array(CommandLine.arguments.dropFirst())
    if args.contains("--self-test") {
        exit(selfTest() ? 0 : 1)
    }
    func option(_ name: String) -> String? {
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        let v = args[i + 1]
        args.removeSubrange(i...(i + 1))
        return v
    }
    let step = Int(option("--ocr-step") ?? "6") ?? 6
    let startTime = Double(option("--start") ?? "0") ?? 0
    let endTime = Double(option("--end") ?? "1e9") ?? 1e9
    let probe = option("--probe").flatMap { Double($0) }
    let language = option("--language")
    var relabelLanguages: [String] = []
    if let language {
        guard let languages = labelLanguages(for: language) else {
            print("unsupported --language \(language): use en, es, fr, de, it, pt or ja")
            exit(2)
        }
        relabelLanguages = languages
    }
    let debug = args.contains("--debug")
    args.removeAll { $0 == "--debug" }
    guard args.count == 2 else {
        print(
            "usage: extract_music_reference.swift VIDEO OUTDIR [--language CODE] [--ocr-step N] [--start S]"
                + " [--end S] [--debug]")
        print("       extract_music_reference.swift --self-test")
        exit(2)
    }
    let videoURL = URL(fileURLWithPath: args[0])
    let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
    guard isGitIgnored(outDir.appendingPathComponent("probe").path) else {
        print("refusing to write: \(outDir.path) is not git-ignored (use a directory under reference-private/)")
        exit(2)
    }
    try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

    if let probe {
        try await forEachFrame(url: videoURL, startTime: probe, endTime: probe + 1) { _, t, pb in
            print("t=\(fmt(t))")
            _ = detectActiveLine(pb, time: t, controlsVisible: false, verbose: true)
            return false
        }
        exit(0)
    }
    // Pass 0: sync from the player controls.
    print("pass 0: player controls ...")
    let sync = try await analyzeControls(url: videoURL, startTime: 0)
    let offsets = sync.estimates.map { $0.offset }
    let offset = offsets.isEmpty ? (sync.tapStart ?? 0) : median(offsets)
    let spread = (offsets.max() ?? 0) - (offsets.min() ?? 0)
    let controlsEnd = (sync.controlsHiddenAt ?? 0) + 1.0
    print(
        "  elapsed transitions: \(offsets.count), offset median \(fmt(offset)) s, spread \(fmt(spread)) s, "
            + "controls until ~\(fmt(controlsEnd)) s"
    )

    // Pass 1: OCR sampling of the lyrics region.
    print("pass 1: OCR sampling every \(step) frames ...")
    var samples: [(Double, ActiveLine?)] = []
    var candidates: [[ActiveLine]] = []
    var frameTimes: [Double] = []
    var artwork: [Double]?
    var trackEnd: Double?
    var changeRun = 0
    let began = Date()
    try await forEachFrame(url: videoURL, startTime: startTime, endTime: endTime) { index, t, pb in
        frameTimes.append(t)
        if index % step == 0 {
            if t >= controlsEnd {
                let sig = artworkSignature(pb)
                if let ref = artwork {
                    let diff = zip(sig, ref).map { abs($0 - $1) }.reduce(0, +) / Double(sig.count)
                    changeRun = diff > 20 ? changeRun + 1 : 0
                    if changeRun >= 3 {
                        trackEnd = t - 2 * Double(step) / 60
                        return false
                    }
                } else {
                    artwork = sig
                }
            }
            let d = detectActiveLine(pb, time: t, controlsVisible: t < controlsEnd)
            samples.append((t, d.active))
            candidates.append(d.all)
            if samples.count % 100 == 0 {
                print("  \(samples.count) samples, t=\(fmt(t)) s, \(Int(Date().timeIntervalSince(began))) s elapsed")
            }
        }
        return true
    }
    if let trackEnd {
        print("  artwork changed (next track) at recording time ~\(fmt(trackEnd)) s; analysis stops there")
    }
    var segments = buildSegments(samples).filter { $0.representative.confidence >= 0.4 }
    // Extend each segment backwards over samples where the same line already sits at the same position but is not
    // yet bright, so that the dim level before the wipe is observed.
    var lowerBound = -Double.infinity
    for k in segments.indices {
        let seg = segments[k]
        var first = samples.firstIndex { $0.0 >= seg.startTime }!
        while first > 0, samples[first - 1].0 > lowerBound {
            let hit = candidates[first - 1].contains {
                abs($0.top - seg.samples[0].top) < 20
                    && similarity($0.text, seg.samples[0].text) >= 0.5
            }
            if !hit { break }
            first -= 1
        }
        segments[k].extendedStart = samples[first].0
        lowerBound = seg.endTime
    }
    let sampleSpacing = median(zip(samples.dropFirst(), samples).map { $0.0 - $1.0 })
    print("  \(samples.count) samples, \(segments.count) segments, sample spacing \(fmt(sampleSpacing)) s")
    if debug {
        let rows: [[String: Any]] = samples.map { s in
            ["t": s.0, "text": s.1?.text ?? "", "top": s.1?.top ?? -1, "score": s.1?.score ?? 0]
        }
        try writeJSON(rows, to: outDir.appendingPathComponent("samples.json"))
    }

    // Pass 2: per-frame brightness of each character box.
    print("pass 2: per-frame brightness ...")
    var reps = segments.map { $0.representative }
    var labelRows = [Int: [Row]]()
    var traceTimes = [[Double]](repeating: [], count: segments.count)
    var traces = segments.indices.map { i in [[Double]](repeating: [], count: reps[i].chars.count) }
    var backgroundTraces = segments.indices.map { i in
        [[Double]](repeating: [], count: reps[i].backgroundChars.count)
    }
    let windows = segments.map { ($0.startTime, $0.endTime + sampleSpacing * 0.9) }
    try await forEachFrame(url: videoURL, startTime: startTime, endTime: endTime) { _, t, pb in
        // Re-read the text of every representative frame in the lyric language.
        if !relabelLanguages.isEmpty, let i = reps.firstIndex(where: { abs($0.time - t) < 1e-6 }) {
            let crop = Rect(x0: 0, y0: lyricsTop, x1: Double(CVPixelBufferGetWidth(pb)), y1: lyricsBottom)
            if let cg = cropImage(pb, crop) {
                labelRows[i] = recognize(cg, languages: relabelLanguages).compactMap { makeRow($0, crop: crop) }
            }
        }
        for (i, w) in windows.enumerated() where t >= w.0 && t <= w.1 {
            withPixels(pb) { px in
                for (c, cb) in reps[i].chars.enumerated() {
                    traces[i][c].append(brightMean(px.histogram(cb.box, whiteness: true), fraction: 0.05))
                }
                for (c, cb) in reps[i].backgroundChars.enumerated() {
                    backgroundTraces[i][c].append(brightMean(px.histogram(cb.box, whiteness: true), fraction: 0.05))
                }
            }
            traceTimes[i].append(t)
        }
        return true
    }

    // Text read in the lyric language replaces the detection text; the trace of a character merged from several boxes
    // is their mean.
    var relabelMisses = 0
    for (i, candidates) in labelRows {
        func apply(_ rows: [Row], _ series: [[Double]]) -> ([Row], [[Double]])? {
            var newRows: [Row] = []
            var newSeries: [[Double]] = []
            var offset = 0
            for row in rows {
                guard let r = relabel(row, from: candidates) else { return nil }
                newRows.append(r.row)
                for sources in r.map {
                    let picked = sources.map { series[offset + $0] }
                    let count = picked.map { $0.count }.min() ?? 0
                    newSeries.append(
                        (0..<count).map { f in picked.map { $0[f] }.reduce(0, +) / Double(picked.count) })
                }
                offset += row.chars.count
            }
            return (newRows, newSeries)
        }
        guard let lead = apply(reps[i].rows, traces[i]) else {
            relabelMisses += 1
            continue
        }
        reps[i].rows = lead.0
        traces[i] = lead.1
        if !reps[i].background.isEmpty, let bg = apply(reps[i].background, backgroundTraces[i]) {
            reps[i].background = bg.0
            backgroundTraces[i] = bg.1
        }
    }
    if !relabelLanguages.isEmpty {
        let relabeled = segments.count - relabelMisses
        print("  text re-read in \(relabelLanguages[0]) for \(relabeled) of \(segments.count) lines")
    }

    // Drop trailing frames in which the line has already started to scroll away: the first character, lit long
    // before the line ends, falls back to the dim level.
    for i in segments.indices where !traces[i].isEmpty && !traceTimes[i].isEmpty {
        let lead = traces[i][0]
        let top = lead.max() ?? 0
        var keep = lead.count
        while keep > 2 && lead[keep - 1] < 0.7 * top { keep -= 1 }
        if keep < lead.count {
            traceTimes[i].removeLast(lead.count - keep)
            for c in traces[i].indices { traces[i][c].removeLast(traces[i][c].count - keep) }
            for c in backgroundTraces[i].indices {
                backgroundTraces[i][c].removeLast(max(0, backgroundTraces[i][c].count - keep))
            }
        }
    }
    if debug {
        let dump: [[String: Any]] = segments.indices.map { i in
            ["times": traceTimes[i], "chars": reps[i].chars.map { $0.ch }, "values": traces[i]]
        }
        try writeJSON(dump, to: outDir.appendingPathComponent("traces.json"))
    }
    // Per-line timings.
    var lines: [LineResult] = []
    for (i, seg) in segments.enumerated() {
        let rep = reps[i]
        var timings: [CharTiming] = []
        var ranges: [Double] = []
        for c in rep.chars.indices {
            let r = charTiming(times: traceTimes[i], values: traces[i][c])
            timings.append(r.timing)
            ranges.append(r.range)
        }
        var flags: [String] = []
        let typical = median(ranges)
        // Characters with little contrast (punctuation) take the interpolation of their neighbors.
        for c in timings.indices where !timings[c].valid || ranges[c] < 0.4 * typical {
            timings[c].valid = false
        }
        // A line that is already lit when it becomes active, such as the last line while the song ends or a fragment
        // split off a line by a detection dropout, has no wipe to measure.
        let measured = timings.filter { $0.valid }.count
        if timings.count >= 4, 2 * measured < timings.count {
            print(
                "  dropped segment at recording \(fmt(seg.startTime)) s: no measurable wipe "
                    + "(\(measured) of \(timings.count) chars)")
            continue
        }
        // Onsets out of reading order were measured while the line was still moving into place.
        let disordered = outOfOrderIndices(timings.map { $0.valid ? $0.onset : .nan })
        for c in disordered { timings[c].valid = false }
        if !disordered.isEmpty { flags.append("\(disordered.count) out-of-order chars re-estimated") }
        let validIdx = timings.indices.filter { timings[$0].valid }
        // A line whose characters all light at once is a scroll transient, not a wipe.
        let validOnsets = validIdx.map { timings[$0].onset }
        if validOnsets.count >= 5, let lo = validOnsets.min(), let hi = validOnsets.max(), hi - lo < 0.2 {
            print("  dropped segment at recording \(fmt(seg.startTime)) s: no wipe (onset span \(fmt(hi - lo)) s)")
            continue
        }
        var estimated = 0
        for c in timings.indices where !timings[c].valid {
            guard !validIdx.isEmpty else { break }
            let before = validIdx.last { $0 < c }
            let after = validIdx.first { $0 > c }
            let a = before.map { timings[$0] }
            let b = after.map { timings[$0] }
            let onset = [a?.full, b?.onset].compactMap { $0 }
            let full = [a?.full, b?.onset].compactMap { $0 }
            timings[c].onset = onset.reduce(0, +) / Double(onset.count)
            timings[c].full = full.reduce(0, +) / Double(full.count)
            estimated += 1
        }
        if estimated > 0 { flags.append("\(estimated) low-contrast chars interpolated") }
        if validIdx.isEmpty { flags.append("no measurable chars") }
        if timings.first?.censoredOnset == true { flags.append("onset before window (censored)") }
        if rep.confidence < 0.5 { flags.append(String(format: "low OCR confidence %.2f", rep.confidence)) }
        if rep.chars.contains(where: { $0.estimated }) { flags.append("char boxes estimated") }
        var result = LineResult(
            segment: seg, text: rep.text, chars: rep.chars, timings: timings, confidence: rep.confidence,
            flags: flags)
        if !rep.background.isEmpty {
            let bgTimings = backgroundTimings(times: traceTimes[i], traces: backgroundTraces[i])
            if bgTimings.count == rep.backgroundChars.count {
                result.backgroundText = rep.backgroundText
                result.backgroundChars = rep.backgroundChars
                result.backgroundTimings = bgTimings
            } else {
                result.flags.append("background vocals without a measurable wipe")
                result.backgroundText = rep.backgroundText
            }
        }
        lines.append(result)
    }

    // Monotonicity checks and outputs (song time = recording time - offset).
    var lyricsOut = ""
    var linesCSV = "start_time,end_time,lyrics_line\n"
    var wordsCSV = "word_start,word_end\n"
    var charsJSON: [[String: Any]] = []
    var nonMonotonic = 0
    var previousStart = -Double.infinity
    var wordTotal = 0
    for (n, line) in lines.enumerated() {
        let onsets = line.timings.map { $0.onset - offset }
        let fulls = line.timings.map { $0.full - offset }
        guard let start = onsets.first, let end = fulls.last, start.isFinite, end.isFinite else {
            print("  line \(n + 1): not measurable, skipped")
            continue
        }
        var monotonic = true
        for c in 1..<max(1, onsets.count) where onsets[c] < onsets[c - 1] - 0.034 || fulls[c] < fulls[c - 1] - 0.034 {
            monotonic = false
        }
        if start < previousStart - 0.034 || end < start - 0.034 { monotonic = false }
        if !monotonic { nonMonotonic += 1 }
        previousStart = start
        // Background vocals follow the lead text in parentheses, the syntax of `ilyrics align` input.
        let written = line.backgroundText.isEmpty ? line.text : "\(line.text) (\(line.backgroundText))"
        lyricsOut += written + "\n"
        linesCSV += "\(fmt(start)),\(fmt(end)),\(csvEscape(written))\n"
        for r in wordRanges(text: line.text) where r.upperBound <= onsets.count {
            wordsCSV += "\(fmt(onsets[r.lowerBound])),\(fmt(fulls[r.upperBound - 1]))\n"
            wordTotal += 1
        }
        var charEntries: [[String: Any]] = []
        for (c, cb) in line.chars.enumerated() {
            charEntries.append([
                "char": cb.ch, "onset": onsets[c], "full": fulls[c], "interpolated": !line.timings[c].valid,
            ])
        }
        var entry: [String: Any] = [
            "line": n + 1, "text": line.text, "ocr_confidence": line.confidence, "monotonic": monotonic,
            "flags": line.flags, "chars": charEntries,
        ]
        if !line.backgroundText.isEmpty {
            var bgEntries: [[String: Any]] = []
            for (c, cb) in line.backgroundChars.enumerated() {
                let t = line.backgroundTimings[c]
                bgEntries.append(["char": cb.ch, "onset": t.onset - offset, "full": t.full - offset])
            }
            entry["background"] = ["text": line.backgroundText, "chars": bgEntries]
        }
        charsJSON.append(entry)
    }
    try lyricsOut.write(to: outDir.appendingPathComponent("lyrics.txt"), atomically: true, encoding: .utf8)
    try linesCSV.write(to: outDir.appendingPathComponent("lines.csv"), atomically: true, encoding: .utf8)
    try wordsCSV.write(to: outDir.appendingPathComponent("words.csv"), atomically: true, encoding: .utf8)
    try writeJSON(["lines": charsJSON], to: outDir.appendingPathComponent("chars.json"))
    let syncJSON: [String: Any] = [
        "song_time_equals": "recording_time - offset_seconds",
        "offset_seconds": offset,
        "offset_estimates": sync.estimates.map {
            [
                "elapsed_label_seconds": $0.label,
                "update_between_recording_times": [$0.intervalStart, $0.intervalEnd],
                "offset": $0.offset, "half_width": $0.halfWidth,
            ]
        },
        "offset_median": offset, "offset_spread": spread,
        "tap_play_to_pause_recording_time": ["first_change": sync.tapStart as Any, "last_change": sync.tapEnd as Any],
        "controls_hidden_after_recording_time": sync.controlsHiddenAt as Any,
        "remaining_label_samples_count": sync.remaining.count,
        "elapsed_label_sequence": sync.elapsed.reduce(into: [[Double]]()) { acc, s in
            if acc.last?[1] != Double(s.value) { acc.append([s.time, Double(s.value)]) }
        },
        "remaining_label_sequence": sync.remaining.reduce(into: [[Double]]()) { acc, s in
            if acc.last?[1] != Double(s.value) { acc.append([s.time, Double(s.value)]) }
        },
        "method":
            "Elapsed label is OCRed on every frame while the controls are visible. A change k-1 -> k between "
            + "consecutive parsed frames bounds the label update time; the estimate is the interval midpoint minus "
            + "k, assuming the label shows floor(song time) with zero update latency (unknown). Uncertainty is at "
            + "least one frame (1/60 s) plus the unknown latency.",
    ]
    try writeJSON(syncJSON, to: outDir.appendingPathComponent("sync.json"))

    // Summary.
    print("---- summary ----")
    print("video: \(videoURL.lastPathComponent), frames analyzed: \(frameTimes.count)")
    print(
        "offset: median \(fmt(offset)) s from \(offsets.count) estimates \(offsets.map { fmt($0) }), "
            + "spread \(fmt(spread)) s"
    )
    if let a = sync.tapStart, let b = sync.tapEnd { print("play->pause icon change: recording \(fmt(a))..\(fmt(b)) s") }
    print("lines found: \(lines.count), words: \(wordTotal), non-monotonic lines: \(nonMonotonic)")
    for (n, line) in lines.enumerated() where !line.flags.isEmpty {
        print("  line \(n + 1) [\(fmt(line.segment.startTime - offset)) s]: \(line.flags.joined(separator: "; "))")
    }
}

try await main()
