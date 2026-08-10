import SwiftUI
import UIKit
import ImageIO

/// Renders a (possibly animated) GIF from the app bundle or Assets.xcassets.
///
/// Lookup order:
/// 1. `NSDataAsset(name:)` — works if the GIF is added to Assets.xcassets as a Data Set
/// 2. `Bundle.main.url(forResource: name, withExtension: "gif")` — works if the GIF is
///    added to the project as a loose resource
/// 3. `UIImage(named:)` — final fallback (renders the first frame from Assets.xcassets)
///
/// The habit artwork is authored far larger than it is drawn — run.gif is 24
/// frames of 966×876, habit.gif is 448 frames of 400×400 — and decoding those at
/// full size costs 80–290 MB per animation. Frames are therefore decoded
/// straight down to `maxPixelSize` and long GIFs are sampled to a frame budget,
/// which is what keeps the heavier ones (Walking, To-Do List) rendering at all.
struct GIFImage: UIViewRepresentable {
    let name: String
    /// Fit, not fill: the artwork sits in a fixed square box and filling it
    /// crops a wide frame down to its middle. Matches Android's ContentScale.Fit.
    var contentMode: UIView.ContentMode = .scaleAspectFit

    /// Longest side any decoded frame is given, in pixels. The biggest box in
    /// the app is 180pt, so this still has headroom at 3× scale.
    private static let maxPixelSize = 320

    /// Frames kept for one animation. habit.gif ships 448 of them; past roughly
    /// this many the extra frames cost memory without reading as smoother.
    private static let maxFrames = 72

    final class Coordinator {
        /// Name currently decoding or decoded into this view, so a SwiftUI
        /// update pass cannot kick off the same expensive decode again.
        var handledName: String?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIImageView {
        let v = UIImageView()
        v.contentMode = contentMode
        v.clipsToBounds = true
        // A UIImageView would otherwise insist on its image's own size.
        v.setContentHuggingPriority(.defaultLow, for: .horizontal)
        v.setContentHuggingPriority(.defaultLow, for: .vertical)
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        v.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        load(into: v, coordinator: context.coordinator)
        return v
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        uiView.contentMode = contentMode
        load(into: uiView, coordinator: context.coordinator)
    }

    /// Take the size the layout offers.
    ///
    /// SwiftUI's default sizing for a representable asks the UIKit view for its
    /// intrinsic size, and a UIImageView's intrinsic size is the *image's* —
    /// 320pt across for a downsampled frame. The view was therefore laid out far
    /// larger than the `.frame()` around it and clipped to its middle, which is
    /// what cut the tops and bottoms off the animations. Accepting the proposal
    /// hands the fitting back to `contentMode`, where it belongs.
    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiView: UIImageView,
        context: Context
    ) -> CGSize? {
        guard let width = proposal.width, let height = proposal.height else { return nil }
        return CGSize(width: width, height: height)
    }

    /// Decoding even a downsampled animation takes long enough to leave the box
    /// empty if it runs inline, so the still first frame goes up straight away
    /// and the animation replaces it once it is ready.
    private func load(into view: UIImageView, coordinator: Coordinator) {
        guard coordinator.handledName != name else { return }
        coordinator.handledName = name

        if let ready = Self.cache.object(forKey: name as NSString) {
            view.image = ready
            return
        }

        view.image = Self.firstFrame(named: name)
        DispatchQueue.global(qos: .userInitiated).async {
            guard let animated = Self.animatedImage(named: name) else { return }
            DispatchQueue.main.async {
                // A recycled view may have moved on to another habit by now.
                guard coordinator.handledName == name else { return }
                view.image = animated
            }
        }
    }

    // MARK: - Caches

