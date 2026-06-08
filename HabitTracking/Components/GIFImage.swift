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
struct GIFImage: UIViewRepresentable {
    let name: String
    var contentMode: UIView.ContentMode = .scaleAspectFill

    func makeUIView(context: Context) -> UIImageView {
        let v = UIImageView()
        v.contentMode = contentMode
        v.clipsToBounds = true
        v.image = Self.animatedImage(named: name)
        return v
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        uiView.contentMode = contentMode
        if uiView.image == nil {
            uiView.image = Self.animatedImage(named: name)
        }
    }

    // MARK: - Animated image construction

    private static var cache: [String: UIImage] = [:]
    private static let cacheLock = NSLock()

    static func animatedImage(named name: String) -> UIImage? {
        cacheLock.lock()
        if let cached = cache[name] {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        let data: Data? = {
            if let asset = NSDataAsset(name: name) { return asset.data }
            if let url = Bundle.main.url(forResource: name, withExtension: "gif"),
               let d = try? Data(contentsOf: url) { return d }
            return nil
        }()

        let image: UIImage? = {
            if let data = data, let src = CGImageSourceCreateWithData(data as CFData, nil) {
                let count = CGImageSourceGetCount(src)
                if count > 1 {
                    var frames: [UIImage] = []
                    var duration: TimeInterval = 0
                    for i in 0..<count {
                        guard let cg = CGImageSourceCreateImageAtIndex(src, i, nil) else { continue }
                        frames.append(UIImage(cgImage: cg))
                        duration += frameDelay(src: src, index: i)
                    }
                    return UIImage.animatedImage(with: frames, duration: duration)
                }
            }
            return UIImage(named: name)
        }()

        if let image = image {
            cacheLock.lock()
            cache[name] = image
            cacheLock.unlock()
        }
        return image
    }

    /// Returns the first frame of a (possibly animated) GIF as a UIImage. Used
    /// where a static thumbnail is wanted (e.g. task list cards).
    static func firstFrame(named name: String) -> UIImage? {
        let data: Data? = {
            if let asset = NSDataAsset(name: name) { return asset.data }
            if let url = Bundle.main.url(forResource: name, withExtension: "gif"),
               let d = try? Data(contentsOf: url) { return d }
            return nil
        }()
        if let data = data,
           let src = CGImageSourceCreateWithData(data as CFData, nil),
           CGImageSourceGetCount(src) > 0,
           let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) {
            return UIImage(cgImage: cg)
        }
        return UIImage(named: name)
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
func gifAsset(for lowerTitle: String) -> String {
    let t = lowerTitle
    switch true {
    case t.contains("wake"), t.contains("morning"), t.contains("alarm"):   return "wake_up"
    case t.contains("math"), t.contains("solve"), t.contains("calculate"): return "math"
    case t.contains("run"),  t.contains("walk"),  t.contains("exercise"):  return "run"
    case t.contains("read"), t.contains("book"),  t.contains("learn"):     return "read"
    case t.contains("social"), t.contains("share"):                        return "social"
    case t.contains("groom"),  t.contains("enhance"):                      return "grooming"
    case t.contains("to do"),  t.contains("todo"), t.contains("list"):     return "todo"
    case t.contains("screen"), t.contains("mobile"), t.contains("addict"): return "screen_time"
    case t.contains("week"),   t.contains("update"):                       return "weekly"
    case t.contains("meet"):                                               return "meeting"
    default:                                                               return "engage"
    }
}
