import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ImageDownsampler {
    static func isValidImage(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
        return CGImageSourceGetCount(source) > 0
    }

    /// How a downsampled image is re-encoded for storage.
    enum Encoding {
        /// Lossless.
        case png
        /// JPEG for opaque images, PNG when the image has an alpha channel.
        /// Used for captured images and fetched link previews.
        case jpegUnlessTransparent
    }

    static let jpegQuality = 0.8

    /// The one encoding every capture path stores: Share extension, file
    /// import, Photos, clipboard and drop. Existing images are not re-encoded.
    static func downsampleForStorage(_ data: Data) -> Data {
        downsample(data, maximumPixelSize: 1_200, encoding: .jpegUnlessTransparent)
    }

    static func downsample(
        _ data: Data,
        maximumPixelSize: Int,
        encoding: Encoding = .png
    ) -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return data
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixelSize
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return data
        }

        let usesJPEG = encoding == .jpegUnlessTransparent && !hasAlpha(image)
        let type = usesJPEG ? UTType.jpeg : UTType.png
        let properties: [CFString: Any] = usesJPEG
            ? [kCGImageDestinationLossyCompressionQuality: jpegQuality]
            : [:]

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output,
            type.identifier as CFString,
            1,
            nil
        ) else {
            return data
        }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return data }
        return output as Data
    }

    private static func hasAlpha(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast:
            false
        default:
            true
        }
    }
}
