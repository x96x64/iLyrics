import Foundation
import TimelineCore

/// Blur and opacity of one paragraph. `blur` is a Gaussian sigma in layout pixels, `opacity` multiplies the
/// paragraph, and `focus` in [0, 1] is the weight of the focused paragraph's own appearance (1 at focus, 0 at one
/// line or farther).
public struct InactiveAppearance: Equatable, Sendable {
    public let blur, opacity, focus: Double
}
/// Distance-dependent appearance of lines that do not hold focus, for every script.
///
/// Native Music on iPhone (iOS 27.2.1, reference-private measurements summarized in
/// docs/reports/interlude-and-inactive-line-rendering.md) blurs and dims a line by its signed distance from the
/// focused line. A layout pixel equals a native recording pixel at the same relative layout (the lyric font size is
/// 103.25 layout px in both), so the constants below are in layout pixels as measured by same-line matching: the sharp
/// active crop of a line, re-blurred, fitted to the crop of the same line while inactive. The opacities were calibrated
/// by matching the peak contrast of inactive lines, relative to white, between native recordings and our own renders
/// at matched blur; they are synthetic calibration constants, not measured alphas. During an interlude the indicator
/// is the focus anchor and the next line is one line below it. The 0.15 s smoothstep ingress is an earlier bounded fit.
public enum InactiveTreatment {
    /// Sigma in layout pixels at signed distances 0, 1, 2 and 3 lines below focus.
    static let below: [Double] = [0, 7.5, 10.2, 12.2]
    /// Sigma in layout pixels one or more lines above focus.
    static let above = 9.5
    /// Opacity at signed distances 0 to 4 lines below focus; farther lines keep the last value.
    public static let belowOpacity: [Double] = [1, 0.33, 0.285, 0.255, 0.225]
    /// Opacity one or more lines above focus.
    public static let aboveOpacity = 0.34
    /// Seconds of the smoothstep that moves a line's distance after a focus event.
    static let ingress = 0.15

    /// Blur sigma in layout pixels at a continuous signed distance (positive below focus).
    public static func blur(distance x: Double) -> Double {
        if x <= 0 { return above * min(1, -x) }
        if x >= 3 { return below[3] }
        let i = Int(x)
        return below[i] + (below[i + 1] - below[i]) * (x - Double(i))
    }
    /// Opacity at a continuous signed distance, interpolated linearly between whole lines.
    public static func opacity(distance x: Double) -> Double {
        if x <= 0 { return 1 - (1 - aboveOpacity) * min(1, -x) }
        if x >= 4 { return belowOpacity[4] }
        let i = Int(x)
        return belowOpacity[i] + (belowOpacity[i + 1] - belowOpacity[i]) * (x - Double(i))
    }
    /// Signed line distance of every paragraph after an event, given the highest paragraph focused before it.
    private static func mapping(
        _ event: FocusEvent, previous: ((Int) -> Int)?, highest: Int
    ) -> (Int) -> Int {
        if let _ = event.gap {
            // The first line after the gap is one line below the indicator; earlier lines are above it.
            let first = highest + 1
            return { $0 >= first ? $0 - first + 1 : $0 - first }
        }
        if event.paragraph >= 0 { return { $0 - event.paragraph } }
        // Before any focus, every line is below it; a later release keeps every distance, but the line that held focus
        // is now above it.
        guard let previous else { return { $0 + 1 } }
        return { previous($0) == 0 ? -1 : previous($0) }
    }
    /// Appearance of a line at `lineOffset` further lines below the given paragraph, such as the virtual line that
    /// holds the songwriter credits one position below the last paragraph; `focus` is that line's own focus weight.
    public static func evaluate(
        _ time: Time, paragraph: Int, events: [FocusEvent], lineOffset: Double = 0
    ) -> InactiveAppearance {
        var map: ((Int) -> Int)?
        var highest = -1
        var start = events[0].time
        func resolve(_ event: FocusEvent) {
            map = mapping(event, previous: map, highest: highest)
            if event.paragraph >= 0 { highest = max(highest, event.paragraph) }
        }
        resolve(events[0])
        var initial = Double(map!(paragraph))
        var target = initial
        func value(_ t: Time) -> Double {
            let x = max(0, min(1, t.seconds(since: start) / ingress))
            return initial + (target - initial) * x * x * (3 - 2 * x)
        }
        for event in events.dropFirst() where event.time <= time {
            let current = value(event.time)
            resolve(event)
            initial = current
            start = event.time
            target = Double(map!(paragraph))
        }
        let x = value(time) + lineOffset
        return InactiveAppearance(
            blur: blur(distance: x), opacity: opacity(distance: x), focus: max(0, 1 - abs(x)))
    }
}
