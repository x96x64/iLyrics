import Foundation

/// Acoustic evidence behind an alignment, kept so that the lyric checks can compare the text with the recording.
public struct AlignmentEvidence: Sendable {
    /// Log-probabilities per 20-ms frame.
    public let emissions: [[Double]]
    /// Vocal activity of `VocalRules.activity`, one level per 20-ms frame, and its 99th percentile.
    public let level: [Double]
    public let reference: Double
    public let vocabulary: [String: Int]
    public let blank: Int
    public let japanese: Bool
    public init(
        emissions: [[Double]], level: [Double], reference: Double, vocabulary: [String: Int], blank: Int, japanese: Bool
    ) {
        self.emissions = emissions
        self.level = level
        self.reference = reference
        self.vocabulary = vocabulary
        self.blank = blank
        self.japanese = japanese
    }
}

/// A suspected error in the lyric text, found by comparing the text with the recording.
public struct LyricWarning: Equatable, Sendable {
    public enum Kind: String, Sendable {
        /// Sung material outside every line interval that resembles words of the lyrics.
        case missingLine = "missing_line"
        /// A line the recording does not support: silent, or accepted with very poor agreement.
        case extraLine = "extra_line"
        /// A line that repeats the text of an adjacent line, which the recording supports only once.
        case duplicateLine = "duplicate_line"
    }
    public let kind: Kind
    /// The 0-based line index for `extraLine` and `duplicateLine`; nil for `missingLine`.
    public let line: Int?
    /// The interval in microseconds that the warning refers to.
    public let interval: [Int]
    public init(kind: Kind, line: Int?, interval: [Int]) {
        self.kind = kind
        self.line = line
        self.interval = interval
    }
}

/// Detection of probable lyric-text errors. Every threshold is a heuristic tuned on seven private recordings
/// (four English, three Japanese); the rules favour zero false warnings on correct lyrics over recall.
public enum LyricChecks {
    /// A silent line spans at least this long and is active for less than `silentFraction` of it (heuristic).
    static let silentMinimumMicroseconds = 1_500_000
    static let silentFraction = 0.2
    /// An accepted English line is extra when both of its scores are at or below these values (heuristic).
    static let extraSupport = -5.5
    static let extraSimilarity = 0.15
    /// Adjacent lines are copies of one another when their normalized texts are at least this similar (heuristic).
    static let duplicateTextSimilarity = 0.85
    /// In a run of copies, a member is the supported occurrence at or above these scores (heuristic).
    static let duplicateAnchorSupport = -2.5
    static let duplicateAnchorSimilarity = 0.6
    /// ... and every other member is a duplicate at or below these scores (heuristic).
    static let duplicateSupport = -4.0
    static let duplicateSimilarity = 0.3
    /// An uncovered run of activity is merged with another within this many frames (heuristic).
    static let mergeFrames = 25
    /// English: a gap needs this much activity, this many letter frames and one word of the lyrics (heuristic).
    static let englishGapSeconds = 2.5
    static let englishGapLetters = 8
    /// Japanese: the recognizer alphabet does not spell the lyrics, so only activity and letter frames count.
    static let japaneseGapSeconds = 3.0
    static let japaneseGapLetters = 8

    /// - Parameters:
    ///   - rows: the alignment rows.
    ///   - intervals: the final interval of every row by id (the estimate, or the fill of a placed line).
    ///   - skipped: ids that are never reported, such as background phrases.
    public static func detect(
        rows: [LineAlignment], intervals: [Int: [Int]], evidence: AlignmentEvidence, skipped: Set<Int> = []
    ) -> [LyricWarning] {
        var warnings = [LyricWarning]()
        let duplicates = duplicateLines(rows: rows, skipped: skipped)
        let frame = VocalRules.frameMicroseconds
        let threshold = evidence.reference - VocalRules.onsetActivityDB
        let level = evidence.level
        for row in rows where !skipped.contains(row.id) {
            guard let interval = intervals[row.id], interval.count == 2 else { continue }
            if duplicates.contains(row.id) {
                warnings.append(LyricWarning(kind: .duplicateLine, line: row.id, interval: interval))
                continue
            }
            let length = interval[1] - interval[0]
            if length >= silentMinimumMicroseconds {
                let lo = max(0, interval[0] / frame)
                let hi = max(lo, min(level.count, interval[1] / frame))
                let active = (lo..<hi).filter { level[$0] > threshold }.count
                if Double(active * frame) / Double(length) < silentFraction {
                    warnings.append(LyricWarning(kind: .extraLine, line: row.id, interval: interval))
                    continue
                }
            }
            if evidence.japanese || row.estimate == nil || row.flags.contains("repeated_occurrence_requires_review") {
                continue
            }
            if let support = row.support, let similarity = row.similarity,
                support <= extraSupport, similarity <= extraSimilarity
            {
                warnings.append(LyricWarning(kind: .extraLine, line: row.id, interval: interval))
            }
        }
        warnings.append(contentsOf: missing(rows: rows, intervals: intervals, evidence: evidence))
        return warnings
    }

