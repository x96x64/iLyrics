import Foundation
import TimelineCore

/// Three-dot instrumental-gap indicator, evaluated from elapsed media time within a supplied gap.
///
/// Fill and unlit level were fitted to three iPhone 16 recordings on iOS 27.0.1 (docs/reports/gap-indicator.md); the
/// pulse range and phase, the linear fades and the exit shrink were measured on seven iPhone 16 recordings on
/// iOS 27.2.1 (docs/reports/gap-indicator-remeasurement.md, docs/reference-data/gap/indicator-ios-27-2-1.json), and
/// the entry delay, the exit timing and the fill timing were measured again in
/// docs/reports/interlude-and-inactive-line-rendering.md. Dots appear `delay` seconds after the gap begins (an opening
/// gap already shows them), fill in order so that the third dot is full `lead` seconds before the dots vanish, and
/// vanish `exitLead` seconds before the gap end after a linear fade, while the group pulses between 1 - 2 * amplitude
/// and 1 of its largest size. The pulse period varies by song and within a song, 4.3-5.7 s; `period` is a median
/// default.
public struct GapIndicator: Equatable, Sendable {
    /// Seconds before the dots vanish by which the third dot is full.
    public let lead: Double
    /// Fraction of each dot's third of the fill interval spent rising.
    public let ramp: Double
    /// Unlit dot opacity relative to a lit dot.
    public let unlit: Double
    /// The group scale oscillates between `1 - 2 * amplitude` and 1; `phase` is relative to the entry midpoint.
    public let amplitude, period, phase: Double
    public let fadeIn, fadeOut: Double
    /// Seconds from the gap beginning to the start of the entry fade; the pulse and fill start with it.
    public let delay: Double
    /// Seconds before the gap end at which the exit fade has completed and the dots are gone.
    public let exitLead: Double
    /// Seconds from the start of an opening gap to the start of its first dot's fill and of the pulse.
    public let openingDelay: Double

    public init(
        lead: Double, ramp: Double, unlit: Double, amplitude: Double, period: Double, phase: Double,
        fadeIn: Double, fadeOut: Double, delay: Double = 0, exitLead: Double = 0, openingDelay: Double? = nil
    ) throws {
        let opening = openingDelay ?? delay
        let values = [lead, ramp, unlit, amplitude, period, phase, fadeIn, fadeOut, delay, exitLead, opening]
        guard values.allSatisfy(\.isFinite), (0...10).contains(lead), ramp > 0, ramp <= 1, (0...1).contains(unlit),
            (0..<0.5).contains(amplitude), period > 0, fadeIn >= 0, fadeOut >= 0, (0...10).contains(delay),
            (0...10).contains(exitLead), (0...10).contains(opening)
        else { throw ScreenError.invalid("Gap indicator parameters") }
        self.lead = lead
        self.ramp = ramp
        self.unlit = unlit
        self.amplitude = amplitude
        self.period = period
        self.phase = phase
        self.fadeIn = fadeIn
        self.fadeOut = fadeOut
        self.delay = delay
        self.exitLead = exitLead
        self.openingDelay = opening
    }

