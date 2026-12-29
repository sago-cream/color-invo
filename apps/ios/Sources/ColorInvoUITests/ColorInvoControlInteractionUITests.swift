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

    func testSavedPaletteAndWallpaperVisibilitySurviveRelaunch() {
        launchShowcaseApp()
        perform(.palette(1))
        let background = control("backgroundColorPicker")
        XCTAssertFalse(background.exists)
        XCTAssertFalse(app.buttons["savePalette"].exists)
        app.buttons["精選"].tap()
        XCTAssertFalse(background.exists)
        app.buttons["桌布"].tap()
        let toggle = app.switches["showWallpaper"]
        let change = app.buttons["importWallpaperButton"]
        XCTAssertLessThanOrEqual(change.frame.maxY, toggle.frame.minY)
        XCTAssertGreaterThan(toggle.frame.width, app.frame.width * 0.8)
        XCTAssertLessThanOrEqual(toggle.frame.maxY, app.buttons["wallpaperPaletteOption.0"].frame.minY)
        XCTAssertEqual(app.buttons["wallpaperPaletteOption.0"].label, "桌布配色 1")
        let initial = toggle.value as? String
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertNotEqual(toggle.value as? String, initial)
        let colors = app.buttons["panel.colors"]
        let tabFrame = colors.frame
        let previewFrame = control("carrierPreview").frame
        let save = app.buttons["savePalette"]
        app.buttons["自訂"].tap()
        XCTAssertTrue(background.waitForExistence(timeout: 3))
        let anchor = background.frame.minY
        let delete = app.buttons["deletePalette"]
        let close = app.buttons["closePaletteActions"]
        let saved = app.buttons["savedPaletteOption.0"]
        if !save.exists {
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND selected == true", "savedPaletteOption.")).firstMatch.tap()
            delete.tap()
            app.alerts.buttons["刪除"].tap()
        }
        let savedItems = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "savedPaletteOption."))
        let originalCount = savedItems.count
        let name = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "配色名稱")).firstMatch
        for text in ["Ocean", " 2"] {
            if text == "Ocean" {
                XCTAssertLessThan(save.frame.maxY, colors.frame.minY)
                XCTAssertEqual(save.frame.maxX, tabFrame.maxX, accuracy: 4)
                XCTAssertEqual(colors.frame, tabFrame)
                XCTAssertEqual(control("carrierPreview").frame, previewFrame)
                save.tap()
            } else {
                XCTAssertEqual(colors.frame, tabFrame)
                XCTAssertEqual(control("carrierPreview").frame, previewFrame)
                saved.tap()
                XCTAssertFalse(app.buttons["panel.colors"].exists)
                app.buttons["renamePalette"].tap()
            }
            XCTAssertTrue(name.waitForExistence(timeout: 10), app.debugDescription)
            name.typeText(text)
            app.buttons["儲存"].tap()
            XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        }
        launchShowcaseApp()
        perform(.palette(0))
        XCTAssertNotEqual(app.switches["showWallpaper"].value as? String, initial)
        let restored = app.switches["showWallpaper"]
        restored.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(restored.value as? String, initial)
        app.buttons["自訂"].tap()
        XCTAssertEqual(background.frame.minY, anchor, accuracy: 1)
        scrollToHittable(saved)
        XCTAssertEqual(savedItems.count, originalCount + 1)
        XCTAssertEqual(saved.label, "Ocean 2")
        saved.tap()
        XCTAssertTrue(delete.isHittable)
        close.tap()
        XCTAssertTrue(app.buttons["panel.colors"].exists)
        XCTAssertTrue(saved.isSelected)
        saved.tap()
        app.buttons["桌布"].tap()
        XCTAssertTrue(app.buttons["wallpaperPaletteOption.1"].waitForSelection(timeout: 3))
        XCTAssertFalse(delete.exists)
        app.buttons["自訂"].tap()
        XCTAssertFalse(delete.exists)
        saved.tap()
        delete.tap()
        app.alerts.buttons["刪除"].tap()
        XCTAssertTrue(app.buttons["自訂"].isSelected)
        XCTAssertTrue(background.isHittable)
        // Other saved colors may move into slot zero after deletion.
        XCTAssertTrue(delete.waitForNonExistence(timeout: 3))
        XCTAssertEqual(app.buttons["savePalette"].label, "另存配色")
        XCTAssertEqual(savedItems.count, originalCount)
        app.buttons["桌布"].tap()
        XCTAssertTrue(app.buttons["wallpaperPaletteOption.1"].isSelected)
    }

    func testCustomTabPreservesFeaturedColorsAndKeepsPickersOutOfOtherTabs() {
        launchShowcaseApp()
        openColors()
        let tabs = app.buttons["panel.colors"]
        let navigationY = tabs.frame.minY
        app.buttons["精選"].tap()
        let featured = app.buttons["featuredPaletteOption.1"]
        featured.tap()
        XCTAssertTrue(featured.waitForSelection(timeout: 3))
        app.buttons["自訂"].tap()
        assertCoreControlsHittable()
        XCTAssertEqual(tabs.frame.minY, navigationY, accuracy: 1)
        app.buttons["桌布"].tap()
        XCTAssertFalse(control("barColorPicker").exists)
        XCTAssertFalse(app.buttons["resetWallpaperPaletteButton"].exists)
        app.buttons["精選"].tap()
        XCTAssertTrue(featured.isSelected)
        XCTAssertTrue(app.buttons["featuredPaletteOption.0"].exists)
    }

    func testWallpaperPaletteControlsStayInteractiveAcrossStyles() {
        launchShowcaseApp()

        for style in ["貓貓", "顏料", "極簡"] {
            selectDecoration(style)

            for index in [1, 2, 0] {
                perform(.palette(index))
            }

            app.buttons["自訂"].tap()
            assertCoreControlsHittable()
            app.buttons["桌布"].tap()
        }
    }

    func testColorPickersAcceptTapsAfterPaletteSwitching() {
        for identifier in ["backgroundColorPicker", "barColorPicker"] {
            launchShowcaseApp()

            perform(.palette(1))
            perform(.palette(2))
            perform(.palette(0))
            perform(.palette(2))

            app.buttons["自訂"].tap()
            let picker = control(identifier)
            XCTAssertTrue(picker.waitForExistence(timeout: 3), "\(identifier) should exist")
            scrollToHittable(picker)
            XCTAssertTrue(picker.isHittable, "\(identifier) should remain hittable")
            picker.tap()
            XCTAssertTrue(control("paletteColorSheet").waitForExistence(timeout: 5), app.debugDescription)

            app.terminate()
        }
    }

    func testWallpaperPaletteControlsStayAvailableForEveryStyle() {
        launchShowcaseApp()

        openColors()
        let paletteButton = app.buttons["wallpaperPaletteOption.0"]
        XCTAssertTrue(
            paletteButton.waitForExistence(timeout: 3),
            "wallpaper palettes should exist"
        )
        XCTAssertTrue(paletteButton.isEnabled, "wallpaper palettes should be enabled for cat")

        selectDecoration("顏料")
        openColors()
        XCTAssertTrue(paletteButton.isEnabled, "wallpaper palettes should be enabled for paint")

        selectDecoration("極簡")
        openColors()
        XCTAssertTrue(paletteButton.isEnabled, "wallpaper palettes should be enabled for minimal")
    }

    func testWidgetChangesRequireApplyAndCanBeReverted() {
        launchShowcaseApp()
        let apply = app.buttons["applyWidget"]
        XCTAssertFalse(apply.exists)
        selectDecoration("極簡")
        app.buttons["revertWidget"].tap()
        XCTAssertTrue(app.buttons["decorationOption.cat"].isSelected)
        XCTAssertFalse(apply.exists)
        selectDecoration("極簡")
        apply.tap()
        XCTAssertTrue(apply.waitForNonExistence(timeout: 3))
        selectDecoration("貓貓")
        app.buttons["revertWidget"].tap()
        XCTAssertTrue(app.buttons["decorationOption.none"].isSelected)
    }

    func testEnglishCarrierAndWallpaperLabels() {
        launchShowcaseApp(language: "en")
        XCTAssertEqual(app.buttons["decorationOption.cat"].label, "Cat")
        XCTAssertTrue(control("carrierPreview").label.contains("Carrier barcode /AB1"))
        openColors()
        let picker = control("importWallpaperButton")
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        XCTAssertTrue(picker.label.contains("Change wallpaper"))
    }

    func testEmbeddedSlashCannotBecomeAnotherCarrier() {
        launchShowcaseApp()
        app.buttons["panel.carrier"].tap()
        let field = app.textFields["carrierCodeField"]
        XCTAssertTrue(field.isEnabled)
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 7))
        field.typeText("AB/C1234")
        XCTAssertEqual(field.value as? String, "AB/C1234")
        XCTAssertFalse(control("carrierPreview").exists)
    }

    func testCarrierKeyboardDismissalPreservesDraft() {
        launchShowcaseApp()
        app.buttons["panel.carrier"].tap()
        let field = app.textFields["carrierCodeField"]
        let hide = app.buttons["dismissCarrierKeyboard"]
        let preview = control("carrierPreview")
        let before = preview.frame
        field.tap()
        XCTAssertTrue(hide.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["panel.colors"].exists)
        XCTAssertLessThanOrEqual(field.frame.maxY, hide.frame.minY)
        if app.frame.height >= 810 {
            XCTAssertEqual(preview.frame.minY, before.minY, accuracy: 1)
            XCTAssertEqual(preview.frame.height, before.height, accuracy: 1)
        }
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4))
        XCTAssertEqual(field.value as? String, "AB1")
        app.staticTexts["carrierProgress"].tap()
        XCTAssertTrue(hide.waitForNonExistence(timeout: 3))
        field.tap()
        hide.tap()
        XCTAssertTrue(hide.waitForNonExistence(timeout: 3))
        field.tap()
        field.typeText("\n")
        XCTAssertTrue(hide.waitForNonExistence(timeout: 3))
        XCTAssertEqual(field.value as? String, "AB1")
        XCTAssertTrue(app.buttons["panel.style"].waitForExistence(timeout: 3))
        app.buttons["panel.style"].tap()
        XCTAssertFalse(hide.exists)
        app.buttons["panel.carrier"].tap()
        XCTAssertEqual(field.value as? String, "AB1")
    }

    func testSetupRequiresValidCarrierAndPreservesChoicesWhenGoingBack() {
        launchShowcaseApp()
        app.buttons["panel.carrier"].tap()
        let field = app.textFields["carrierCodeField"]
        let help = app.buttons["widgetHelp"]
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 7))
        XCTAssertFalse(control("carrierPreview").exists)
        field.typeText("ABC")
        XCTAssertTrue(app.staticTexts["carrierProgress"].exists)
        XCTAssertFalse(control("carrierPreview").exists)
        field.typeText("1234")
        let preview = control("carrierPreview")
        XCTAssertTrue(preview.exists)
        XCTAssertLessThanOrEqual(preview.frame.maxY, field.frame.minY)
        XCTAssertFalse(app.buttons["panel.colors"].exists)
        XCTAssertLessThanOrEqual(field.frame.maxY, app.buttons["dismissCarrierKeyboard"].frame.minY)
        field.typeText("\n")
        XCTAssertTrue(app.buttons["panel.style"].waitForExistence(timeout: 3))
        XCTAssertFalse(field.exists)

        selectDecoration("極簡")
        openColors()
        perform(.palette(1))
        help.tap()
        XCTAssertTrue(app.staticTexts["加入主畫面"].waitForExistence(timeout: 3))
        app.buttons["closeGuide"].tap()
        XCTAssertTrue(app.buttons["wallpaperPaletteOption.1"].isSelected)
        app.buttons["panel.style"].tap()
        XCTAssertTrue(app.buttons["decorationOption.none"].isSelected)
        app.buttons["panel.carrier"].tap()
        XCTAssertEqual(field.value as? String, "ABC1234")
    }

    func testStyleCardsAreVisibleAndTextToggleKeepsSelectedStyle() {
        launchShowcaseApp()
        for style in ["cat", "wave", "none"] {
            let card = app.buttons["decorationOption.\(style)"]
            XCTAssertTrue(card.exists)
            XCTAssertTrue(card.isHittable)
            XCTAssertGreaterThanOrEqual(card.frame.height, 80)
        }
        selectDecoration("顏料")
        let toggle = app.switches["showsBarcodeValueToggle"]
        let originalValue = toggle.value as? String
        toggle.tap()
        XCTAssertNotEqual(toggle.value as? String, originalValue, "The whole text-display row should toggle")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, originalValue, "Tapping the native switch should toggle exactly once")
        XCTAssertTrue(app.buttons["decorationOption.wave"].isSelected)
        openColors()
        XCTAssertFalse(control("backgroundColorPicker").exists)
        app.buttons["widgetHelp"].tap()
        app.buttons["closeGuide"].tap()
        app.buttons["panel.style"].tap()
        XCTAssertTrue(app.buttons["decorationOption.wave"].exists, "Edit style should return directly to the style choices")
    }

    private func launchShowcaseApp(language: String = "zh-Hant") {
        app?.terminate()
        app = XCUIApplication()
        app.launchArguments = ["--showcase-data", "--ui-test-no-animations", "-AppleLanguages", "(\(language))"]
        app.launchEnvironment["COLORINVO_SHOWCASE_DATA"] = "1"
        app.launch()

        XCTAssertTrue(
            app.buttons["decorationOption.cat"].waitForExistence(timeout: 8),
            "A saved widget should open in Style"
        )
    }

    private func perform(_ operation: ControlOperation) {
        openColors()
        switch operation {
        case .palette:
            let button = app.buttons[operation.identifier]
            XCTAssertTrue(button.waitForExistence(timeout: 3), "\(operation.identifier) should exist")
            scrollToHittable(button)
            XCTAssertTrue(button.isHittable, "\(operation.identifier) should be hittable")
            button.tap()
            XCTAssertTrue(
                button.waitForSelection(timeout: 3),
                "\(operation.identifier) should become selected"
            )
        }
    }

    private func openColors() {
        if !app.buttons["wallpaperPaletteOption.0"].exists {
            app.buttons["panel.colors"].tap()
        }
    }

    private func selectDecoration(_ label: String) {
        if !app.buttons["decorationOption.cat"].exists {
            app.buttons["panel.style"].tap()
        }
        let style = ["貓貓": "cat", "顏料": "wave", "極簡": "none"][label]!
        let button = app.buttons["decorationOption.\(style)"]
        XCTAssertTrue(button.waitForExistence(timeout: 3), "\(label) style card should exist")
        scrollToHittable(button)
        XCTAssertTrue(button.isHittable, "The entire \(label) card should be hittable")
        button.tap()
        XCTAssertTrue(button.waitForSelection(timeout: 3))
    }

    private func assertCoreControlsHittable(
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
        for _ in 0..<4 where !element.isHittable {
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

    func waitForSelection(timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate { element, _ in
            guard let element = element as? XCUIElement else {
                return false
            }

            return element.isSelected
        }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)

        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }
}
