import Foundation
import CoreGraphics
import CoreImage
import LyricsScreenCore

/// Finite isolated paragraph tiles. No control or background pixels enter blur.
/// All integer-radius kernels are evaluated once, outside frame evaluation.
final class InactiveTiles {
    /// Largest integer sigma of the precomputed kernels, in layout pixels (the farthest inactive blur is 11.1).
    static let maximumRadius = 12
    let images: [CGImage]
    let bounds: CGRect
    init(_ source: CGImage) {
        let bytes = [UInt8](source.dataProvider!.data! as Data)
        let w = source.width
        let h = source.height
        var x0 = w
        var y0 = h
        var x1 = 0
        var y1 = 0
        for y in 0..<h {
            for x in 0..<w where bytes[y * source.bytesPerRow + x * 4 + 3] > 0 {
                x0 = min(x0, x)
                y0 = min(y0, y)
                x1 = max(x1, x + 1)
                y1 = max(y1, y + 1)
            }
        }
        x0 = max(0, x0 - 40)
        y0 = max(0, y0 - 40)
        x1 = min(w, max(x0 + 1, x1 + 40))
        y1 = min(h, max(y0 + 1, y1 + 40))
        let cropped = source.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))!
        bounds = CGRect(x: x0, y: h - y1, width: x1 - x0, height: y1 - y0)
        let image = CIImage(cgImage: cropped)
        images = (0...Self.maximumRadius).map { radius in
            if radius == 0 { return cropped }
            return CoreImageRaster.image(image.applyingGaussianBlur(sigma: Double(radius)), from: image.extent)
        }
    }
    /// Soft shadow of the tile nearest to the given blur, drawn below the glyphs; `opacity` is the paragraph opacity.
    func drawShadow(_ blur: Double, opacity: Double, translation: Double, shadow: LyricShadow, into c: CGContext) {
        guard opacity > 0.002 else { return }
        let image = images[min(Self.maximumRadius, max(0, Int(blur.rounded())))]
        let r = bounds.offsetBy(dx: 0, dy: -translation)
        let away = Double(image.width) + Double(c.width)
        c.saveGState()
        c.setShadow(
            offset: CGSize(width: -away, height: -shadow.offset), blur: shadow.blur,
            color: CGColor(gray: 0, alpha: shadow.opacity(paragraphOpacity: opacity)))
        c.draw(image, in: r.offsetBy(dx: away, dy: 0))
        c.restoreGState()
    }
    func draw(_ blur: Double, opacity: Double, translation: Double, into c: CGContext) {
        let blur = min(blur, Double(Self.maximumRadius))
        let low = Int(floor(blur))
        let high = min(Self.maximumRadius, low + 1)
        let fraction = blur - Double(low)
        let r = bounds.offsetBy(dx: 0, dy: -translation)
        // Additive accumulation preserves a convex interpolation of premultiplied
        // masks; ordinary source-over would darken overlapping intermediate tiles.
        c.saveGState()
        c.setAlpha(opacity)
        c.beginTransparencyLayer(in: r.insetBy(dx: 0, dy: -2), auxiliaryInfo: nil)
        c.setBlendMode(.plusLighter)
        // Subpixel placement is the same complementary-weight interpolation in the vertical direction.
        let base = r.minY.rounded(.down)
        let f = r.minY - base
        let lowRect = CGRect(x: r.minX, y: base, width: r.width, height: r.height)
        for (image, weight) in [(images[low], 1 - fraction), (images[high], fraction)] where weight > 0 {
            c.setAlpha(weight * (1 - f))
            c.draw(image, in: lowRect)
            if f > 1e-6 {
                c.setAlpha(weight * f)
                c.draw(image, in: lowRect.offsetBy(dx: 0, dy: 1))
            }
        }
        c.setBlendMode(.normal)
        c.endTransparencyLayer()
        c.restoreGState()
    }
}

/// Inactive tiles shared by renderers of one scene. Tiles are immutable once built, so concurrent drawing
/// is safe; the lock covers only lookup, construction, and bounded least-recently-built eviction.
final class TileCache: @unchecked Sendable {
    private let lock = NSLock(), capacity: Int
    private var tiles: [Int: InactiveTiles] = [:], order: [Int] = []
    init(capacity: Int) { self.capacity = capacity }
    func tiles(_ index: Int, make: () throws -> InactiveTiles) rethrows -> InactiveTiles {
        lock.lock()
        defer { lock.unlock() }
        if let cached = tiles[index] { return cached }
        let built = try make()
        if tiles.count >= capacity, let oldest = order.first {
            tiles.removeValue(forKey: oldest)
            order.removeFirst()
        }
        tiles[index] = built
        order.append(index)
        return built
    }
}