    /// Cost-limited so the heaviest animations evict each other instead of every
    /// habit's artwork staying resident for the life of the process.
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 48 * 1024 * 1024
        return c
    }()

    private static let firstFrameCache = NSCache<NSString, UIImage>()

    // MARK: - Decoding

    /// Raw GIF bytes, from an asset catalog Data Set or a loose bundle resource.
    private static func gifData(named name: String) -> Data? {
        if let asset = NSDataAsset(name: name) { return asset.data }
        if let url = Bundle.main.url(forResource: name, withExtension: "gif") {
            return try? Data(contentsOf: url)
        }
        return nil
    }

    private static var thumbnailOptions: CFDictionary {
        [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
    }

    static func animatedImage(named name: String) -> UIImage? {
        if let cached = cache.object(forKey: name as NSString) { return cached }

        guard let data = gifData(named: name),
              let src = CGImageSourceCreateWithData(data as CFData, nil) else {
            return UIImage(named: name)
        }

        let count = CGImageSourceGetCount(src)
        guard count > 1 else { return firstFrame(named: name) }

        // Sampling keeps every frame's delay in the total, so dropping frames
        // never speeds the animation up — it just plays with fewer of them.
        let step = max(1, Int((Double(count) / Double(maxFrames)).rounded(.up)))

        var frames: [UIImage] = []
        var duration: TimeInterval = 0
        var index = 0
        while index < count {
            var slice: TimeInterval = 0
            for i in index..<min(index + step, count) {
                slice += frameDelay(src: src, index: i)
            }
            if let cg = CGImageSourceCreateThumbnailAtIndex(src, index, thumbnailOptions) {
                frames.append(UIImage(cgImage: cg))
                duration += slice
            }
            index += step
        }

        guard let image = UIImage.animatedImage(with: frames, duration: duration) else {
            return firstFrame(named: name)
        }

        let bytesPerFrame = Int(image.size.width * image.size.height * image.scale * image.scale) * 4
        cache.setObject(image, forKey: name as NSString, cost: bytesPerFrame * frames.count)
        return image
    }

    /// Returns the first frame of a (possibly animated) GIF as a UIImage. Used
    /// where a static thumbnail is wanted (e.g. task list cards) and as the
    /// stand-in while the animation decodes.
    static func firstFrame(named name: String) -> UIImage? {
        if let cached = firstFrameCache.object(forKey: name as NSString) { return cached }

        let image: UIImage? = {
            if let data = gifData(named: name),
               let src = CGImageSourceCreateWithData(data as CFData, nil),
               CGImageSourceGetCount(src) > 0,
               let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbnailOptions) {
                return UIImage(cgImage: cg)
            }
            return UIImage(named: name)
        }()

        if let image = image {
            firstFrameCache.setObject(image, forKey: name as NSString)
        }
        return image
    }

    private static let ratioCache = NSCache<NSString, NSNumber>()

    /// Native width ÷ height of the artwork, read from the file header without
    /// decoding a frame. The habit GIFs range from 720×420 to 454×498, so a
    /// caller that wants to show one whole has to size its box from this.
    /// Falls back to 1 (square) when the asset cannot be read.
    static func aspectRatio(named name: String) -> CGFloat {
        if let cached = ratioCache.object(forKey: name as NSString) {
            return CGFloat(cached.doubleValue)
        }
        var ratio: CGFloat = 1
        if let data = gifData(named: name),
           let src = CGImageSourceCreateWithData(data as CFData, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
           let w = props[kCGImagePropertyPixelWidth] as? Double,
           let h = props[kCGImagePropertyPixelHeight] as? Double,
           w > 0, h > 0 {
            ratio = CGFloat(w / h)
        }
        ratioCache.setObject(NSNumber(value: Double(ratio)), forKey: name as NSString)
        return ratio
    }

    private static func frameDelay(src: CGImageSource, index: Int) -> TimeInterval {
        let props = CGImageSourceCopyPropertiesAtIndex(src, index, nil) as? [CFString: Any]
        let gif = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let unclamped = gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double
        let clamped = gif?[kCGImagePropertyGIFDelayTime] as? Double
        let d = unclamped ?? clamped ?? 0.1
        return max(d, 0.02)
    }
}

/// Maps a task title to its GIF asset name. Shared by submit + completed sheets
/// and the task card.
///
/// Order matters: the specific habits come first, so "Public Speaking (Weekly)"
/// is not swallowed by the generic "week" rule, and "Business Center Login" is
/// matched before the "list"/"login" rules further down.
func gifAsset(for lowerTitle: String) -> String {
    let t = lowerTitle
    switch true {
    case t.contains("wake"), t.contains("morning"), t.contains("alarm"):   return "wake_up"
    case t.contains("twitter"), t.contains("tweet"), t.contains("post"):   return "twitter"
    case t.contains("income"), t.contains("earning"),
         t.contains("sales"),  t.contains("revenue"):                      return "income"
    case t.contains("business"), t.contains("center"),
         t.contains("centre"),   t.contains("login"):                      return "business_center"
    case t.contains("social"), t.contains("share"):                        return "social"
    case t.contains("speak"),  t.contains("public"):                       return "meeting"
    case t.contains("rider"),  t.contains("racer"):                        return "run"
    case t.contains("math"), t.contains("solve"), t.contains("calculate"): return "math"
    case t.contains("run"),  t.contains("walk"),  t.contains("exercise"):  return "run"
    case t.contains("read"), t.contains("book"),  t.contains("learn"):     return "read"
    case t.contains("groom"),  t.contains("enhance"):                      return "grooming"
    case t.contains("to do"),  t.contains("todo"), t.contains("list"):     return "todo"
    case t.contains("screen"), t.contains("mobile"), t.contains("addict"): return "screen_time"
    case t.contains("week"),   t.contains("update"):                       return "weekly"
    case t.contains("meet"):                                               return "meeting"
    default:                                                               return "engage"
    }
}
