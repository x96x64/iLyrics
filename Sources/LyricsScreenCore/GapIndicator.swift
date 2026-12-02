import Foundation
import TimelineCore

/// Three-dot instrumental-gap indicator, evaluated from elapsed media time within a supplied gap.
///
/// Fill and unlit level were fitted to three iPhone 16 recordings on iOS 27.0.1 (docs/reports/gap-indicator.md); the
/// entry delay, the pulse range and phase, the linear fades and the exit shrink were measured again on seven iPhone 16
/// recordings on iOS 27.2.1 (docs/reports/gap-indicator-remeasurement.md, docs/reference-data/gap/indicator-ios-27-2-1.json).
/// Dots appear `delay` seconds after the gap begins (an opening gap already shows them), then fill in order across the
/// remaining interval minus a fixed lead while the group pulses between 1 - 2 * amplitude and 1 of its largest size.
/// The pulse period varies by song and within a song, 4.3-5.7 s; `period` is a median default.
public struct GapIndicator: Equatable, Sendable {
    /// Seconds before the gap end by which the third dot completes its fill.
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

    public init(
        lead: Double, ramp: Double, unlit: Double, amplitude: Double, period: Double, phase: Double,
        fadeIn: Double, fadeOut: Double, delay: Double = 0
    ) throws {
        let values = [lead, ramp, unlit, amplitude, period, phase, fadeIn, fadeOut, delay]
        guard values.allSatisfy(\.isFinite), (0...10).contains(lead), ramp > 0, ramp <= 1, (0...1).contains(unlit),
            (0..<0.5).contains(amplitude), period > 0, fadeIn >= 0, fadeOut >= 0, (0...10).contains(delay)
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
    }

    /// Measured on iOS 27.2.1 unless noted: delay 2.4 s (n = 13, sd 0.7 against extracted line ends), lead 1.6 s
    /// (n = 13, sd 0.8; 2.2 s on iOS 27.0.1), ramp 0.69, unlit 0.14, pulse 0.125 / 4.85 s / -0.25 rad (period spread
    /// 4.3-5.7 s), linear fades of 0.8 s and 0.15 s.
    public static let fitted = try! GapIndicator(
        lead: 1.6, ramp: 0.69, unlit: 0.14, amplitude: 0.125, period: 4.85, phase: -0.25,
        fadeIn: 0.8, fadeOut: 0.15, delay: 2.4)
    /// Measured native geometry (iOS 27.2.1): the largest diameter, the center spacing at the largest and smallest
    /// pulse, the fixed middle-dot center x, and the focused center y.
    public static let diameter = 43.4, maxSpacing = 68.5, minSpacing = 55.75
    public static let middleCenterX = 174.0, focusedCenterY = 761.0
    /// Layout height reserved for the indicator, from dot center to the following paragraph's slot.
    public static let slotHeight = 226.0
    /// Fraction of its size the group has at the end of the exit fade; the same fade shrinks it from the full scale.
    public static let exitScale = 0.75
    /// Phase of an opening gap's pulse, which begins at its largest size (measured) and then shrinks.
    static let openingPhase = Double.pi / 2

    /// Half-open state over `[0, duration)`; outside that interval the indicator is absent. An opening gap, which
    /// starts with the song, shows the dots from its first instant at full size and unlit until `delay`.
    public func evaluate(elapsed: Double, duration: Double, opening: Bool = false) -> GapIndicatorState? {
        guard duration > 0, elapsed >= 0, elapsed < duration else { return nil }
        // Native behavior for gaps shorter than the shortest measured one (9.5 s) is unmeasured: the delay is capped
        // at a quarter of the gap, and the fill keeps at least half of what remains.
        let start = min(delay, duration / 4)
        let active = elapsed - start
        let interval = max(duration - start - lead, (duration - start) / 2)
        let u = 3 * active / interval
        let fills = (0..<3).map { k in min(1, max(0, (u - (Double(k) + 0.5 - ramp / 2)) / ramp)) }
        let entry = opening ? 1 : (fadeIn > 0 ? min(1, max(0, active / fadeIn)) : (active >= 0 ? 1 : 0))
        let exit = fadeOut > 0 ? min(1, (duration - elapsed) / fadeOut) : 1
        let swing: Double
        if opening {
            swing = active < 0 ? 1 : sin(2 * Double.pi * active / period + Self.openingPhase)
        } else {
            swing = sin(2 * Double.pi * (active - fadeIn / 2) / period + phase)
        }
        // Pulse position in [0, 1]: 1 is the largest size.
        let pulse = opening && active < 0 ? 1 : (1 + swing) / 2
        let shrink = Self.exitScale + (1 - Self.exitScale) * exit
        let scale = (1 - 2 * amplitude + 2 * amplitude * pulse) * shrink
        return GapIndicatorState(
            fills: fills, opacities: fills.map { unlit + (1 - unlit) * $0 }, scale: scale,
            diameter: Self.diameter * scale,
            spacing: (Self.minSpacing + (Self.maxSpacing - Self.minSpacing) * pulse) * shrink,
            visibility: entry * exit)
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
