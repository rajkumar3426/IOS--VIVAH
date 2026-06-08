import Foundation
import UIKit
import ImageIO

/// Mirrors the Android `uriToBase64` (downsampled JPEG) and `uriToRawBase64`
/// (raw bytes) helpers used before submitting proof to the server.
enum MediaEncoder {

    /// Encodes a local file URL to Base64. Runs off the main thread.
    /// - Parameters:
    ///   - url: local file URL.
    ///   - isAudio: when true, raw bytes are encoded (lossless). When false, the
    ///     file is treated as an image, downsampled to `maxDimension`, and
    ///     JPEG-compressed before base64 encoding — matches Android.
    ///   - maxDimension: maximum pixel side for image downsample.
    static func encodeFile(
        at url: URL,
        isAudio: Bool,
        maxDimension: CGFloat = 1024
    ) async -> String? {
        await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let data: Data?
                if isAudio {
                    data = try? Data(contentsOf: url)
                } else if let image = downsampleImage(at: url, maxDimension: maxDimension) {
                    data = image.jpegData(compressionQuality: 0.85)
                } else {
                    data = try? Data(contentsOf: url)
                }
                continuation.resume(returning: data?.base64EncodedString())
            }
        }
    }

    /// Downsamples an image at `url` so its longest side is at most `maxDimension`.
    private static func downsampleImage(at url: URL, maxDimension: CGFloat) -> UIImage? {
        let options: [NSString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDimension
        ]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else {
            return UIImage(contentsOfFile: url.path)
        }
        return UIImage(cgImage: cg)
    }

    /// Mirrors `clearTempPhotoCache(context)` — drops temp files from this app
    /// that we wrote when capturing proof. Safe to call any time.
    static func clearTempCache() {
        let dir = FileManager.default.temporaryDirectory
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil
        ) else { return }
        for f in items where f.lastPathComponent.hasPrefix("capture-") {
            try? FileManager.default.removeItem(at: f)
        }
    }
}
