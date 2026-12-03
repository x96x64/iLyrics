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
/// docs/reports/interlude-and-inactive-line-rendering.md) blurs a line by its signed distance from the focused
/// line: sigma 1.7 pt one line below, 3.0 pt two lines below, 3.7 pt three or more lines below, and about 2.7 pt for
/// lines above. A layout pixel is a third of a point (103.25 layout px for the measured font size), so the sigmas
/// below are measured values times 3. Opacity is flat in distance. During an interlude the indicator is the focus
/// anchor and the next line is one line below it. The 0.15 s smoothstep ingress is an earlier bounded fit, and the
/// opacity constant is a synthetic calibration against native peak-over-background alpha on light and dark artwork, not a measured alpha.
public enum InactiveTreatment {
    /// Sigma in layout pixels at signed distances 0, 1, 2 and 3 lines below focus (measured points times three).
    static let below: [Double] = [0, 5.1, 9.0, 11.1]
    /// Sigma in layout pixels one or more lines above focus (2.7 pt times three).
    static let above = 8.1
    /// Opacity of an inactive line relative to the focused line, flat in distance (synthetic calibration against
    /// native alpha-over-background measurements on light and dark artwork; blur supplies the fall-off).
    public static let inactiveOpacity = 0.4
    /// Seconds of the smoothstep that moves a line's distance after a focus event.
    static let ingress = 0.15

    /// Blur sigma in layout pixels at a continuous signed distance (positive below focus).
    public static func blur(distance x: Double) -> Double {
        if x <= 0 { return above * min(1, -x) }
        if x >= 3 { return below[3] }
        let i = Int(x)
        return below[i] + (below[i + 1] - below[i]) * (x - Double(i))
    }
    /// Opacity at a continuous signed distance, falling linearly to the inactive level over the first line.
    public static func opacity(distance x: Double) -> Double {
        1 - (1 - inactiveOpacity) * min(1, abs(x))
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
    public static func evaluate(_ time: Time, paragraph: Int, events: [FocusEvent]) -> InactiveAppearance {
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
        let x = value(time)
        return InactiveAppearance(
            blur: blur(distance: x), opacity: opacity(distance: x), focus: max(0, 1 - abs(x)))
    }
}