    /// Ids of lines that copy an adjacent line which the recording supports and are themselves poorly supported.
    /// A legitimately repeated line scores well at every occurrence, so only the weak members of a run are reported.
    static func duplicateLines(rows: [LineAlignment], skipped: Set<Int>) -> Set<Int> {
        let candidates = rows.filter { !skipped.contains($0.id) }
        let keys = candidates.map { Array($0.text.lowercased().filter { $0.isLetter || $0.isNumber }) }
        var result = Set<Int>()
        var start = 0
        while start < candidates.count {
            var end = start + 1
            while end < candidates.count, !keys[start].isEmpty,
                similarity(keys[start], keys[end]) >= duplicateTextSimilarity
            {
                end += 1
            }
            let group = candidates[start..<end]
            let anchored = group.contains {
                ($0.support ?? -.infinity) >= duplicateAnchorSupport
                    && ($0.similarity ?? 0) >= duplicateAnchorSimilarity
            }
            if group.count > 1, anchored {
                for row in group {
                    if let support = row.support, let score = row.similarity,
                        support <= duplicateSupport, score <= duplicateSimilarity
                    {
                        result.insert(row.id)
                    }
                }
            }
            start = end
        }
        return result
    }

    /// 1 minus the edit distance over the longer length.
    private static func similarity(_ a: [Character], _ b: [Character]) -> Double {
        let longer = max(a.count, b.count)
        if longer == 0 { return 1 }
        var previous = Array(0...b.count)
        for i in 1...max(1, a.count) where !a.isEmpty {
            var current = [i] + [Int](repeating: 0, count: b.count)
            for j in 1...max(1, b.count) where !b.isEmpty {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return 1 - Double(previous[b.count]) / Double(longer)
    }

    private static func missing(
        rows: [LineAlignment], intervals: [Int: [Int]], evidence: AlignmentEvidence
    ) -> [LyricWarning] {
        let level = evidence.level
        let n = min(level.count, evidence.emissions.count)
        let frame = VocalRules.frameMicroseconds
        let threshold = evidence.reference - VocalRules.onsetActivityDB
        var covered = [Bool](repeating: false, count: n)
        for interval in intervals.values where interval.count == 2 {
            let lo = max(0, interval[0] / frame)
            let hi = min(n, (interval[1] + frame - 1) / frame)
            if lo < hi { for f in lo..<hi { covered[f] = true } }
        }
        var runs = [(start: Int, end: Int)]()
        var start: Int?
        for f in 0...n {
            let on = f < n && level[f] > threshold && !covered[f]
            if on, start == nil { start = f }
            if !on, let s = start {
                if let last = runs.last, s - last.end <= mergeFrames {
                    runs[runs.count - 1].end = f
                } else {
                    runs.append((s, f))
                }
                start = nil
            }
        }
        let alphabet = Dictionary(
            uniqueKeysWithValues: evidence.vocabulary.compactMap { $0.key.count == 1 ? ($0.value, $0.key) : nil })
        let words = lyricWords(rows)
        var result = [LyricWarning]()
        for (a, b) in runs {
            var activeFrames = 0
            var letters = 0
            var decoded = ""
            var previous = -1
            for f in a..<b {
                if level[f] > threshold && !covered[f] { activeFrames += 1 }
                let e = evidence.emissions[f]
                var best = 0
                for k in 1..<e.count where e[k] > e[best] { best = k }
                if best != evidence.blank, let c = alphabet[best] {
                    if c != "|" { letters += 1 }
                    if best != previous { decoded += c == "|" ? " " : c }
                }
                previous = best
            }
            let seconds = Double(activeFrames * frame) / 1_000_000
            let ok: Bool
            if evidence.japanese {
                ok = seconds >= japaneseGapSeconds && letters >= japaneseGapLetters
            } else {
                let heard = decoded.lowercased().split(separator: " ").filter {
                    $0.count >= 3 && words.contains(String($0))
                }
                ok = seconds >= englishGapSeconds && letters >= englishGapLetters && !heard.isEmpty
            }
            if ok { result.append(LyricWarning(kind: .missingLine, line: nil, interval: [a * frame, b * frame])) }
        }
        return result
    }

    /// Lowercase words (letters and apostrophes) of the lyrics.
    private static func lyricWords(_ rows: [LineAlignment]) -> Set<String> {
        var words = Set<String>()
        for row in rows {
            var current = ""
            for c in row.text.lowercased() + " " {
                if c.isASCII && (c.isLetter || c == "'") {
                    current.append(c)
                } else if !current.isEmpty {
                    words.insert(current)
                    current = ""
                }
            }
        }
        return words
    }

    /// Times as m:ss.s, for example 1:05.3.
    public static func formatTime(_ microseconds: Int) -> String {
        let tenths = max(0, (microseconds + 50_000) / 100_000)
        return String(format: "%d:%02d.%d", tenths / 600, tenths / 10 % 60, tenths % 10)
    }
}
