import Foundation
import XCTest

final class CarrierStorageTests: XCTestCase {
    func testAsciiNormalizationDoesNotRewriteUnicode() {
        XCTAssertEqual(CarrierCode(" /ab+-.12 ")?.value, "/AB+-.12")
        XCTAssertNil(CarrierCode("/ABß123"))
        XCTAssertNil(CarrierCode("/ABı1234"))
    }

    func testDiscardedAndFailedWallpaperImportsLeaveCommittedPreviewIntact() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let preview = root.appendingPathComponent("preview.jpg")
        try Data([1]).write(to: preview)
        do {
            let older = try StagedWallpaper(data: Data([2]), destination: preview)
            XCTAssertEqual(try Data(contentsOf: preview), Data([1]))
            try StagedWallpaper(data: Data([3]), destination: preview).commit()
            withExtendedLifetime(older) {}
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.path), ["preview.jpg"])
        XCTAssertThrowsError(try StagedWallpaper(data: Data([4]), destination: root).commit())
        XCTAssertEqual(try Data(contentsOf: preview), Data([3]))
    }
}