    /// Measured on iOS 27.2.1 unless noted: delay 0.87 s after the previous line leaves focus (n = 11, range
    /// 0.77-0.97), third dot full 2.6 s before the dots vanish (one interlude; inferred as a constant), dots gone
    /// 0.40 s before the next line's first word with a linear fade of 0.22 s (18 exits, half brightness at 0.48 s,
    /// range 0.37-0.53; the earlier 0.77 s used a recording clock that ran 0.3 s late), ramp 0.69, unlit 0.14, pulse
    /// 0.125 / 4.85 s / -0.25 rad (period spread 4.3-5.7 s) locked to the exit, linear entry fade of 0.8 s. The first dot of an
    /// opening gap starts to fill 1.5 s after the start (n = 5, range 1.27-2.30 s; a rounded central value).
    public static let fitted = try! GapIndicator(
        lead: 2.6, ramp: 0.69, unlit: 0.14, amplitude: 0.125, period: 4.85, phase: -0.25,
        fadeIn: 0.8, fadeOut: 0.22, delay: 0.87, exitLead: 0.40, openingDelay: 1.5)
    /// Shortest silence, from the previous line's focus leave to the next line's start, that shows the dots.
    /// Native showed none for 4.5, 7.05 and 5.3 s (an introduction) and showed them for 9.5 s (8.2 s from the focus
    /// leave); 8.0 s is an inferred value between those bounds, not a measured threshold.
    public static let minimumGap = 8.0
    /// Seconds before the next line's first word at which that line starts to move into focus after an interlude: the
    /// dots are gone `exitLead` earlier, a pause of 0.03 s follows (measured, 18 exits), and the list scrolls.
    public static let exitFocusLead = 0.37
    /// Time constant of the critically damped scroll that leaves a gap. The measured remaining fractions 0.53, 0.28,
    /// 0.18, 0.05 and 0.02 at 0.1, 0.167, 0.2, 0.3 and 0.35 s after the start are matched to within 0.03 by 0.0625 s.
    public static let exitTau = 0.0625
    /// Time constant of the critically damped scroll that enters a gap. Fitted to the rows below the gap in 13 native
    /// entries (iOS 27.2.1): 0.060 to 0.066 s, equal to the exit constant; see docs/reports/interlude-entry-motion.md.
    public static let entryTau = 0.0625
    /// Measured native geometry (iOS 27.2.1): the largest diameter, the center spacing at the largest and smallest
    /// pulse, the fixed middle-dot center x, and the focused center y.
    public static let diameter = 43.4, maxSpacing = 68.5, minSpacing = 55.75
    public static let middleCenterX = 174.0, focusedCenterY = 761.0
    /// Layout height reserved for the indicator, from dot center to the following paragraph's slot. The list moved
    /// 196-200 native pixels when the next line took focus after an interlude (iOS 27.2.1, 13 of 13 interludes); the
    /// earlier value of 226 moved 15% too far.
    public static let slotHeight = 198.0
    /// Fraction of the largest size the group has when the dots are gone. Measured on 18 exits (iOS 27.2.1): the
    /// diameter fell from 43.7 to 33.4 px (0.76) at the half-brightness instant and, extrapolated, to about 0.64 at the
    /// last visible instant.
    public static let exitScale = 0.64
    /// Seconds before the dots vanish at which the release begins, from the smallest size (measured: 33 px held until
    /// 1.75 s before the next line, 18 of 18 exits, spread 0.03 s).
    public static let releaseLead = 1.35
    /// Seconds the cubic ease-out from the smallest to the largest size takes (measured 0.9-1.0 s to within 0.1 px).
    public static let releaseDuration = 1.1
    /// Seconds before the dots vanish at which the exit shrink begins, and the exponent of its ease-in.
    public static let shrinkDuration = 0.35, shrinkPower = 1.7
    /// Phase of an opening gap's pulse, which begins at its largest size (measured) and then shrinks.
    static let openingPhase = Double.pi / 2

