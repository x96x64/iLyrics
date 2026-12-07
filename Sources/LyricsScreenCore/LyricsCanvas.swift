import Foundation

/// Fixed internal layouts. The video layouts are synthetic 9:16 adaptations, not native device geometry.
public enum LyricsCanvas: Sendable, Equatable {
    /// The native iPhone canvas, the full-width 9:16 video, and the 9:16 video whose controls and lyrics keep a
    /// margin on both sides for players that crop the sides of a full-screen video.
    ///
    /// `iphone` extends the measured iPhone 16 layout (1179 wide, no width extension) at the bottom to the screen
    /// aspect ratio of the iPhone 18 Pro. The extension is synthetic, and the 1206 x 2622 size comes from Apple's
    /// published specification, not from geometry measured on that device.
    case native, video, reels, iphone

    /// Width of the layout that holds every control and lyric line.
    public var width: Int {
        switch self {
        case .native, .iphone: 1179
        case .video: 1440
        case .reels: 1304
        }
    }
    public var height: Int {
        switch self {
        case .native: 2556
        case .iphone: Self.iphoneHeight
        case .video, .reels: 2560
        }
    }
    /// Layout height of `iphone`: 1179 * 2622 / 1206 = 2563.3 rounded to whole pixels. The remaining 0.3 pixel is
    /// absorbed by drawing the layout over the whole 1206 x 2622 frame, a vertical stretch of 0.01 percent.
    public static let iphoneHeight = 2563
    /// Horizontal distance from the frame's left edge to the layout.
    ///
    /// Instagram Reels on an iPhone with a 1179 × 2556 display scales a 1080 × 1920 video to the height of the
    /// player and crops 51 video pixels from each side, measured on one screenshot. That is 68 pixels of this
    /// 1440-pixel frame; the measurement is provisional, and other devices and players may crop differently.
    public var inset: Double { self == .reels ? 68 : 0 }
    public var widthExtension: Double { Double(width - 1179) }
    public var bottomExtension: Double {
        switch self {
        case .native: 0
        case .iphone: Double(Self.iphoneHeight - 2556)
        case .video, .reels: 4
        }
    }
    /// The canvas of a layout `width` pixels wide; `height` tells `iphone` from `native`, which share a width.
    public static func forWidth(_ width: Int, height: Int? = nil) -> Self {
        switch width {
        case 1440: .video
        case 1304: .reels
        default: height == iphoneHeight ? .iphone : .native
        }
    }

    /// The canvas of the shipped command: the full-width 9:16 video (1440 layout pixels wide).
    public static let product: Self = .video

    /// Name of the environment variable that only measurement tooling sets to `native` to render at the 1179-wide
    /// device canvas, so a render compares with a native recording at equal scale. It is undocumented in the help
    /// on purpose: the product keeps `product`, and `native` is allowed for tests and measurement only.
    public static let measurementVariable = "ILYRICS_MEASUREMENT_CANVAS"

    /// The canvas a render uses: `product` (or `.reels` for the Reels safe area, or `.iphone` when `iphone` is set),
    /// unless `environment` selects the measurement canvas, in which case `.native` is used.
    public static func selected(reelsSafeArea: Bool, iphone: Bool = false, environment: [String: String]) -> Self {
        if environment[measurementVariable] == "native" { return .native }
        if iphone { return .iphone }
        return reelsSafeArea ? .reels : product
    }

    /// Encoded frame size of a render on this canvas: 1080 x 1920 for the video layouts, the 1180 x 2556 pixels of a
    /// native recording (the even-width encoding of the 1179-wide canvas) for `.native`, and the published
    /// 1206 x 2622 pixels of the iPhone 18 Pro screen for `.iphone`.
    public var exportSize: (width: Int, height: Int) {
        switch self {
        case .native: (1180, 2556)
        case .iphone: (1206, 2622)
        case .video, .reels: (1080, 1920)
        }
    }

    /// The same anchors position component rectangles and runtime symbol ink centers.
    public func offset(for part: ScreenPart) -> (x: Double, y: Double) {
        let x: Double
        switch part {
        case .more, .remaining, .next, .volumeHigh, .bottomRight, .singCompact, .singExpanded:
            x = widthExtension
        case .handle, .playback, .bottomCenter:
            x = widthExtension / 2
        default: x = 0
        }
        let y: Double
        switch part {
        case .progress, .elapsed, .remaining, .previous, .playback, .next, .volume, .volumeLow, .volumeHigh,
            .bottomLeft, .bottomCenter, .bottomRight, .translation, .singCompact, .singExpanded:
            y = bottomExtension
        default: y = 0
        }
        return (x, y)
    }

    public func bounds(_ native: ScreenBounds, for part: ScreenPart) -> ScreenBounds {
        let shift = offset(for: part)
        let grows = [.title, .artist, .progress, .volume].contains(part)
        return .init(
            native.x + shift.x, native.y + shift.y,
            native.width + (grows ? widthExtension : 0), native.height)
    }
    public var viewport: ScreenBounds { .init(72, 550, 1040 + widthExtension, 950 + bottomExtension) }
    public var expandedViewport: ScreenBounds { .init(72, 550, 1040 + widthExtension, Double(height) - 550) }
}
