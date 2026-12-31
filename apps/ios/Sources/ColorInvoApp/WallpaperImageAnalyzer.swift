import Foundation
import ImageIO
import UniformTypeIdentifiers

struct WallpaperImageAnalysis: Sendable {
    let previewData: Data
    let sourceColors: [RGBAColor]
    let palettes: [BarcodePalette]
}

enum WallpaperImageAnalyzer {
    static let maximumPixelLength = 2560

    static func analyze(_ data: Data) -> WallpaperImageAnalysis? {
        guard
            let imageSource = CGImageSourceCreateWithData(data as CFData, nil),
            // ImageIO can report a truncated JPEG as complete and fill missing rows with gray.
            // Allow trailing data. An embedded thumbnail can also contain this marker, so this
            // only rejects files that definitively lack a JPEG end-of-image marker.
            CGImageSourceGetType(imageSource) as String? != UTType.jpeg.identifier
                || data.range(of: Data([0xFF, 0xD9]), options: .backwards) != nil,
            let previewImage = downsampledImage(from: imageSource),
            let previewData = jpegData(from: previewImage)
        else {
            return nil
        }

        let sourceColors = WallpaperPaletteGenerator.representativeColors(from: previewImage)
        let palettes = WallpaperPaletteGenerator.palettes(from: sourceColors)
        guard !palettes.isEmpty else {
            return nil
        }

        return WallpaperImageAnalysis(
            previewData: previewData,
            sourceColors: sourceColors,
            palettes: palettes
        )
    }

    private static func downsampledImage(from imageSource: CGImageSource) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixelLength,
        ]

        return CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary)
    }

    private static func jpegData(from image: CGImage) -> Data? {
        let data = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(
                data,
                UTType.jpeg.identifier as CFString,
                1,
                nil
            )
        else {
            return nil
        }

        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.94,
        ]
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }

        return data as Data
    }
}