    /// Half-open state over `[0, duration - exitLead)`; outside that interval the indicator is absent. An opening
    /// gap, which starts with the song, shows the dots from its first instant at full size and unlit until
    /// `openingDelay`.
    public func evaluate(elapsed: Double, duration: Double, opening: Bool = false) -> GapIndicatorState? {
        guard duration > 0, elapsed >= 0, elapsed < duration else { return nil }
        // Native behavior for gaps shorter than the shortest measured one (9.5 s) is unmeasured: the delay and the exit
        // lead are capped at a quarter of the gap, and the fill keeps at least half of what remains.
        let vanish = duration - min(exitLead, duration / 4)
        guard elapsed < vanish else { return nil }
        let start = min(opening ? openingDelay : delay, duration / 4)
        let active = elapsed - start
        let complete = max(vanish - lead, start + (vanish - start) / 2)
        // Fill position: 0 at `start` for an interlude; an opening gap starts its first dot's rise there.
        let origin = opening ? 0.5 - ramp / 2 : 0
        let end = 2.5 + ramp / 2
        let u = origin + active * (end - origin) / (complete - start)
        let fills = (0..<3).map { k in min(1, max(0, (u - (Double(k) + 0.5 - ramp / 2)) / ramp)) }
        let entry = opening ? 1 : (fadeIn > 0 ? min(1, max(0, active / fadeIn)) : (active >= 0 ? 1 : 0))
        let exit = fadeOut > 0 ? min(1, (vanish - elapsed) / fadeOut) : 1
        // The pulse is phase-locked to the exit: its smallest size falls `releaseLead` before the vanish, so the period
        // is adjusted within [3.5, 7] s toward the nominal one. From there the group grows to the largest size with a
        // cubic ease-out (the release) and then shrinks while it fades.
        let low = max(start, vanish - Self.releaseLead)
        let cycle = lockedPeriod(from: low, start: start, opening: opening)
        func pulseAt(_ t: Double) -> Double {
            let a = t - start
            if opening { return a < 0 ? 1 : (1 + sin(2 * Double.pi * a / cycle + Self.openingPhase)) / 2 }
            return (1 + sin(2 * Double.pi * (a - fadeIn / 2) / cycle + phase)) / 2
        }
        let pulse: Double
        if elapsed < low {
            pulse = pulseAt(elapsed)
        } else {
            let from = pulseAt(low)
            let r = min(1, (elapsed - low) / Self.releaseDuration)
            pulse = from + (1 - from) * (1 - (1 - r) * (1 - r) * (1 - r))
        }
        let s = min(1, max(0, (elapsed - (vanish - Self.shrinkDuration)) / Self.shrinkDuration))
        let shrink = 1 - (1 - Self.exitScale) * pow(s, Self.shrinkPower)
        let scale = (1 - 2 * amplitude + 2 * amplitude * pulse) * shrink
        return GapIndicatorState(
            fills: fills, opacities: fills.map { unlit + (1 - unlit) * $0 }, scale: scale,
            diameter: Self.diameter * scale,
            spacing: (Self.minSpacing + (Self.maxSpacing - Self.minSpacing) * pulse) * shrink,
            visibility: entry * exit)
    }
}

extension GapIndicator {
    /// Pulse period for which a smallest size falls at `low`: the value within [3.5, 7] s closest to the nominal
    /// period among whole numbers of cycles, or the nominal period when the exit is too close to the start.
    func lockedPeriod(from low: Double, start: Double, opening: Bool) -> Double {
        let span = low - start - (opening ? 0 : fadeIn / 2)
        guard span > 0 else { return period }
        // Angle travelled by the sine argument between its zero-phase origin and the k-th smallest size.
        let base = opening ? Double.pi : -Double.pi / 2 - phase
        var best: Double?
        for k in 0..<40 {
            let angle = base + 2 * Double.pi * Double(k)
            guard angle > 0 else { continue }
            let candidate = 2 * Double.pi * span / angle
            guard (3.5...7).contains(candidate) else { continue }
            if best == nil || abs(candidate - period) < abs(best! - period) { best = candidate }
        }
        return best ?? period
    }
}

public struct GapIndicatorState: Equatable, Sendable {
    public let fills, opacities: [Double]
    /// Group size relative to the largest pulse, including the exit shrink.
    public let scale: Double
    /// Dot diameter and center spacing in native pixels.
    public let diameter, spacing, visibility: Double
}

/// A supplied instrumental gap occupying one layout slot in media time.
public struct CompositionGap: Sendable {
    public let position: Double
    public let begin, end: Time
    public let indicator: GapIndicator
    public init(position: Double, begin: Time, end: Time, indicator: GapIndicator = .fitted) {
        self.position = position
        self.begin = begin
        self.end = end
        self.indicator = indicator
    }
}

public struct GapPresentation: Equatable, Sendable {
    public let index: Int
    /// Vertical offset of the dot centers from the focused native center.
    public let translationY: Double
    public let state: GapIndicatorState?
}
