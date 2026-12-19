import XCTest

/// The mood check-in, driven through the app the way a person would use it.
/// Part of the SmartCap project: run with the SmartCap scheme's tests.
final class MoodCheckInUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Home with the sample person set up, and the check-in open over it.
    @MainActor
    private func launchCheckIn(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-clearMood", "YES", "-homeState", "usedUpcoming", "-tier", "0", "-checkIn", "YES"] + extra
        app.launch()
        XCTAssertTrue(app.buttons["checkin.save"].waitForExistence(timeout: 15))
        return app
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testMoodIsRequiredThenTheCheckInSaves() {
        let app = launchCheckIn()
        let save = app.buttons["checkin.save"]
        capture("01-check-in-initial")

        // Save with no mood: the mood card shakes and nothing is saved.
        save.tap()
        XCTAssertFalse(app.staticTexts["Mood logged"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Mood"].exists)
        capture("02-mood-required")

        // The middle of the five mood tiles is "Okay".
        let okay = app.buttons["Okay"]
        XCTAssertTrue(okay.waitForExistence(timeout: 3))
        okay.tap()
        XCTAssertTrue(okay.isSelected)

        // Tapping a symptom picks it at mild and shows its slider; tapping
        // again takes it off.
        let nausea = app.buttons["Nausea"]
        XCTAssertTrue(nausea.waitForExistence(timeout: 3))
        nausea.tap()
        XCTAssertEqual(nausea.value as? String, "Mild")
        let level = app.descendants(matching: .any)["Nausea, how strong"]
        XCTAssertTrue(level.waitForExistence(timeout: 3))
        nausea.tap()
        XCTAssertEqual(nausea.value as? String, "Not noticed")
        capture("03-one-screen")

        // Saving an okay day ends on "Mood logged" and goes back to Home.
        save.tap()
        XCTAssertTrue(app.staticTexts["Mood logged"].waitForExistence(timeout: 5))
        capture("04-saved")
        app.buttons["support.close"].tap()
        XCTAssertTrue(app.buttons["home.checkin"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testTakingTheDoseOnHomeOffersTheCheckIn() {
        let app = XCUIApplication()
        app.launchArguments = ["-clearMood", "YES", "-homeState", "usedTakenMood"]
        app.launch()

        // Taken: the bottle's picture opens the confirmation.
        let bottle = app.buttons["dose.card"]
        XCTAssertTrue(bottle.waitForExistence(timeout: 15))
        bottle.tap()

        // Confirmation offers the check-in; it never opens by itself.
        XCTAssertTrue(app.buttons["confirmation.checkin"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["checkin.save"].waitForExistence(timeout: 3))
        app.buttons["pushed.back"].tap()

        // Home's tile offers it too.
        let tile = app.buttons["home.checkin"]
        XCTAssertTrue(tile.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["checkin.save"].waitForExistence(timeout: 4))
        tile.tap()
        XCTAssertTrue(app.buttons["checkin.save"].waitForExistence(timeout: 8))
        app.buttons["checkin.close"].tap()
        XCTAssertTrue(tile.waitForExistence(timeout: 8))
    }

    @MainActor
    func testAccessibilityTextKeepsContinueReachable() {
        let app = launchCheckIn(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.buttons["checkin.save"].isHittable)
        capture("06-accessibility-text")
        app.buttons["checkin.close"].tap()
    }
}
