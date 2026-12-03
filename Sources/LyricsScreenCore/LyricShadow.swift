import Foundation

/// Constant soft dark drop shadow behind lyric text.
///
/// The maintainer observes that native Music on iPhone (iOS 27.2.1) draws a soft dark shadow behind white lyrics on
/// essentially all backgrounds, clearly on light and warm artwork. Two measurements on the mid-gray en-bad recording
/// (docs/reports/lyric-drop-shadow.md) found no darkening above about 1 to 2 encoded levels, either within 30 px of
/// the glyphs (plane-fitted background) or as a broad darkening of the text block up to 160 px away, so the strength
/// of the native shadow is not measured. Every constant is PROVISIONAL: a conservative, just-visible synthetic value
/// (a second, warm native recording also showed none). Calibration is a change to this struct
/// alone.
///
/// The shadow is black, Gaussian, drawn under the glyphs, and its opacity is multiplied by the paragraph's own
/// opacity, so inactive lines (translucent and blurred) have a proportionally fainter shadow. It depends on no
/// backdrop, so it is a function of the presentation snapshot alone.
public struct LyricShadow: Equatable, Sendable {
    /// Shadow opacity before the paragraph's own opacity (provisional).
    public var opacity = 0.2
    /// Core Graphics shadow blur parameter in layout pixels (provisional; about 6 pt at three layout pixels per point).
    public var blur = 18.0
    /// Downward shadow offset in layout pixels (provisional; about 1 pt).
    public var offset = 3.0

    public static let provisional = LyricShadow()

    public init() {}

    /// Opacity of the shadow of a paragraph drawn at `paragraphOpacity`, clamped to [0, opacity].
    public func opacity(paragraphOpacity: Double) -> Double {
        opacity * min(1, max(0, paragraphOpacity))
    }
}
