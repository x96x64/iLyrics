import Foundation
import TimelineCore

/// Internal experiment inputs, not a public project schema or native font specification.
public struct ParagraphTime: Codable, Equatable, Sendable {
    public let numerator, denominator: Int64
    // Runtime provenance is never accepted from, or written to, external Codable input.
    private var isDerived = false
    private enum CodingKeys: String, CodingKey { case numerator, denominator }
    public init(_ n: Int64, _ d: Int64 = 1) {
        numerator = n
        denominator = d
    }
    /// Retains the exact precision of a package-generated focus boundary. Time has already established
    /// structural rational invariants; ordinary and decoded input retain the original external bounds.
    package init(derived time: Time) {
        numerator = time.numerator
        denominator = time.denominator
        isDerived = abs(numerator) > 1_000_000_000 || denominator > 1_000_000
    }
    public func validated() throws -> Time {
        if isDerived { return Time(numerator, denominator) }
        guard abs(numerator == Int64.min ? Int64.max : numerator) <= 1_000_000_000,
            denominator > 0, denominator <= 1_000_000
        else { throw ScreenError.invalid("Timestamp bounds") }
        return Time(numerator, denominator)
    }
}
public enum ScreenError: Error, CustomStringConvertible {
    case invalid(String)
    public var description: String {
        switch self {
        case .invalid(let message): message
        }
    }
}
public struct AppearanceEvent: Codable, Equatable, Sendable {
    public let start, length: Int  // UTF-16 source range; must align with shaped clusters.
    public let begin, end, verticalEvent: ParagraphTime?
    public init(start: Int, length: Int, begin: ParagraphTime?, end: ParagraphTime?, verticalEvent: ParagraphTime?) {
        self.start = start
        self.length = length
        self.begin = begin
        self.end = end
        self.verticalEvent = verticalEvent
    }
}
public struct ParagraphParameters: Codable, Equatable, Sendable {
    public var size = 103.25, width = 987.0, originX = 98.0, originY = 686.0
    public var lineAdvance = 123.0, amplitude = 6.0, tau = 0.195, dimOpacity = 0.42
    public init() {}
}
/// Optional spatial appearance; nil preserves the original hard wipe.
/// Intervals remain explicit inputs, not inferred native lyric timestamps.
public struct SoftAppearance: Codable, Equatable, Sendable {
    public var intervalScale = 3.0, phaseOffset = 0.0, softness = 1.0, completedOpacity = 0.981
    public init() {}
    public func validate() throws {
        guard [intervalScale, phaseOffset, softness, completedOpacity].allSatisfy({ $0.isFinite }),
            (1...6).contains(intervalScale), (-1...1).contains(phaseOffset),
            (0.25...3).contains(softness), (0.9...1).contains(completedOpacity)
        else {
            throw ScreenError.invalid("Appearance parameters out of bounds")
        }
    }
    public func fraction(position: Double, phase: Double?) -> Double {
        guard let phase else { return 0 }
        let q = (phase - phaseOffset) / intervalScale
        let v = min(1, max(0, 0.5 + (q + 0.5 - position) / softness))
        return v * v * (3 - 2 * v)
    }
}
/// Latin word-fill motion for supplied word timing; nil keeps the original hard wipe without motion.
/// Constants are fitted to one reference capture (docs/measurements.md).
public struct WordMotion: Codable, Equatable, Sendable {
    /// Width, in pixels, of the linear ramp between filled and unfilled ink.
    public var edge: Double
    /// Upward offset, in layout pixels, that every sung word approaches after its interval begins (`A`); an emphasized
    /// glyph settles at this offset too.
    public var lift: Double
    /// Time constant, in seconds, of the critically damped lift response (`tau`).
    public var liftTime: Double
    /// Words lasting at least this long, in seconds, receive emphasis.
    public var emphasisDuration: Double
    /// Peak scale of an emphasized glyph, the amplitude in pixels of its additional lift bump (`B`), and the peak glow
    /// opacity of an emphasized word.
    public var emphasisScale, emphasisLift, emphasisGlow: Double
    /// Glow blur radius in pixels and the time constant in seconds with which the glow releases after the word ends.
    public var glowRadius, release: Double
    /// Width in seconds of a centered moving average applied to the paragraph's fill front, so that
    /// very short words fill over at least this long instead of at once; 0 keeps per-word linear fill.
    public var smoothing: Double = 0
    /// Emphasize only the last word of a paragraph; false emphasizes qualifying words at any position.
    public var emphasisFinalOnly = false
    /// Longest span, in letters (Unicode letters only; punctuation, apostrophes and digits are not counted), that
    /// receives emphasis; nil or 0 sets no cap. A proxy for the native rule, which presumably emphasizes a long single
    /// syllable: iLyrics has word spans, not syllables.
    public var emphasisMaxLetters: Int?
    /// Fraction of the longest qualifying occurrence of a repeated phrase (the word and up to two preceding words of its
    /// line) at which another occurrence is emphasized too; nil or 0 disables the propagation. Aligned durations vary
    /// between repetitions of one sung phrase, whereas native timing is annotated consistently. This is a synthetic
    /// project decision, not a measured native value.
    public var emphasisRepeatRatio: Double?
    /// Shortest gap, in seconds, between a word's end and the next word's begin at which the fill pauses. A shorter
    /// gap is bridged, so that the fill continues until the next word begins and does not stutter; a gap of at least
    /// this length holds the front at the word's end until the next word begins. 0 never bridges.
    public var minimumPause: Double = 0
    public init(
        edge: Double, lift: Double, liftTime: Double, emphasisDuration: Double, emphasisScale: Double,
        emphasisLift: Double, emphasisGlow: Double, glowRadius: Double, release: Double, smoothing: Double = 0,
        emphasisFinalOnly: Bool = false, emphasisMaxLetters: Int? = nil, minimumPause: Double = 0,
        emphasisRepeatRatio: Double? = nil
    ) throws {
        guard
            [edge, lift, liftTime, emphasisDuration, emphasisScale, emphasisLift, emphasisGlow, glowRadius, release]
                .allSatisfy(\.isFinite),
            (0...200).contains(edge), (0...20).contains(lift), (0.01...2).contains(liftTime), emphasisDuration > 0,
            (1...1.3).contains(emphasisScale), (0...40).contains(emphasisLift), (0...1).contains(emphasisGlow),
            (0...60).contains(glowRadius), (0.01...3).contains(release), smoothing.isFinite,
            (0...1).contains(smoothing),
            minimumPause.isFinite, (0...10).contains(minimumPause), emphasisMaxLetters.map { $0 >= 0 } ?? true,
            emphasisRepeatRatio.map { $0.isFinite && (0...1).contains($0) } ?? true
        else { throw ScreenError.invalid("Word motion") }
        self.smoothing = smoothing
        self.emphasisFinalOnly = emphasisFinalOnly
        self.emphasisMaxLetters = emphasisMaxLetters
        self.emphasisRepeatRatio = emphasisRepeatRatio
        self.minimumPause = minimumPause
        self.edge = edge
        self.lift = lift
        self.liftTime = liftTime
        self.emphasisDuration = emphasisDuration
        self.emphasisScale = emphasisScale
        self.emphasisLift = emphasisLift
        self.emphasisGlow = emphasisGlow
        self.glowRadius = glowRadius
        self.release = release
    }
    /// Layout pixels equal native capture pixels (three per point), so the measured plain lift of 2.0 pt is 6.03 px. The
    /// 1440-wide video layout only widens the canvas and keeps this scale. The earlier lift of 3.5 px with a time
    /// constant of 0.17 s was fitted to 1,783 fill events of V17 (iPhone 16, reported iOS 27.0.1); the later direct
    /// measurement of 20 words (held-out RMSE 0.22 px) replaces it. The emphasis amplitudes and wave constants are fitted
    /// to 15 to 17 emphasized words of native captures (1180 x 2556 px at 60 fps). The 7-letter cap is fitted on six
    /// native Latin-language captures, with bins of 3 to 5 words at the edge, and is an inferred proxy for a long single
    /// syllable. Those captures put the emphasis duration at about 1.2 s; the maintainer set 1.3 s after reviewing
    /// renders of aligned words (synthetic, between the fitted 1.2 s and the earlier 1.5 s). The glow peak and radius are
    /// earlier calibrations.
    public static let measured = try! WordMotion(
        edge: 30, lift: 6.03, liftTime: 0.25, emphasisDuration: 1.3, emphasisScale: 1.081,
        emphasisLift: 3.96, emphasisGlow: 0.5, glowRadius: 18, release: 0.3, smoothing: 0.12, emphasisFinalOnly: false,
        emphasisMaxLetters: 7, minimumPause: Self.defaultMinimumPause, emphasisRepeatRatio: 0.2)
    /// Delay, in seconds, of the plain lift after the word's onset (measured).
    public static let liftDelay = 0.007
    /// The wave starts `0.083 + 0.208 * duration` seconds after the word's onset and steps `0.451 * duration / n +
    /// 0.021` seconds from one letter to the next (measured, 15 words). Times are those at which a glyph reaches 2 px.
    public static let waveOffset = 0.083, waveOffsetPerSecond = 0.208
    public static let waveStep = 0.021, waveStepPerSecond = 0.451
    /// Lift of an emphasized glyph about its wave time: shift `u0`, critically damped time `tauL` and bump time `tb`.
    public static let waveLiftShift = -0.057, waveLiftTime = 0.206, waveBumpTime = 0.482
    /// Scale of an emphasized glyph about its wave time: shift and time of the bump (measured).
    public static let waveScaleShift = -0.103, waveScaleTime = 0.611
    /// The glow rises smoothly from 0.45 s to 1.45 s after the word's onset (measured qualitatively, 15 to 29 gray
    /// levels over a background of 65 to 80 within about 1 s; the shape is a synthetic choice). A word shorter than
    /// 1.45 s compresses both in proportion, so that every emphasized word reaches the full glow by its end, as native
    /// emphasis glows on every emphasized word (observed; the compression is synthetic).
    public static let glowDelay = 0.45, glowRise = 1.0
    /// Whether a span's text is short enough for emphasis under `emphasisMaxLetters`.
    public func allowsEmphasis(forLetters text: String) -> Bool {
        guard let cap = emphasisMaxLetters, cap > 0 else { return true }
        return text.reduce(0) { $0 + ($1.isLetter ? 1 : 0) } <= cap
    }
    /// Longest tail, in seconds, that extends a word: half of `emphasisDuration`. A tail is a short vocalization that
    /// continues the held word; a longer run of connected spans is ordinary singing, and counting it would let every
    /// connected word before a sustained final word extend the held one. This is a synthetic project decision, not a
    /// measurement.
    public var maximumTailDuration: Double { emphasisDuration / 2 }
    /// Per paragraph, the indices of events whose emphasis the whole lyrics decide, so that evaluation of one
    /// paragraph needs no neighbor and random access stays deterministic. Every rule below is a synthetic project
    /// decision, not a measurement of native Music.
    ///
    /// A word span has a tail: the spans that follow it up to the end of its line, when every gap from the word to the
    /// line end is shorter than `minimumPause` (sung connected) and the tail holds at most `emphasisMaxLetters` letters
    /// and lasts at most `maximumTailDuration`; otherwise the tail is empty. A tail only extends the word's effective
    /// duration (its beginning to the end of its tail); a tail word is never emphasized because of it. Word
    /// occurrences are grouped by phrase: the word and up to two preceding spans of its line, compared case-folded and
    /// by letters only. A group qualifies when an occurrence's effective duration reaches `emphasisDuration`. Then
    /// every occurrence whose own duration is at least `emphasisRepeatRatio` times the longest own duration of the
    /// group is a candidate (with the ratio nil or 0 there is no propagation, and the candidates are the occurrences
    /// whose effective duration reaches `emphasisDuration`).
    ///
    /// At most one candidate per line of a paragraph is emphasized. Lines with the same pattern (their spans
    /// normalized as above and joined) decide alike: over all lines of a pattern, the own durations of candidates are
    /// summed per word index, and the index with the largest sum (the later one on a tie) is preferred. A line
    /// emphasizes its preferred index when that is a candidate there, and otherwise its candidate with the longest own
    /// duration (the later one on a tie). A candidate whose own duration alone reaches `emphasisDuration` and is
    /// strictly longer than the preferred candidate's wins over it, so a genuinely long filler can still be chosen,
    /// but a short filler never displaces the repeated word. The exception requires a real pause: when every gap from
    /// the preferred candidate to the longer one is shorter than `minimumPause` (sung connected), the longer one never
    /// displaces it, however far a line-final extension has stretched it. Only word spans the plain rule may emphasize take part
    /// (`emphasisMaxLetters`, `emphasisFinalOnly`); a line-level span never does.
    public func repeatedEmphasis(in inputs: [ParagraphInput]) -> [Set<Int>] {
        var result = [Set<Int>](repeating: [], count: inputs.count)
        let ratio = emphasisRepeatRatio ?? 0
        func normalized(_ s: String) -> String { String(s.lowercased().filter(\.isLetter)) }
        func letters(_ s: String) -> Int { s.reduce(0) { $0 + ($1.isLetter ? 1 : 0) } }
        func seconds(_ t: ParagraphTime) -> Double { Time(t.numerator, t.denominator).seconds }
        struct Occurrence {
            let paragraph, index: Int
            let duration, own: Double
            let line: Int
        }
        struct LineKey: Hashable {
            let paragraph, line: Int
        }
        struct Candidate {
            let index, ordinal: Int
            let own: Double
        }
        var groups: [String: [Occurrence]] = [:]
        var patterns: [LineKey: (pattern: String, first: Int)] = [:]
        for (p, input) in inputs.enumerated() where input.motion != nil && input.paragraphStyle?.timed == true {
            let text = input.text as NSString
            let events = input.events
            let japanese = input.paragraphStyle == .japaneseTimed
            func spanText(_ e: AppearanceEvent) -> String? {
                guard e.start >= 0, e.length > 0, e.start + e.length <= text.length else { return nil }
                return text.substring(with: NSRange(location: e.start, length: e.length))
            }
            func isWord(_ span: String) -> Bool {
                japanese ? events.count > 1 : span.split(whereSeparator: \.isWhitespace).count == 1
            }
            for (index, e) in events.enumerated() {
                guard let begin = e.begin, let end = e.end, let span = spanText(e) else { continue }
                guard isWord(span), !(emphasisFinalOnly && index != events.count - 1),
                    allowsEmphasis(forLetters: span)
                else { continue }
                let word = normalized(span)
                guard !word.isEmpty else { continue }
                let newline = text.range(of: "\n", options: .backwards, range: NSRange(location: 0, length: e.start))
                let lineStart = newline.location == NSNotFound ? 0 : newline.upperBound
                var parts: [String] = []
                var previous = index - 1
                while previous >= 0, parts.count < 2, events[previous].start >= lineStart {
                    parts.append(normalized(spanText(events[previous]) ?? ""))
                    previous -= 1
                }
                let key = ([String(parts.count)] + parts.reversed() + [word]).joined(separator: "\u{1f}")
                // The tail: every following span of the line, connected to the word and short in letters.
                let following = text.range(
                    of: "\n", range: NSRange(location: e.start, length: text.length - e.start))
                let lineEnd = following.location == NSNotFound ? text.length : following.location
                var tail: [Int] = []
                var last = end
                var tailLetters = 0
                var connected = !emphasisFinalOnly
                var next = index + 1
                while connected, next < events.count, events[next].start < lineEnd {
                    let q = events[next]
                    guard let qBegin = q.begin, let qEnd = q.end, let qText = spanText(q), isWord(qText),
                        seconds(qBegin) - seconds(last) < minimumPause
                    else {
                        connected = false
                        break
                    }
                    tailLetters += letters(qText)
                    tail.append(next)
                    last = qEnd
                    next += 1
                }
                if !connected || (emphasisMaxLetters ?? 0) > 0 && tailLetters > emphasisMaxLetters!
                    || tail.first.map({ seconds(last) - seconds(events[$0].begin!) > maximumTailDuration + 1e-9 })
                        == true
                {
                    tail = []
                }
                let reach = tail.isEmpty ? end : last
                let line = text.substring(to: e.start).filter { $0 == "\n" }.count
                let lineKey = LineKey(paragraph: p, line: line)
                if patterns[lineKey] == nil {
                    let members = events.indices.filter {
                        events[$0].start >= lineStart && events[$0].start < lineEnd
                    }
                    patterns[lineKey] = (
                        members.map { normalized(spanText(events[$0]) ?? "") }.joined(separator: "\u{1f}"),
                        members.first ?? index
                    )
                }
                groups[key, default: []].append(
                    Occurrence(
                        paragraph: p, index: index, duration: seconds(reach) - seconds(begin),
                        own: ((seconds(end) - seconds(begin)) * 1e6).rounded() / 1e6, line: line))
            }
        }
        var candidates: [LineKey: [Candidate]] = [:]
        for occurrences in groups.values {
            guard occurrences.contains(where: { $0.duration + 1e-9 >= emphasisDuration }),
                let longest = occurrences.map(\.own).max()
            else { continue }
            for o in occurrences {
                let isCandidate =
                    ratio > 0 ? o.own + 1e-9 >= ratio * longest : o.duration + 1e-9 >= emphasisDuration
                guard isCandidate else { continue }
                let key = LineKey(paragraph: o.paragraph, line: o.line)
                candidates[key, default: []].append(
                    Candidate(index: o.index, ordinal: o.index - (patterns[key]?.first ?? o.index), own: o.own))
            }
        }
        // The preferred word index of each line pattern, summed over the candidates of all its lines.
        var sums: [String: [Int: Double]] = [:]
        for (key, list) in candidates {
            guard let pattern = patterns[key]?.pattern else { continue }
            for c in list { sums[pattern, default: [:]][c.ordinal, default: 0] += c.own }
        }
        for (key, list) in candidates {
            guard let pattern = patterns[key]?.pattern,
                let preferred = sums[pattern]?.max(by: { ($0.value, $0.key) < ($1.value, $1.key) })?.key,
                let best = list.max(by: { ($0.own, $0.index) < ($1.own, $1.index) })
            else { continue }
            var chosen = best
            if let held = list.first(where: { $0.ordinal == preferred }) {
                let events = inputs[key.paragraph].events
                // Whether every gap between the two spans is shorter than `minimumPause`.
                var joined = true
                for i in min(held.index, best.index)..<max(held.index, best.index) {
                    guard let end = events[i].end, let begin = events[i + 1].begin,
                        seconds(begin) - seconds(end) < minimumPause
                    else {
                        joined = false
                        break
                    }
                }
                let displaces = best.own + 1e-9 >= emphasisDuration && best.own > held.own + 1e-9 && !joined
                if !displaces { chosen = held }
            }
            result[key.paragraph].insert(chosen.index)
        }
        return result
    }
    /// Default `minimumPause`: 0.15 s. This is a synthetic tuning value, not a measured property of native Music.
    public static let defaultMinimumPause = 0.15
    /// Whether a word interval is emphasized: it lasts `emphasisDuration`, or `propagated` waives the threshold for a
    /// span decided by `repeatedEmphasis`.
    public func qualifies(begin: Double, end: Double, propagated: Bool = false) -> Bool {
        propagated ? end > begin : end - begin >= emphasisDuration
    }
    /// Critically damped approach to the plain lift from the word's onset, identical for every glyph of the word; it
    /// persists after the word ends. `lift * (1 - (1 + x) e^-x)` with `x = (t - begin - liftDelay) / liftTime`.
    public func liftOffset(begin: Double, at t: Double) -> Double {
        lift * Self.criticallyDamped((t - begin - Self.liftDelay) / liftTime)
    }
    /// `1 - (1 + x) e^-x` for positive `x`, else 0.
    static func criticallyDamped(_ x: Double) -> Double { x > 0 ? 1 - (1 + x) * exp(-x) : 0 }
    /// `x e^(1 - x)` for positive `x`, else 0; peaks at 1 for `x = 1`.
    static func bump(_ x: Double) -> Double { x > 0 ? x * exp(1 - x) : 0 }
    /// Time at which the wave reaches letter `index` of `count` in a word, in seconds: the word's onset plus
    /// `waveOffset + waveOffsetPerSecond * duration + index * (waveStepPerSecond * duration / count + waveStep)`.
    public func waveTime(begin: Double, end: Double, index: Int, count: Int) -> Double {
        let duration = end - begin
        let step = Self.waveStepPerSecond * duration / Double(max(1, count)) + Self.waveStep
        return begin + Self.waveOffset + Self.waveOffsetPerSecond * duration + Double(index) * step
    }
    /// Lift in pixels of an emphasized glyph `u` seconds after its wave time; it replaces the plain lift, peaks at about
    /// 8.8 px with these constants (the measured curves of single words peak near 9.2 px) and settles at `lift`.
    public func waveLift(since u: Double) -> Double {
        lift * Self.criticallyDamped((u - Self.waveLiftShift) / Self.waveLiftTime)
            + emphasisLift * Self.bump((u - Self.waveLiftShift) / Self.waveBumpTime)
    }
    /// Scale of an emphasized glyph `u` seconds after its wave time, about the glyph's own center.
    public func waveScale(since u: Double) -> Double {
        1 + (emphasisScale - 1) * Self.bump((u - Self.waveScaleShift) / Self.waveScaleTime)
    }
    /// Glow strength in [0, 1] of an emphasized word: a smooth rise from `glowDelay` after the onset over `glowRise`
    /// seconds, both compressed in proportion for a word shorter than their sum, held until the word ends and then
    /// released with `release`. The release after the word is unmeasured (native scrolling hides it) and synthetic.
    public func glowStrength(begin: Double, end: Double, at t: Double) -> Double {
        let compression = min(1, max(0, end - begin) / (Self.glowDelay + Self.glowRise))
        func rise(_ time: Double) -> Double {
            guard compression > 0 else { return 0 }
            let v = min(1, max(0, (time - begin - Self.glowDelay * compression) / (Self.glowRise * compression)))
            return v * v * (3 - 2 * v)
        }
        return t <= end ? rise(t) : rise(end) * exp(-(t - end) / release)
    }
    /// Per grapheme cluster of an emphasized word, its lift, scale and glow at `t`. Letters (the `n` clusters that are
    /// letters, ideographs or kana) follow the wave; any other cluster follows the plain lift alone.
    public func glyphs(for text: String, begin: Double, end: Double, at t: Double) -> [GlyphPresentation] {
        let count = text.reduce(0) { $0 + ($1.isLetter ? 1 : 0) }
        let plain = liftOffset(begin: begin, at: t)
        let glow = emphasisGlow * glowStrength(begin: begin, end: end, at: t)
        var index = 0
        return text.map { character in
            guard character.isLetter else { return GlyphPresentation(lift: plain, scale: 1, glow: 0, isLetter: false) }
            let u = t - waveTime(begin: begin, end: end, index: index, count: count)
            index += 1
            return GlyphPresentation(lift: waveLift(since: u), scale: waveScale(since: u), glow: glow, isLetter: true)
        }
    }
}
/// Static styles do not infer fine-grained timing from line-level inputs.
public enum ParagraphStyle: String, Codable, Sendable {
    case latinStatic, japaneseStatic, latinTimed, japaneseTimed
    public var timed: Bool { self == .latinTimed || self == .japaneseTimed }
}
public struct ParagraphInput: Codable, Sendable {
    public let text: String
    public let paragraphStyle: ParagraphStyle?
    public let canvasWidth: Int  // Native 1179/1180, or a synthetic video layout (LyricsCanvas).
    /// Layout height, set only for a canvas that shares its width with another (`LyricsCanvas.phone`).
    public let canvasHeight: Int?
    public var canvas: LyricsCanvas { .forWidth(canvasWidth, height: canvasHeight) }
    public let breakEvidence: String
    public let parameters: ParagraphParameters
    public let appearance: SoftAppearance?
    public let events: [AppearanceEvent]
    /// Applies only to Latin paragraphs with supplied timing.
    public let motion: WordMotion?
    /// Right-aligns every line within the paragraph width, as for a duet's second singer; nil is left-aligned.
    public var rightAligned: Bool?
    /// Package-generated focus departure; excluded from external input and serialization.
    package var fillDeadline: Time? = nil
    /// Indices of events whose emphasis the whole lyrics decide (`WordMotion.repeatedEmphasis`): repeated phrases and
    /// held tails. Computed once from the whole lyrics, excluded from external input and serialization.
    package var repeatedEmphasis: Set<Int> = []
    /// Whether `repeatedEmphasis` is the authoritative decision of the whole lyrics: then only its indices are
    /// emphasized, and a long word outside the set is not. When false (an input built without a whole-lyrics
    /// decision), a word held for `emphasisDuration` is emphasized and `repeatedEmphasis` only adds words. A synthetic
    /// project decision; excluded from external input and serialization.
    package var emphasisDecided: Bool = false
    private enum CodingKeys: String, CodingKey {
        case text, paragraphStyle, canvasWidth, canvasHeight, breakEvidence, parameters, appearance, events, motion,
            rightAligned
    }
    public init(
        text: String, canvasWidth: Int = 1179, canvasHeight: Int? = nil, parameters: ParagraphParameters = .init(),
        events: [AppearanceEvent],
        appearance: SoftAppearance? = nil, paragraphStyle: ParagraphStyle? = nil,
        breakEvidence: String = "observed-structure-source-semantics-unknown", motion: WordMotion? = nil
    ) {
        self.text = text
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.breakEvidence = breakEvidence
        self.parameters = parameters
        self.events = events
        self.appearance = appearance
        self.paragraphStyle = paragraphStyle
        self.motion = motion
    }
    public func validate() throws {
        let p = parameters
        try appearance?.validate()
        guard motion == nil || paragraphStyle?.timed == true else {
            throw ScreenError.invalid("Word motion requires supplied timing")
        }
        let count = text.split(separator: "\n", omittingEmptySubsequences: false).count
        let structureValid = paragraphStyle != nil ? (1...4).contains(count) : count == 2
        if let style = paragraphStyle, style.timed {
            guard !events.isEmpty, p.amplitude == 0 else {
                throw ScreenError.invalid("Supplied timing requires ranges without inferred vertical events")
            }
            guard events.allSatisfy({ $0.begin != nil && $0.end != nil && $0.verticalEvent == nil }) else {
                throw ScreenError.invalid("Complete supplied intervals required")
            }
        } else if paragraphStyle != nil {
            guard events.isEmpty, appearance == nil, p.amplitude == 0 else {
                throw ScreenError.invalid(
                    "Static paragraph integration; timed appearance and vertical treatment are unvalidated")
            }
        }
        guard [1179, 1180, 1304, 1440].contains(canvasWidth),
            canvasHeight.map { canvasWidth == 1179 && IPhoneModel.layoutHeights.contains($0) } ?? true,
            text.utf16.count < 500,
            structureValid, !text.isEmpty, !text.contains("\n\n"),
            !text.hasPrefix("\n"), !text.hasSuffix("\n"),
            ["observed-structure-source-semantics-unknown", "supplied-explicit-structure"].contains(breakEvidence),
            [p.size, p.width, p.originX, p.originY, p.lineAdvance, p.amplitude, p.tau, p.dimOpacity].allSatisfy({
                $0.isFinite
            }),
            (90...110).contains(p.size), (900 + canvas.widthExtension...1000 + canvas.widthExtension).contains(p.width),
            (0...150).contains(p.originX), (500...900).contains(p.originY),
            (110...140).contains(p.lineAdvance), (0...10).contains(p.amplitude),
            (0.08...0.4).contains(p.tau), (0...1).contains(p.dimOpacity)
        else { throw ScreenError.invalid("Paragraph input violates its constraints") }
        var boundaries = Set([0])
        var boundary = 0
        for c in text {
            boundary += String(c).utf16.count
            boundaries.insert(boundary)
        }
        var previous = 0
        for e in events {
            guard e.start >= previous, e.length > 0, e.start <= text.utf16.count - e.length else {
                throw ScreenError.invalid("Ordered nonoverlapping event ranges required")
            }
            if paragraphStyle?.timed == true {
                guard boundaries.contains(e.start), boundaries.contains(e.start + e.length) else {
                    throw ScreenError.invalid("Timed range splits an extended grapheme cluster")
                }
            }
            previous = e.start + e.length
            if let begin = e.begin, let end = e.end {
                guard try begin.validated() < end.validated() else {
                    throw ScreenError.invalid("Positive appearance interval required")
                }
            } else if e.begin != nil || e.end != nil {
                throw ScreenError.invalid("Incomplete appearance interval")
            }
            _ = try e.verticalEvent?.validated()
        }
    }
    /// Whether event `index` is emphasized: a single word (a span of several words is a line-level fallback; Japanese
    /// has no separators, so a span counts only when the line has several spans) that `WordMotion` allows and that is
    /// long enough or decided by `repeatedEmphasis` (only decided when `emphasisDecided`), and that holds at least one
    /// letter.
    package func emphasizes(_ index: Int) -> Bool {
        guard let motion, events.indices.contains(index), let begin = events[index].begin, let end = events[index].end
        else { return false }
        let e = events[index]
        guard e.start >= 0, e.length > 0, e.start + e.length <= (text as NSString).length else { return false }
        let spanText = (text as NSString).substring(with: NSRange(location: e.start, length: e.length))
        let words = spanText.split(whereSeparator: \.isWhitespace).count
        let single = paragraphStyle == .japaneseTimed ? events.count > 1 : words == 1
        guard single, !(motion.emphasisFinalOnly && index != events.count - 1),
            motion.allowsEmphasis(forLetters: spanText),
            spanText.contains(where: \.isLetter)
        else { return false }
        let propagated = repeatedEmphasis.contains(index)
        if emphasisDecided && !propagated { return false }
        return motion.qualifies(
            begin: Time(begin.numerator, begin.denominator).seconds, end: Time(end.numerator, end.denominator).seconds,
            propagated: propagated)
    }
    public func evaluate(_ time: Time) -> ParagraphSnapshot {
        let p = parameters
        let states = events.enumerated().map { index, e -> SpanPresentation in
            let progress: Double
            let phase: Double?
            if let begin = e.begin, let end = e.end {
                let a = Time(begin.numerator, begin.denominator)
                let b = Time(end.numerator, end.denominator)
                phase = time.seconds(since: a) / b.seconds(since: a) - 0.5
                progress = time <= a ? 0 : time >= b ? 1 : time.seconds(since: a) / b.seconds(since: a)
            } else {
                progress = 0
                phase = nil
            }
            let age = e.verticalEvent.map { time.seconds(since: Time($0.numerator, $0.denominator)) }
            let u = max(0, age ?? 0) / p.tau
            var displacement = p.amplitude * (1 + u) * exp(-u)
            var glyphs: [GlyphPresentation] = []
            if let motion, let begin = e.begin, let end = e.end {
                let a = Time(begin.numerator, begin.denominator).seconds
                let b = Time(end.numerator, end.denominator).seconds
                displacement -= motion.liftOffset(begin: a, at: time.seconds)
                if emphasizes(index) {
                    let spanText = (text as NSString).substring(with: NSRange(location: e.start, length: e.length))
                    glyphs = motion.glyphs(for: spanText, begin: a, end: b, at: time.seconds)
                }
            }
            let scale = glyphs.map(\.scale).max() ?? 1
            let glow = glyphs.map(\.glow).max() ?? 0
            return SpanPresentation(
                start: e.start, length: e.length, progress: progress,
                displacement: displacement, phase: phase, scale: scale, glow: glow, glyphs: glyphs)
        }
        return ParagraphSnapshot(time: time, spans: states)
    }
    /// Reflow into a fixed canvas without changing source ranges or timing events.
    public func adapted(to canvas: LyricsCanvas) -> ParagraphInput {
        var parameters = self.parameters
        parameters.width += canvas.widthExtension - self.canvas.widthExtension
        var result = ParagraphInput(
            text: text, canvasWidth: canvas.width, canvasHeight: canvas.isPhone ? canvas.height : nil,
            parameters: parameters, events: events, appearance: appearance, paragraphStyle: paragraphStyle,
            breakEvidence: breakEvidence, motion: motion)
        result.rightAligned = rightAligned
        result.fillDeadline = fillDeadline
        result.repeatedEmphasis = repeatedEmphasis
        result.emphasisDecided = emphasisDecided
        return result
    }
    /// Fitted static reconstruction, conditional on observed line structure.
    public static func latin(text: String = "A careful draft—\nwith room to revise.") -> ParagraphInput {
        var p = ParagraphParameters()
        p.size = 104.25
        p.width = 987
        p.originX = 96
        p.originY = 687
        p.lineAdvance = 125.5
        p.amplitude = 0
        p.dimOpacity = 1
        return ParagraphInput(text: text, parameters: p, events: [], paragraphStyle: .latinStatic)
    }
    /// Line-level local input keeps measured base metrics but supplies no glyph timing.
    public static func supplied(text: String, japanese: Bool) -> ParagraphInput {
        var p = japanese ? ParagraphParameters() : latin().parameters
        p.amplitude = 0
        p.dimOpacity = 1
        return ParagraphInput(
            text: text, parameters: p, events: [], paragraphStyle: japanese ? .japaneseStatic : .latinStatic,
            breakEvidence: "supplied-explicit-structure")
    }
    /// Supplied segment intervals; the appearance mapping is a synthetic visualization.
    public static func suppliedTimed(text: String, japanese: Bool, events: [AppearanceEvent], motion: WordMotion? = nil)
        -> ParagraphInput
    {
        var p = supplied(text: text, japanese: japanese).parameters
        p.dimOpacity = 0.42
        var soft = SoftAppearance()
        soft.intervalScale = 1
        soft.softness = 0.25
        soft.completedOpacity = 1
        return ParagraphInput(
            text: text, parameters: p, events: events, appearance: japanese && motion == nil ? soft : nil,
            paragraphStyle: japanese ? .japaneseTimed : .latinTimed, breakEvidence: "supplied-explicit-structure",
            motion: motion)
    }
    /// Original synthetic text and timings, independent of commercial references.
    public static func synthetic(canvasWidth: Int = 1179, softened: Bool = false) -> ParagraphInput {
        let text = "さくらさくら\nやよいの空は"
        var index = 0
        var order = 0
        var events: [AppearanceEvent] = []
        for c in text {
            let count = String(c).utf16.count
            if c != "\n" {
                let center = 600 + Int64(order) * 150
                events.append(
                    AppearanceEvent(
                        start: index, length: count, begin: ParagraphTime(center - 60, 600),
                        end: ParagraphTime(center + 60, 600), verticalEvent: ParagraphTime(center, 600)))
                order += 1
            }
            index += count
        }
        var parameters = ParagraphParameters()
        if softened { parameters.dimOpacity = 0.438 }
        return ParagraphInput(
            text: text, canvasWidth: canvasWidth, parameters: parameters, events: events,
            appearance: softened ? SoftAppearance() : nil)
    }
}
/// Lift (pixels upward), scale about the glyph's own center and glow opacity of one grapheme cluster of an emphasized
/// word at one instant. A cluster that is not a letter, ideograph or kana follows the plain lift only.
public struct GlyphPresentation: Equatable, Codable, Sendable {
    public let lift, scale, glow: Double
    public let isLetter: Bool
    public init(lift: Double, scale: Double, glow: Double, isLetter: Bool) {
        self.lift = lift
        self.scale = scale
        self.glow = glow
        self.isLetter = isLetter
    }
}
public struct SpanPresentation: Equatable, Codable, Sendable {
    public let start, length: Int
    public let progress, displacement: Double
    public let phase: Double?
    /// Largest glyph scale and glow opacity of the span, 1 and 0 without emphasis; `glyphs` holds the detail.
    public var scale = 1.0, glow = 0.0
    /// One entry per grapheme cluster of an emphasized span, in order; empty for any other span. `displacement` stays
    /// the plain lift, which a glyph of `glyphs` replaces.
    public var glyphs: [GlyphPresentation] = []
    public init(
        start: Int, length: Int, progress: Double, displacement: Double, phase: Double?, scale: Double = 1,
        glow: Double = 0, glyphs: [GlyphPresentation] = []
    ) {
        self.start = start
        self.length = length
        self.progress = progress
        self.displacement = displacement
        self.phase = phase
        self.scale = scale
        self.glow = glow
        self.glyphs = glyphs
    }
}
public struct ParagraphSnapshot: Equatable, Sendable {
    public let time: Time
    public let spans: [SpanPresentation]
}
