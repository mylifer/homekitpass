import XCTest

final class SerialTests: XCTestCase {
    @MainActor
    func testMissingSerial() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-serialFixture", "YES", "-skipLaunchSplash", "YES", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
        func tap(_ label: String) {
            let target = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
            XCTAssertTrue(target.waitForExistence(timeout: 12), label)
            for _ in 0..<3 where !target.isHittable { app.swipeUp() }
            target.tap()
        }
        tap("Seri numarası eksik")
        tap("Eksik lamba")

        let field = app.textFields["Seri numarası"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        sleep(12)
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertEqual(app.alerts.count, 0)
        for _ in 0..<3 where !field.isHittable { app.swipeUp() }
        field.tap()
        field.typeText("TEST1234")
        app.buttons["Kaydet"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Kayıt yok"].firstMatch.waitForExistence(timeout: 8))
        app.navigationBars.buttons.firstMatch.tap()
        app.tabBars.buttons["Cihazlar"].tap()
        tap("Eksik lamba")
        XCTAssertTrue(app.staticTexts["TEST1234"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(app.state, .runningForeground)
    }
}
