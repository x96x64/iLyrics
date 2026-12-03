import Foundation

/// Second-pass placement of runs of low-confidence English lines.
///
/// The global CTC path is likelihood-optimal, but in sustained or repeated material (choir vamps, layered refrains)
/// the recognizer emits blank for most frames, so the path attaches a line's characters to scattered stray peaks, a
/// line stretches over several seconds, and the error carries through every following repeated line until a firm
/// line resets it (docs/reports/repeated-section-diagnosis.md). Lines with none of the repetition or weakness flags
/// are firm anchors. Each maximal run of other lines between two firm lines is re-placed by a dynamic program over
/// line boundaries on a coarse frame grid. A line's score is its forced CTC log-likelihood inside the segment, less a
/// squared log-ratio penalty from its expected duration, and the gaps between lines cost a little where the vocal
/// stem is active. A run with no firm line on one side is bounded by the song's vocal activity instead.
///
/// All constants are heuristics tuned on four private recordings of English songs; they are neither measurements of
/// native Music nor general properties of singing.
public enum SegmentalPlacement {
    /// Weight of the squared log ratio of a line's duration to its expected duration, in nats.
    static let durationWeight = 20.0
    /// Cost in nats of one vocal-active frame between two lines; silent frames between lines are free.
    static let activeGapCost = 0.05
    /// Boundary grid in 20-ms frames: boundaries sit on multiples of 40 ms from the start of the run.
    static let gridFrames = 2
    /// Accepted line durations as multiples of the expected duration.
    static let durationRatios = 0.3...3.0
    /// A run needs at least this many firm lines to estimate the singing pace; otherwise nothing is re-placed.
    static let minimumFirmLines = 3
    /// Tolerance in frames (3 s) around the first and last vocal-active frame for a run without a firm neighbour.
    static let edgeToleranceFrames = 150
    /// Flag recorded on a re-placed line.
    public static let flag = "segmental"

    /// A line is firm when it has an estimate and no repetition, weakness, uncertainty or rate flag.
    public static func isFirm(_ row: LineAlignment) -> Bool {
        guard row.estimate != nil else { return false }
        return !row.flags.contains {
            $0 == "repeated_occurrence_requires_review" || $0.hasPrefix("weak_") || $0 == "uncertain_boundary"
                || $0 == "neighbour_supported" || $0.hasPrefix("implausible")
        }
    }

    /// Re-places the runs of non-firm lines in `rows` in place. `level` and `reference` are the vocal activity of
    /// `VocalRules.activity`, one level per 20-ms frame of `emissions`. Deterministic; intervals are half-open
    /// microsecond ranges on the 20-ms grid.
    public static func replace(
        _ rows: inout [LineAlignment], source: LyricSource, emissions: [[Double]], targets: TextTargets,
        vocabulary: [String: Int], blank: Int, level: [Double], reference: Double
    ) {
        // Japanese lines have no word separators and a different acoustic regime; they are left as they are.
        guard targets.japaneseUnits == nil else { return }
        let frames = emissions.count
        let frame = gridMicroseconds
        var labels = [Int: [Int]]()
        var wordLabels = [Int: [Int]]()
        var letters = [Int: Int]()
        for k in targets.tokens.indices {
            guard let owner = targets.owners[k], let id = vocabulary[targets.tokens[k]] else { continue }
            if targets.tokens[k] != "|" {
                wordLabels[owner, default: []].append(labels[owner, default: []].count)
                letters[owner, default: 0] += 1
            }
            labels[owner, default: []].append(id)
        }
        let paces = rows.compactMap { row -> Double? in
            guard isFirm(row), let e = row.estimate, let c = letters[row.id], c > 0 else { return nil }
            return Double(e[1] - e[0]) / Double(frame) / Double(c)
        }.sorted()
        guard paces.count >= minimumFirmLines, frames > 0 else { return }
        let pace = paces[paces.count / 2]
        let threshold = reference - VocalRules.onsetActivityDB
        func active(_ f: Int) -> Bool { f < level.count && level[f] > threshold }
        let firstActive = (0..<frames).first(where: active) ?? 0
        let lastActive = ((0..<frames).last(where: active) ?? frames - 1) + 1
        var activePrefix = [Int](repeating: 0, count: frames + 1)
        for f in 0..<frames { activePrefix[f + 1] = activePrefix[f] + (active(f) ? 1 : 0) }
        func activeCount(_ a: Int, _ b: Int) -> Int { activePrefix[min(frames, b)] - activePrefix[min(frames, a)] }
        var i = 0
        while i < rows.count {
            if isFirm(rows[i]) {
                i += 1
                continue
            }
            var j = i
            while j < rows.count && !isFirm(rows[j]) { j += 1 }
            let run = i..<j
            i = j
            guard run.allSatisfy({ labels[rows[$0].id] != nil }) else { continue }
            place(
                &rows, run: run, source: source, emissions: emissions, targets: targets, blank: blank,
                labels: labels, wordLabels: wordLabels, letters: letters, pace: pace,
                window: (
                    start: run.lowerBound > 0
                        ? rows[run.lowerBound - 1].estimate![1] / frame : max(0, firstActive - edgeToleranceFrames),
                    end: run.upperBound < rows.count
                        ? rows[run.upperBound].estimate![0] / frame : min(frames, lastActive + edgeToleranceFrames)
                ),
                headBound: run.lowerBound == 0 ? firstActive + edgeToleranceFrames : nil,
                tailBound: run.upperBound == rows.count ? lastActive - edgeToleranceFrames : nil,
                activeCount: activeCount)
        }
    }

