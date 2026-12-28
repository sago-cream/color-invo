import UIKit
import XCTest

final class PaletteTests: XCTestCase {
    func testHueFamiliesOutrankShades() throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40)).image { context in
            for (index, color) in [UIColor.red, .systemRed, .red, .blue, .green].enumerated() {
                color.setFill()
                context.fill(CGRect(x: index * 8, y: 0, width: 8, height: 40))
            }
        }
        let colors = WallpaperPaletteGenerator.representativeColors(from: try XCTUnwrap(image.cgImage))
        XCTAssertEqual(colors.count, 3)
        XCTAssertTrue(colors.contains { $0.green > 0.9 && $0.red < 0.1 })
        XCTAssertTrue(colors.contains { $0.blue > 0.9 && $0.red < 0.1 })
        XCTAssertGreaterThan(try XCTUnwrap(colors.first).red, 0.9)
    }

    func testAdjacentTealAndBlueStayDistinct() throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 60, height: 40)).image { context in
            for (index, color) in BarcodePalette.showcaseSourceColors.enumerated() {
                UIColor(color.color).setFill()
                context.fill(CGRect(x: index * 20, y: 0, width: 20, height: 40))
            }
        }
        let colors = WallpaperPaletteGenerator.representativeColors(from: try XCTUnwrap(image.cgImage))
        XCTAssertEqual(colors.count, 3)
    }

    func testSingleHueTintsAndPaint() {
        for hex: UInt32 in [0, 0xFFFFFF, 0x808080, 0x00FFFF, 0xFF0000, 0x000080, 0x008000] {
            let palettes = WallpaperPaletteGenerator.palettes(from: [RGBAColor(hex: hex)])
            XCTAssertEqual(Set(palettes.map { $0.backgroundColor.hexString }).count, 3)
            XCTAssertTrue(palettes.allSatisfy { $0.meetsCommercialGuidance })
            XCTAssertEqual(Set(palettes.map { $0.paintColor.hexString }).count, 3)
            if hex == 0x808080 {
                for color in palettes.map(\.backgroundColor) {
                    XCTAssertEqual(color.red, color.green)
                    XCTAssertEqual(color.green, color.blue)
                }
            }
        }
    }
}
