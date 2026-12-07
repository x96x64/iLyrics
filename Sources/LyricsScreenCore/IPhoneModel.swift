/// An iPhone screen size that a render can target, from the iPhone X onward.
///
/// The pixel sizes are Apple's published specifications (portrait width x height), not measurements. The layout is
/// the one measured on a single device, 1179 wide. For a model it is scaled to the model's width, which keeps the
/// layout at 1179 pixels and changes only its height to `layoutHeight`, rounded to whole pixels: a taller screen
/// extends the layout at the bottom, and a shorter one crops it at the bottom (the controls move up by the
/// difference, at most 5 layout pixels). Both adaptations are synthetic. The layout is drawn over the whole frame,
/// so a rounding remainder of less than one pixel is stretched away.
public struct IPhoneModel: Sendable, Equatable {
    /// Lowercase kebab-case name used on the command line.
    public let slug: String
    /// Published screen width in pixels (portrait).
    public let width: Int
    /// Published screen height in pixels (portrait).
    public let height: Int

    /// Height of the 1179-wide layout that has this model's aspect ratio, rounded half up.
    public var layoutHeight: Int { (1179 * height + width / 2) / width }

    /// The canvas for this model; the measured 2556-pixel layout itself where the aspect ratio matches it.
    public var canvas: LyricsCanvas { .forWidth(1179, height: layoutHeight) }

    /// Encoded frame size. An odd width is raised by one pixel because the encoder needs even sizes, as the native
    /// 1179-wide canvas is encoded 1180 wide; the extra column is not drawn on.
    public var exportSize: (width: Int, height: Int) { ((width + 1) / 2 * 2, (height + 1) / 2 * 2) }

    /// The layout heights that models produce; the default 1206 x 2622 canvas has 2563.
    public static let layoutHeights: Set<Int> = Set(all.map(\.layoutHeight))

    public static func named(_ slug: String) -> IPhoneModel? { all.first { $0.slug == slug } }

    /// Slugs in release order.
    public static var slugs: [String] { all.map(\.slug) }

    /// Published sizes with the slugs that share them.
    private static let sizes: [(width: Int, height: Int, slugs: [String])] = [
        (1125, 2436, ["x", "xs", "11-pro"]), (1242, 2688, ["xs-max", "11-pro-max"]), (828, 1792, ["xr", "11"]),
        (1080, 2340, ["12-mini", "13-mini"]),
        (1170, 2532, ["12", "12-pro", "13", "13-pro", "14", "16e", "17e"]),
        (1284, 2778, ["12-pro-max", "13-pro-max", "14-plus"]),
        (1179, 2556, ["14-pro", "15", "15-pro", "16"]),
        (1290, 2796, ["14-pro-max", "15-plus", "15-pro-max", "16-plus"]),
        (1206, 2622, ["16-pro", "17", "17-pro", "18-pro"]),
        (1320, 2868, ["16-pro-max", "17-pro-max", "18-pro-max"]), (1260, 2736, ["air"]),
    ]

    /// Every model, in release order.
    public static let all: [IPhoneModel] = {
        let order = [
            "x", "xs", "xs-max", "xr", "11", "11-pro", "11-pro-max", "12-mini", "12", "12-pro", "12-pro-max",
            "13-mini", "13", "13-pro", "13-pro-max", "14", "14-plus", "14-pro", "14-pro-max", "15", "15-plus",
            "15-pro", "15-pro-max", "16e", "16", "16-plus", "16-pro", "16-pro-max", "17e", "17", "air", "17-pro",
            "17-pro-max", "18-pro", "18-pro-max",
        ]
        return order.map { slug in
            let size = sizes.first { $0.slugs.contains(slug) }!
            return IPhoneModel(slug: slug, width: size.width, height: size.height)
        }
    }()
}
