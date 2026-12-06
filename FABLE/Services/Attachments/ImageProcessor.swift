import Foundation
import UIKit
import ImageIO

enum ImageProcessingError: LocalizedError {
    case invalidImageData
    case encodingFailed
    case exceedsSizeLimit(maxBytes: Int)

    var errorDescription: String? {
        switch self {
        case .invalidImageData:
            return "The selected image could not be decoded."
        case .encodingFailed:
            return "Failed to compress the selected image."
        case .exceedsSizeLimit(let maxBytes):
            let formatted = ByteCountFormatter.string(fromByteCount: Int64(maxBytes), countStyle: .file)
            return "Image exceeds the maximum allowed size (\(formatted))."
        }
    }
}

struct ProcessedImage {
    let jpegData: Data
    let width: Int
    let height: Int
}

/// Memory-conscious image processor tuned for older devices such as iPhone 6s.
enum ImageProcessor {
    private static let thumbnailCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 40
        return cache
    }()
    static let maxDimension: CGFloat = 1600
    static let maxCompressedBytes: Int = 4 * 1024 * 1024

    static func process(_ image: UIImage, compressionQuality: CGFloat = 0.78) throws -> ProcessedImage {
        let resized = downscaleIfNeeded(image, maxDimension: maxDimension)
        var quality = compressionQuality
        guard var data = resized.jpegData(compressionQuality: quality) else {
            throw ImageProcessingError.encodingFailed
        }

        // Progressively step down quality if needed to stay within memory & upload budget
        while data.count > maxCompressedBytes && quality > 0.35 {
            quality -= 0.15
            if let smaller = resized.jpegData(compressionQuality: quality) {
                data = smaller
            } else {
                break
            }
        }

        guard data.count <= maxCompressedBytes else {
            throw ImageProcessingError.exceedsSizeLimit(maxBytes: maxCompressedBytes)
        }

        let pixelWidth = Int(resized.size.width * resized.scale)
        let pixelHeight = Int(resized.size.height * resized.scale)
        return ProcessedImage(jpegData: data, width: pixelWidth, height: pixelHeight)
    }

    /// Downsamples an image file on disk directly via ImageIO without decoding the full bitmap into RAM.
    static func thumbnail(at fileURL: URL, maxPixelSize: CGFloat = 240) -> UIImage? {
        let cacheKey = "\(fileURL.path)_\(Int(maxPixelSize))" as NSString
        if let cached = thumbnailCache.object(forKey: cacheKey) {
            return cached
        }
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, sourceOptions as CFDictionary) else {
            return nil
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
            return nil
        }
        let image = UIImage(cgImage: cgImage)
        thumbnailCache.setObject(image, forKey: cacheKey)
        return image
    }

    private static func downscaleIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let width = image.size.width * image.scale
        let height = image.size.height * image.scale
        let longest = max(width, height)
        guard longest > maxDimension, longest > 0 else { return image }

        let scaleFactor = maxDimension / longest
        let targetSize = CGSize(width: floor(width * scaleFactor), height: floor(height * scaleFactor))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
