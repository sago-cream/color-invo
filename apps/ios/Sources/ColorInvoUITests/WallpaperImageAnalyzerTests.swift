import ImageIO
import UniformTypeIdentifiers
import XCTest

final class WallpaperImageAnalyzerTests: XCTestCase {
    func testMissingJPEGEndMarkerRejectsImportButTrailingDataIsAllowed() throws {
        let jpeg = try fixture(type: .jpeg)
        let marker = try XCTUnwrap(jpeg.range(of: Data([0xFF, 0xD9])))
        XCTAssertNil(WallpaperImageAnalyzer.analyze(jpeg.prefix(upTo: marker.lowerBound)))
        XCTAssertNil(WallpaperImageAnalyzer.analyze(jpeg.prefix(jpeg.count / 2)))
        XCTAssertNotNil(WallpaperImageAnalyzer.analyze(jpeg + Data([0, 1, 2])))
    }

    func testRotatedJPEGExportsUprightWithoutUpscaling() throws {
        let analysis = try XCTUnwrap(WallpaperImageAnalyzer.analyze(fixture(type: .jpeg, orientation: 6)))
        let source = try XCTUnwrap(CGImageSourceCreateWithData(analysis.previewData as CFData, nil))
        XCTAssertEqual(CGImageSourceGetType(source) as String?, UTType.jpeg.identifier)
        let preview = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(preview.width, 120)
        XCTAssertEqual(preview.height, 240)
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        XCTAssertEqual(properties?[kCGImagePropertyOrientation] as? Int ?? 1, 1)
    }

    func testTransparentPNGStillUsesVisiblePixelsForPalette() throws {
        XCTAssertNil(WallpaperImageAnalyzer.analyze(try fixture(type: .png, alpha: 0)))
        let analysis = try XCTUnwrap(WallpaperImageAnalyzer.analyze(fixture(type: .png, alpha: 0.6)))
        let color = try XCTUnwrap(analysis.sourceColors.first)
        XCTAssertGreaterThan(color.red, 0.95)
        XCTAssertLessThan(color.green, 0.05)
    }

    private func fixture(type: UTType, orientation: Int = 1, alpha: CGFloat = 1) throws -> Data {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 240, height: 120, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: alpha)
        context.fill(CGRect(x: 0, y: 0, width: 240, height: 120))
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), [
            kCGImagePropertyOrientation: orientation,
            kCGImageDestinationEmbedThumbnail: false,
        ] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }
}