    private static func place(
        _ rows: inout [LineAlignment], run: Range<Int>, source: LyricSource, emissions: [[Double]],
        targets: TextTargets, blank: Int, labels: [Int: [Int]], wordLabels: [Int: [Int]], letters: [Int: Int],
        pace: Double, window: (start: Int, end: Int), headBound: Int?, tailBound: Int?,
        activeCount: (Int, Int) -> Int
    ) {
        let frame = gridMicroseconds
        let step = gridFrames
        let origin = window.start
        let grid = (window.end - origin) / step
        guard grid > 2 else { return }
        let count = run.count
        let none = -Double.infinity
        var gapCost = [Double](repeating: 0, count: grid + 1)
        for k in 1...grid {
            let a = origin + (k - 1) * step
            gapCost[k] = activeGapCost * Double(activeCount(a, a + step))
        }
        // `carry[k]`: best score with the previous line ended at or before grid index k; `source[l][k]` is that end.
        var carry = [Double](repeating: none, count: grid + 1)
        carry[0] = 0
        for k in 1...grid { carry[k] = carry[k - 1] - gapCost[k] }
        if let headBound {
            for k in 0...grid where origin + k * step > headBound { carry[k] = none }
        }
        var startOf = [[Int]](repeating: [Int](repeating: -1, count: grid + 1), count: count)
        var carrySource = [[Int]](repeating: [Int](repeating: -1, count: grid + 1), count: count)
        var ends = [Double](repeating: none, count: grid + 1)
        for l in 0..<count {
            let id = rows[run.lowerBound + l].id
            let sequence = labels[id]!
            let expected = Double(letters[id] ?? 1) * pace
            let minimum = max(sequence.count, Int(durationRatios.lowerBound * expected))
            let maximum = max(minimum + 1, Int(durationRatios.upperBound * expected))
            var states = [blank]
            for label in sequence {
                states.append(label)
                states.append(blank)
            }
            let skip = states.indices.map { q in q > 1 && states[q] != blank && states[q] != states[q - 2] }
            ends = [Double](repeating: none, count: grid + 1)
            var current = [Double](repeating: none, count: states.count)
            var next = [Double](repeating: none, count: states.count)
            for ka in 0..<grid where carry[ka] > none {
                let first = origin + ka * step
                for q in current.indices { current[q] = none }
                current[0] = 0
                var length = 0
                while length < maximum && first + length < emissions.count {
                    let e = emissions[first + length]
                    for q in states.indices {
                        var v = current[q]
                        if q > 0 && current[q - 1] > v { v = current[q - 1] }
                        if skip[q] && current[q - 2] > v { v = current[q - 2] }
                        next[q] = v == none ? none : v + e[states[q]]
                    }
                    swap(&current, &next)
                    length += 1
                    guard length % step == 0 && length >= minimum else { continue }
                    let kb = ka + length / step
                    if kb > grid { break }
                    let last = max(current[states.count - 1], current[states.count - 2])
                    guard last > none else { continue }
                    let ratio = log(Double(length) / expected)
                    let value = carry[ka] + last - durationWeight * ratio * ratio
                    if value > ends[kb] {
                        ends[kb] = value
                        startOf[l][kb] = ka
                    }
                }
            }
            if l + 1 < count {
                carry[0] = ends[0]
                carrySource[l][0] = 0
                for k in 1...grid {
                    if ends[k] >= carry[k - 1] - gapCost[k] {
                        carry[k] = ends[k]
                        carrySource[l][k] = k
                    } else {
                        carry[k] = carry[k - 1] - gapCost[k]
                        carrySource[l][k] = carrySource[l][k - 1]
                    }
                }
            }
        }
        var best = none
        var bestEnd = -1
        var trailing = 0.0
        for k in stride(from: grid, through: 0, by: -1) {
            if k < grid { trailing += gapCost[k + 1] }
            if let tailBound, origin + k * step < tailBound { continue }
            if ends[k] > none && ends[k] - trailing > best {
                best = ends[k] - trailing
                bestEnd = k
            }
        }
        guard bestEnd >= 0 else { return }
        var segments = [[Int]](repeating: [0, 0], count: count)
        var end = bestEnd
        for l in stride(from: count - 1, through: 0, by: -1) {
            let start = startOf[l][end]
            guard start >= 0 else { return }
            segments[l] = [origin + start * step, origin + end * step]
            if l > 0 {
                end = carrySource[l - 1][start]
                guard end >= 0 else { return }
            }
        }
        for l in 0..<count {
            let index = run.lowerBound + l
            let id = rows[index].id
            let a = segments[l][0]
            let b = segments[l][1]
            rows[index].flags.append(flag)
            rows[index].estimate = [a * frame, b * frame]
            rows[index].wordEstimates = nil
            // Word timing comes from the ordinary forced alignment of the line restricted to its segment; the line
            // then spans its first to its last word.
            guard let spans = try? ctcPath(Array(emissions[a..<b]), targets: labels[id]!, blank: blank) else {
                continue
            }
            let shifted = spans.map { [$0[0] + a, $0[1] + a] }
            guard
                let words = try? wordProposals(
                    source.lines[id], indices: wordLabels[id] ?? [], spans: shifted, duration: emissions.count * frame),
                let first = words.first, let last = words.last
            else { continue }
            let onset = first.interval[0]
            let offset = max(onset + frame, last.interval[1])
            rows[index].words = words
            rows[index].estimate = [onset, offset]
            rows[index].wordEstimates = VocalRules.wordEstimates(words, onset: onset, offset: offset)
        }
    }
}
