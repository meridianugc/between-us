import XCTest

/// Taps through the app as the first person. Needs a running server and a couple whose partner has joined.
/// Pass TEST_RUNNER_BETWEENUS_URL and TEST_RUNNER_BETWEENUS_TOKEN to xcodebuild.
final class FlowTests: XCTestCase {
    func testWriteCheckAndShare() throws {
        let env = ProcessInfo.processInfo.environment
        let app = XCUIApplication()
        app.launchEnvironment = ["BETWEENUS_URL": env["BETWEENUS_URL"] ?? "", "BETWEENUS_TOKEN": env["BETWEENUS_TOKEN"] ?? ""]
        continueAfterFailure = false
        app.launch()

        XCTAssertTrue(app.buttons["Write about something"].waitForExistence(timeout: 20))
        shot("1-home")
        app.buttons["Write about something"].tap()
        type("Saturday dinner", into: "What should you both call it?", app)
        type("I got home late because work ran over and Sam barely said a word at dinner. I felt shut out. I was trying to clear the weekend for us.", into: "What happened, for you?", app)
        shot("2-write")
        app.swipeUp()
        app.buttons["See my card"].tap()

        let share = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'That’s me'")).firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 120))
        shot("3-card")
        while !share.isHittable { app.swipeUp() }
        share.tap()
        XCTAssertTrue(app.staticTexts["Your side is in"].waitForExistence(timeout: 20))
        shot("4-waiting")
        XCTAssertTrue(app.staticTexts["What Sam meant"].waitForExistence(timeout: 240), "The partner's side has to be shared while this waits")
        shot("5-reading")
        let understood = app.buttons["I feel understood"]
        for _ in 0..<8 where !understood.isHittable { app.swipeUp() }
        shot("6-reading-end")
        understood.tap()
        XCTAssertTrue(app.staticTexts["You feel understood. Sam can see that."].waitForExistence(timeout: 20))
    }

    private func type(_ text: String, into label: String, _ app: XCUIApplication) {
        let field = app.descendants(matching: .any).matching(identifier: label).matching(NSPredicate(format: "elementType IN {49, 52}")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(text)
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
