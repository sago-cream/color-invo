import XCTest

final class ColorInvoControlInteractionUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
    }

    func testWallpaperPaletteControlsStayInteractiveAcrossStyles() {
        launchShowcaseApp()

        for style in ["貓貓", "顏料", "極簡"] {
            selectDecoration(style)
            XCTAssertTrue(
                app.buttons["wallpaperPaletteOption.0"].isEnabled,
                "wallpaper palettes should be enabled for \(style)"
            )

            for index in [1, 2, 0] {
                perform(.palette(index))
            }

            assertColorPickerFrames()
        }
    }

    func testColorPickersAcceptTapsAfterPaletteSwitching() {
        for identifier in ["backgroundColorPicker", "barColorPicker"] {
            launchShowcaseApp()

            perform(.palette(1))
            perform(.palette(2))
            perform(.palette(0))
            perform(.palette(2))

            let picker = control(identifier)
            XCTAssertTrue(picker.waitForExistence(timeout: 3), "\(identifier) should exist")
            scrollToHittable(picker)
            XCTAssertTrue(picker.isHittable, "\(identifier) should remain hittable")
            picker.tap()

            app.terminate()
        }
    }

    private func launchShowcaseApp() {
        app?.terminate()
        app = XCUIApplication()
        app.launchArguments = ["--showcase-data"]
        app.launchEnvironment["COLORINVO_SHOWCASE_DATA"] = "1"
        app.launch()

        XCTAssertTrue(
            app.buttons["wallpaperPaletteOption.0"].waitForExistence(timeout: 8),
            "Showcase wallpaper palette options should load"
        )
    }

    private func perform(_ operation: ControlOperation) {
        switch operation {
        case .palette:
            let button = app.buttons[operation.identifier]
            XCTAssertTrue(button.exists || button.waitForExistence(timeout: 3), "\(operation.identifier) should exist")
            scrollToHittable(button)
            XCTAssertTrue(button.isHittable, "\(operation.identifier) should be hittable")
            button.tap()
            XCTAssertTrue(
                button.waitForValue("selected", timeout: 3),
                "\(operation.identifier) should become selected"
            )
        }
    }

    private func selectDecoration(_ label: String) {
        let picker = app.segmentedControls["decorationPicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 3), "decoration picker should exist")

        let button = picker.buttons[label]
        XCTAssertTrue(button.exists || button.waitForExistence(timeout: 3), "\(label) decoration should exist")
        scrollToHittable(button)
        XCTAssertTrue(button.isHittable, "\(label) decoration should be hittable")
        button.tap()
    }

    private func assertColorPickerFrames(
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let identifiers = ["backgroundColorPicker", "barColorPicker"]

        for identifier in identifiers {
            let element = control(identifier)
            XCTAssertTrue(
                element.waitForExistence(timeout: 3),
                "\(identifier) should exist",
                file: file,
                line: line
            )
            XCTAssertTrue(element.hasUsableFrame, "\(identifier) should keep a usable frame", file: file, line: line)
        }

    }

    private func control(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    private func scrollToHittable(_ element: XCUIElement) {
        for _ in 0..<4 {
            if element.isHittable { return }
            if element.frame.midY < app.frame.midY {
                app.swipeDown()
            } else {
                app.swipeUp()
            }
        }
    }
}

private enum ControlOperation {
    case palette(Int)

    var identifier: String {
        switch self {
        case .palette(let index):
            return "wallpaperPaletteOption.\(index)"
        }
    }
}

private extension XCUIElement {
    var hasUsableFrame: Bool {
        frame.width >= 40 && frame.height >= 40
    }

    func waitForValue(_ expectedValue: String, timeout: TimeInterval) -> Bool {
        if value as? String == expectedValue { return true }

        let predicate = NSPredicate { element, _ in
            guard let element = element as? XCUIElement else {
                return false
            }

            return element.value as? String == expectedValue
        }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)

        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }
}
