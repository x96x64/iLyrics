import Foundation

/// Fixed internal layouts. The video layouts are synthetic 9:16 adaptations, not native device geometry.
public enum LyricsCanvas: Sendable, Equatable {
    /// The native iPhone canvas, the full-width 9:16 video, and the 9:16 video whose controls and lyrics keep a
    /// margin on both sides for players that crop the sides of a full-screen video.
    case native, video, reels

    /// Width of the layout that holds every control and lyric line.
    public var width: Int {
        switch self {
        case .native: 1179
        case .video: 1440
        case .reels: 1304
        }
    }
    public var height: Int { self == .native ? 2556 : 2560 }
    /// Horizontal distance from the frame's left edge to the layout.
    ///
    /// Instagram Reels on an iPhone with a 1179 × 2556 display scales a 1080 × 1920 video to the height of the
    /// player and crops 51 video pixels from each side, measured on one screenshot. That is 68 pixels of this
    /// 1440-pixel frame; the measurement is provisional, and other devices and players may crop differently.
    public var inset: Double { self == .reels ? 68 : 0 }
    public var widthExtension: Double { Double(width - 1179) }
    public var bottomExtension: Double { self == .native ? 0 : 4 }
    public static func forWidth(_ width: Int) -> Self {
        switch width {
        case 1440: .video
        case 1304: .reels
        default: .native
        }
    }

    /// The canvas of the shipped command: the full-width 9:16 video (1440 layout pixels wide).
    public static let product: Self = .video

    /// Name of the environment variable that only measurement tooling sets to `native` to render at the 1179-wide
    /// device canvas, so a render compares with a native recording at equal scale. It is undocumented in the help
    /// on purpose: the product keeps `product`, and `native` is allowed for tests and measurement only.
    public static let measurementVariable = "ILYRICS_MEASUREMENT_CANVAS"

    /// The canvas a render uses: `product` (or `.reels` for the Reels safe area), unless `environment` selects the
    /// measurement canvas, in which case `.native` is used.
    public static func selected(reelsSafeArea: Bool, environment: [String: String]) -> Self {
        if environment[measurementVariable] == "native" { return .native }
        return reelsSafeArea ? .reels : product
    }

    /// Encoded frame size of a render on this canvas: 1080 x 1920 for the video layouts, and the 1180 x 2556 pixels
    /// of a native recording (the even-width encoding of the 1179-wide canvas) for `.native`.
    public var exportSize: (width: Int, height: Int) { self == .native ? (1180, 2556) : (1080, 1920) }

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
