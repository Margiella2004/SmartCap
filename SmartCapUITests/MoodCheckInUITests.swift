import XCTest

/// The mood check-in, driven through the app the way a person would use it.
/// Part of the SmartCap project: run with the SmartCap scheme's tests.
final class MoodCheckInUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Opens the check-in from the prototype controls.
    @MainActor
    private func openFromControls(_ app: XCUIApplication) {
        app.launch()
        let controls = app.buttons["Open state controller"]
        XCTAssertTrue(controls.waitForExistence(timeout: 10))
        controls.tap()
        let open = app.buttons["Open check-in"]
        // The check-in sits below the General section, so it may need a scroll.
        for _ in 0..<4 where !(open.waitForExistence(timeout: 2) && open.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        open.tap()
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
    func testValidationSelectionsAndSaveOnCompactPhone() {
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

        // Saving stores the mood and closes the check-in.
        save.tap()
        XCTAssertTrue(app.buttons["Open check-in"].waitForExistence(timeout: 5))
        XCTAssertFalse(save.exists)
    }

    @MainActor
    func testTakingTheDoseOnHomeOffersTheCheckIn() {
        let app = XCUIApplication()
        app.launchArguments = ["-jumpTo", "home", "-dosePhase", "aboutToTake", "-doseProximity", "near"]
        app.launch()

        let tookIt = app.buttons["I took it"]
        XCTAssertTrue(tookIt.waitForExistence(timeout: 10))
        tookIt.tap()

        let feeling = app.buttons["How are you feeling?"]
        XCTAssertTrue(feeling.waitForExistence(timeout: 10))
        feeling.tap()
        XCTAssertTrue(app.buttons["checkin.save"].waitForExistence(timeout: 5))
        app.buttons["checkin.close"].tap()

        // Home still offers it after closing without saving.
        XCTAssertTrue(feeling.waitForExistence(timeout: 5))

        // Undo lives in the full dose sheet, which opens from the Home card.
        app.buttons["dose.card"].tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        undo.tap()
        XCTAssertTrue(tookIt.waitForExistence(timeout: 5))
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
