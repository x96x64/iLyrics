import Foundation

/// Repair of lines whose last characters the global CTC path leaves on a later sound.
///
/// The global path can rest a line's tail on a sound seconds after the rest of the line, leaving a gap of more than
/// a second inside the line (three Japanese recordings, six such lines). The remedy is a second global path whose
/// blank states between two characters of one line cost a little per frame. Its units replace the ordinary path's
/// only for a stranded line whose start hardly moves and whose gap closes, so a line the ordinary path placed well
/// is never touched. A gap of `VocalRules.japaneseSplitGap` or more is left to the unit repair of
/// `VocalRules.refineJapanese`, which handles such a line after acceptance.
///
/// The constants are heuristics tuned on private recordings of three Japanese songs, not properties of native Music
/// in general, except that the largest gap between two consecutive character onsets inside a line was 1.83 s in the
/// screen recordings of native Music examined (909 consecutive pairs).
public enum StrandedTails {
    /// Largest observed onset gap between consecutive characters of one line in native Music, 1.83 s.
    static let maximumOnsetGapMicroseconds = 1_830_000
    /// Largest move of a repaired line's start, 0.5 s; a larger move means the second path found another sound.
    static let maximumStartMoveMicroseconds = 500_000
    /// Cost in nats per frame of an interior blank in the second path.
    public static let interiorBlankCost = 0.05

    /// Blank states between two labels of one line, by the index of the label that follows them.
    public static func interiorBlanks(_ targets: TextTargets) -> Set<Int> {
        var result = Set<Int>()
        for k in targets.owners.indices.dropFirst() {
            if let owner = targets.owners[k], owner == targets.owners[k - 1] { result.insert(k) }
        }
        return result
    }

    /// Indices of the sounded labels of each line, in order; word separators are not sounded.
    static func soundedLabels(_ targets: TextTargets) -> [Int: [Int]] {
        var result = [Int: [Int]]()
        for k in targets.tokens.indices {
            if let owner = targets.owners[k], targets.tokens[k] != "|" { result[owner, default: []].append(k) }
        }
        return result
    }

    static func largestGap(_ spans: [[Int]], _ indices: [Int]) -> Int {
        var gap = 0
        for (a, b) in zip(indices, indices.dropFirst()) {
            gap = max(gap, (spans[b][0] - spans[a][0]) * gridMicroseconds)
        }
        return gap
    }

    /// `first` is the ordinary path; `second` computes the path with interior blank cost, and is called only when a
    /// line is stranded. Returns `first` with the repaired lines' spans replaced.
    public static func repair(
        _ first: [[Int]], targets: TextTargets, second: () throws -> [[Int]]?
    ) rethrows -> [[Int]] {
        let sounded = soundedLabels(targets)
        let stranded = sounded.filter {
            let gap = largestGap(first, $0.value)
            return gap > maximumOnsetGapMicroseconds && gap < VocalRules.japaneseSplitGap
        }
        guard !stranded.isEmpty, let other = try second(), other.count == first.count else { return first }
        var merged = first
        for owner in stranded.keys.sorted() {
            let indices = sounded[owner]!
            let all = targets.owners.indices.filter { targets.owners[$0] == owner }
            guard let head = all.first, let tail = all.last else { continue }
            let move = abs(other[indices[0]][0] - first[indices[0]][0]) * gridMicroseconds
            let before = head > 0 ? merged[head - 1][1] : 0
            let after = tail + 1 < merged.count ? merged[tail + 1][0] : Int.max
            guard move <= maximumStartMoveMicroseconds, largestGap(other, indices) <= maximumOnsetGapMicroseconds,
                other[head][0] >= before, other[tail][1] <= after
            else { continue }
            for k in all { merged[k] = other[k] }
        }
        return merged
    }
}
