import XCTest

final class MoodCheckInUITests: XCTestCase {
    @MainActor
    private func openFromControls(_ app: XCUIApplication) {
        app.launch()
        let controls = app.buttons["Open state controller"]
        XCTAssertTrue(controls.waitForExistence(timeout: 10))
        controls.tap()
        app.buttons["Open check-in"].tap()
        XCTAssertTrue(app.buttons["checkin.save"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testValidationSelectionsAndCloseOnCompactPhone() {
        let app = XCUIApplication()
        openFromControls(app)
        let save = app.buttons["checkin.save"]
        XCTAssertTrue(save.isEnabled)
        XCTAssertTrue(save.isHittable)
        XCTAssertTrue(app.buttons["checkin.lowEnergy.none"].isSelected)
        XCTAssertTrue(app.buttons["checkin.lossOfInterest.none"].isSelected)
        XCTAssertTrue(app.buttons["checkin.difficultyConcentrating.none"].isSelected)
        capture("01-check-in-initial")

        save.tap()
        XCTAssertTrue(app.staticTexts["Pick how you're feeling first"].waitForExistence(timeout: 3))
        capture("02-mood-required")
        app.buttons["checkin.mood.3"].tap()
        XCTAssertFalse(app.staticTexts["Pick how you're feeling first"].exists)
        XCTAssertTrue(app.buttons["checkin.mood.3"].isSelected)
        app.buttons["checkin.lowEnergy.mild"].tap()
        app.buttons["checkin.lowEnergy.strong"].tap()
        XCTAssertTrue(app.buttons["checkin.lowEnergy.strong"].isSelected)
        XCTAssertFalse(app.buttons["checkin.lowEnergy.mild"].isSelected)
        capture("03-selected-answers")
        save.tap()
        XCTAssertTrue(app.alerts["Check-in preview"].waitForExistence(timeout: 3))
        app.alerts.buttons["Okay"].tap()
        app.buttons["checkin.close"].tap()
        XCTAssertTrue(app.buttons["Open check-in"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testDoseConfirmationOpensCheckInAndHomeCanReopenIt() {
        let app = XCUIApplication()
        app.launch()
        let controls = app.buttons["Open state controller"]
        XCTAssertTrue(controls.waitForExistence(timeout: 10))
        controls.tap()
        app.buttons["Ready to take · paired cap"].tap()
        let bottle = app.descendants(matching: .any)["home.bottle"].firstMatch
        XCTAssertTrue(bottle.waitForExistence(timeout: 5))
        bottle.press(forDuration: 0.8)
        let tookIt = app.buttons["I took it"]
        XCTAssertTrue(tookIt.waitForExistence(timeout: 10))
        tookIt.tap()
        XCTAssertTrue(app.buttons["checkin.save"].waitForExistence(timeout: 5))
        app.buttons["checkin.close"].tap()
        let reopen = app.buttons["Check in with your mood"]
        XCTAssertTrue(reopen.waitForExistence(timeout: 5))
        reopen.tap()
        XCTAssertTrue(app.buttons["checkin.save"].waitForExistence(timeout: 5))
        app.buttons["checkin.close"].tap()
    }

    @MainActor
    func testAccessibilityTextKeepsSaveReachable() {
        let app = XCUIApplication()
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        openFromControls(app)
        XCTAssertTrue(app.buttons["checkin.save"].isHittable)
        capture("04-accessibility-text")
        app.buttons["checkin.close"].tap()
    }
}
