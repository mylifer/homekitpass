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
            for _ in 0..<3 where !target.waitForExistence(timeout: 5) { app.swipeUp() }
            XCTAssertTrue(target.exists, label)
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

    // Every kind of link on the home screen opens the right place and comes back.
    @MainActor
    func testHome() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-skipLaunchSplash", "YES", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
        func keep(_ name: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
        func open(_ label: String, title: String) {
            let target = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
            for _ in 0..<3 where !target.waitForExistence(timeout: 5) { app.swipeUp() }
            for _ in 0..<3 where !target.isHittable { app.swipeUp() }
            target.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8), title)
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["HomePass"].waitForExistence(timeout: 8))
        }
        XCTAssertTrue(app.navigationBars["HomePass"].waitForExistence(timeout: 30))
        keep("ana-sayfa")
        open("Kodu eksik", title: "Kodu eksik")
        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("19584")
        XCTAssertTrue(app.staticTexts["Ön kapı kilidi"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["Perde"].exists)
        keep("arama")
        app.terminate()
        app.launch()
        open("Yatak Odası", title: "Yatak Odası")
        app.swipeUp()
        keep("ana-sayfa-alt")
        open("Seri numarası eksik", title: "Seri numarası eksik")
        app.swipeUp()
        keep("ana-sayfa-son")
    }
}
