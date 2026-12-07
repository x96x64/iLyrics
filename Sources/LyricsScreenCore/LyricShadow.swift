import Foundation

/// Optional constant soft dark drop shadow behind lyric text.
///
/// Native Music on iPhone (iOS 27.2.1) shows no measurable dark shadow. On the native en-sample-1 recording
/// (background luminance about 60 to 70 of 255, the darkest and brownest of the available clips, 1180 x 2556) the
/// luminance beside the right end of fully sung active lines, relative to the same columns 110 px above and below, is
/// within +/-0.5 level for 2 to 60 px (docs/reports/lyric-shadow-measurement.md). A black shadow of opacity a, one
/// Gaussian blur and no offset would darken the pixels beside a line end by about a * 0.5 * 65 levels, so the
/// measured bound is a < 0.02 at 1 sigma of the estimator, and the earlier en-sample-2 measurement (background about
/// 90) agrees. The renderer therefore draws no shadow by default (`ScreenRenderer.lyricShadow` is nil).
///
/// `candidate` is the former synthetic value, kept only as an opt-in for experiments and for the tests of the drawing
/// code: opacity 0.2, blur 18 layout pixels, offset 3 layout pixels. It is NOT a native measurement.
///
/// The shadow is black, Gaussian, drawn under the glyphs, and its opacity is multiplied by the paragraph's own
/// opacity, so inactive lines (translucent and blurred) have a proportionally fainter shadow. It depends on no
/// backdrop, so it is a function of the presentation snapshot alone.
public struct LyricShadow: Equatable, Sendable {
    /// Shadow opacity before the paragraph's own opacity (synthetic).
    public var opacity = 0.2
    /// Core Graphics shadow blur parameter in layout pixels (synthetic; about 6 pt at three layout pixels per point).
    public var blur = 18.0
    /// Downward shadow offset in layout pixels (synthetic; about 1 pt).
    public var offset = 3.0

    /// Synthetic, opt-in shadow; native shows none (see the type documentation).
    public static let candidate = LyricShadow()

    public init() {}

    /// Opacity of the shadow of a paragraph drawn at `paragraphOpacity`, clamped to [0, opacity].
    public func opacity(paragraphOpacity: Double) -> Double {
        opacity * min(1, max(0, paragraphOpacity))
    }
}
