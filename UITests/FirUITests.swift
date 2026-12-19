import XCTest

nonisolated final class FirUITests: XCTestCase {
    @MainActor
    func testWhiteLightPreview() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-lightString", "", "-isOnboarded", "YES"]
        app.launch()
        let white = app.scrollViews.buttons["White Light"]
        XCTAssertTrue(app.buttons["shuffleButton"].waitForExistence(timeout: 10))
        app.scrollViews.buttons["Candlelit Pine"].tap()
        app.scrollViews.firstMatch.swipeUp()
        XCTAssertTrue(white.isHittable)
        white.press(forDuration: 1)
        let preview = app.navigationBars["White Light"]
        guard preview.waitForExistence(timeout: 5) else { return XCTFail("No preview") }
        XCTAssertTrue(app.staticTexts["Colors"].exists)
        let note = app.staticTexts["Colors are fixed for this scene."]
        XCTAssertTrue(note.exists)
        capture("White Light")
        let send = app.buttons["Send to Tree"]
        guard send.exists else { return XCTFail("Missing Send to Tree") }
        send.tap()
        guard preview.isHittable else { return XCTFail("Send dismissed the preview") }
        let onTree = app.buttons["On Tree"]
        XCTAssertTrue(onTree.waitForExistence(timeout: 5))
        XCTAssertFalse(onTree.isEnabled)
        capture("White Light On Tree")
        app.buttons["Close"].tap()
        XCTAssertTrue(white.waitForExistence(timeout: 5))
        XCTAssertTrue(white.isSelected)
    }

    @MainActor
    func testTwoColorScene() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-lightString", "", "-isOnboarded", "YES"]
        app.launch()
        let candyCane = app.scrollViews.buttons["Candy Cane B"]
        XCTAssertTrue(candyCane.waitForExistence(timeout: 10))
        candyCane.press(forDuration: 1)
        XCTAssertTrue(app.buttons["Candy Cane"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Classic"].exists)
        XCTAssertTrue(app.buttons["Up Right"].exists)
        capture("Two Colors")
        if app.buttons["Send to Tree"].exists {
            app.buttons["Send to Tree"].tap()
        }
        XCTAssertTrue(app.buttons["On Tree"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["On Tree"].isEnabled)
        let nextPalette = app.buttons["Holly"].isSelected ? "Candy Cane" : "Holly"
        app.buttons[nextPalette].tap()
        let send = app.buttons["Send to Tree"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        send.tap()
        XCTAssertTrue(app.buttons["On Tree"].waitForExistence(timeout: 5))
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Undo"].isEnabled)
        app.buttons["Undo"].tap()
        XCTAssertTrue(app.buttons["Send to Tree"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testPlayAndCompose() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-lightString", "", "-isOnboarded", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["shuffleButton"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Pair Lights"].isHittable)
        XCTAssertFalse(app.buttons["statusMenu"].exists)
        capture("Home")
        let beforeShuffle = app.buttons["nowPlaying"].label
        app.buttons["shuffleButton"].tap()
        XCTAssertNotEqual(app.buttons["nowPlaying"].label, beforeShuffle)
        let brightness = app.sliders["Brightness"]
        brightness.adjust(toNormalizedSliderPosition: 0.5)
        let mid = brightness.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let off = brightness.coordinate(withNormalizedOffset: CGVector(dx: -0.1, dy: 0.5))
        mid.press(forDuration: 0.1, thenDragTo: off)
        XCTAssertEqual(app.buttons["nowPlaying"].label, "Off")
        let candyCane = app.scrollViews.buttons["Candy Cane B"]
        candyCane.tap()
        XCTAssertTrue(candyCane.isSelected)
        app.buttons["libraryButton"].tap()
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["All"].exists)
        capture("Library")
        let newScene = app.buttons["newSceneButton"]
        XCTAssertTrue(newScene.isHittable)
        newScene.tap()
        XCTAssertTrue(app.navigationBars["New Scene"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Up Right"].exists)
        capture("Editor")
        cancelPreview(in: app)
        XCTAssertTrue(candyCane.waitForExistence(timeout: 5))
        XCTAssertTrue(candyCane.isSelected)
        saveScene(in: app)
    }

    @MainActor
    private func cancelPreview(in app: XCUIApplication) {
        let send = app.buttons["Send to Tree"]
        guard send.exists else { return XCTFail("Missing Send to Tree") }
        send.tap()
        let onTree = app.buttons["On Tree"]
        XCTAssertTrue(onTree.waitForExistence(timeout: 5))
        XCTAssertFalse(onTree.isEnabled)
        app.navigationBars["New Scene"].buttons["Close"].tap()
        XCTAssertTrue(app.buttons["newSceneButton"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
    }

    @MainActor
    private func saveScene(in app: XCUIApplication) {
        let newScene = app.buttons["newSceneButton"]
        app.buttons["libraryButton"].tap()
        XCTAssertTrue(newScene.waitForExistence(timeout: 5))
        newScene.tap()
        XCTAssertTrue(app.buttons["Send to Tree"].waitForExistence(timeout: 5))
        app.buttons["Save"].tap()
        XCTAssertTrue(newScene.waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        let playing = app.buttons["nowPlaying"]
        XCTAssertTrue(playing.waitForExistence(timeout: 5))
        XCTAssertEqual(playing.label, "New Scene")
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
