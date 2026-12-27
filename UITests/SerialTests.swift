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
        // A stalled simulator can deliver the tap on save before the last letters.
        wait(for: [expectation(for: NSPredicate(format: "value == 'TEST1234'"), evaluatedWith: field)], timeout: 30)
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
            XCTAssertTrue(app.navigationBars["Pinhane"].waitForExistence(timeout: 8))
        }
        XCTAssertTrue(app.navigationBars["Pinhane"].waitForExistence(timeout: 30))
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

    @MainActor
    private func start(_ extra: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-skipLaunchSplash", "YES", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func keep(_ name: String, _ app: XCUIApplication) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    // Copying from a row must not open it; the rest of the row still must.
    @MainActor
    func testCopy() {
        let app = start()
        let salon = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Salon'")).firstMatch
        for _ in 0..<3 where !salon.waitForExistence(timeout: 8) || !salon.isHittable { app.swipeUp() }
        salon.tap()
        let copy = app.buttons["Işık şeridi kodunu kopyala"]
        XCTAssertTrue(copy.waitForExistence(timeout: 10))
        keep("oda", app)
        copy.tap()
        XCTAssertTrue(app.buttons["Kopyalandı"].firstMatch.waitForExistence(timeout: 6))
        XCTAssertTrue(app.navigationBars["Salon"].exists)
        app.staticTexts["Işık şeridi"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Kopyala"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["482-16-305"].firstMatch.exists)
        keep("detay", app)
        app.buttons["Kopyala"].tap()
        XCTAssertTrue(app.buttons["Kopyalandı"].firstMatch.waitForExistence(timeout: 6))
        app.buttons["QR kodu"].tap()
        XCTAssertTrue(app.buttons["Bitti"].waitForExistence(timeout: 8))
        app.buttons["Bitti"].tap()
        app.swipeUp()
        keep("detay-alt", app)
    }

    @MainActor
    func testDevices() {
        let app = start(["-previewTab", "1"])
        XCTAssertTrue(app.navigationBars["Cihazlar"].waitForExistence(timeout: 30))
        let copy = app.buttons["Hareket sensörü kodunu kopyala"]
        XCTAssertTrue(copy.waitForExistence(timeout: 10))
        copy.tap()
        XCTAssertTrue(app.buttons["Kopyalandı"].firstMatch.waitForExistence(timeout: 6))
        XCTAssertTrue(app.navigationBars["Cihazlar"].exists)
        keep("cihazlar", app)
        app.buttons["Görünüm ve filtre"].tap()
        XCTAssertTrue(app.buttons["Kodu eksik"].waitForExistence(timeout: 5))
        keep("filtre", app)
        app.buttons["Kodu eksik"].tap()
        XCTAssertTrue(app.buttons["Tümünü göster"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Hareket sensörü"].exists)
        keep("filtreli", app)
        app.buttons["Tümünü göster"].tap()
        app.buttons["Görünüm ve filtre"].tap()
        app.buttons["Kartlar"].tap()
        XCTAssertTrue(app.buttons["Hareket sensörü kodunu kopyala"].waitForExistence(timeout: 5))
        keep("kartlar", app)
        app.staticTexts["Kapı zili"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Kod ekle"].waitForExistence(timeout: 8))
        keep("detay-kodsuz", app)
    }

    // What a tapped reminder does, starting on another tab and with codes hidden.
    @MainActor
    func testReminder() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let app = start(["-tapReminder", "Perde", "-previewTab", "3", "-maskPIN", "YES"])
        XCTAssertTrue(app.staticTexts["Perde"].firstMatch.waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["Kodu göster"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["907-31-564"].exists)
        keep("gizli-kod", app)
        app.buttons["Kodu göster"].tap()
        XCTAssertTrue(app.staticTexts["907-31-564"].firstMatch.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Pinhane"].waitForExistence(timeout: 8))
    }

    // A backup needs no password unless one is asked for.
    @MainActor
    func testBackup() {
        let app = start(["-previewTab", "3"])
        let automatic = app.buttons["Otomatik yedek"]
        for _ in 0..<4 where !automatic.waitForExistence(timeout: 5) || !automatic.isHittable { app.swipeUp() }
        keep("ayarlar-yedek", app)
        automatic.tap()
        let choose = app.buttons["Klasör seç ve etkinleştir"]
        XCTAssertTrue(choose.waitForExistence(timeout: 8))
        XCTAssertTrue(choose.isEnabled)
        keep("otomatik-yedek", app)
        app.switches["Parola ile koru"].switches.firstMatch.tap()
        XCTAssertTrue(app.secureTextFields["Parola tekrarı"].waitForExistence(timeout: 5))
        XCTAssertFalse(choose.isEnabled)
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Yedek oluştur"].tap()
        // The system's save sheet, straight away.
        XCTAssertTrue(app.navigationBars["FullDocumentManagerViewControllerNavigationBar"].waitForExistence(timeout: 20)
                      || app.buttons["Kaydet"].exists || app.buttons["Taşı"].exists || app.buttons["Save"].exists)
        keep("kaydet", app)
    }

    // A copied picture replaces the symbol on the device page and in the list.
    @MainActor
    func testPicture() {
        for dark in [false, true] {
            let app = start(["-longNames", "YES", "-previewDark", dark ? "YES" : "NO"])
            let look = dark ? "karanlik" : "aydinlik"
            let all = app.buttons["Tümü, 2 kayıt"]
            XCTAssertTrue(all.waitForExistence(timeout: 30))
            all.tap()
            app.staticTexts["KLIPPBOK water leak sensor"].firstMatch.tap()
            XCTAssertTrue(app.buttons["Görsel bul"].waitForExistence(timeout: 8))
            sleep(1)
            keep("gorselsiz-\(look)", app)
            app.buttons["Görsel bul"].tap()
            let field = app.textFields["Marka ve model"]
            XCTAssertTrue(field.waitForExistence(timeout: 8))
            XCTAssertEqual(field.value as? String, "IKEA KLIPPBOK water leak sensor E2493")
            XCTAssertFalse(app.buttons["Kaydet"].isEnabled)
            sleep(1)
            keep("gorsel-bul-\(look)", app)
            let paste = app.buttons.matching(NSPredicate(format: "label IN {'Yapıştır', 'Paste'}")).firstMatch
            XCTAssertTrue(paste.waitForExistence(timeout: 8))
            paste.tap()
            XCTAssertTrue(app.switches["Arka planı sil"].waitForExistence(timeout: 20))
            sleep(1)
            keep("gorsel-secildi-\(look)", app)
            app.buttons["Kaydet"].tap()
            XCTAssertTrue(app.buttons["Kopyala"].waitForExistence(timeout: 8))
            XCTAssertFalse(app.buttons["Görsel bul"].exists)
            sleep(1)
            keep("gorselli-\(look)", app)
            app.navigationBars.buttons.firstMatch.tap()
            sleep(2)
            keep("gorselli-liste-\(look)", app)
            app.terminate()
        }
    }

    // Real product names, one of them saved before its type was known.
    @MainActor
    func testCards() {
        for dark in [false, true] {
            let app = start(["-longNames", "YES", "-previewDark", dark ? "YES" : "NO"])
            let all = app.buttons["Tümü, 2 kayıt"]
            XCTAssertTrue(all.waitForExistence(timeout: 30))
            all.tap()
            let qr = app.buttons["KLIPPBOK water leak sensor QR kodu"]
            XCTAssertTrue(qr.waitForExistence(timeout: 10))
            sleep(2)
            keep(dark ? "kart-karanlik" : "kart-aydinlik", app)
            qr.tap()
            XCTAssertTrue(app.buttons["Bitti"].waitForExistence(timeout: 8))
            sleep(1)
            keep(dark ? "qr-karanlik" : "qr-aydinlik", app)
            app.buttons["Bitti"].tap()
            for (name, code) in [("KLIPPBOK", "1234-567-8901"), ("Tapo", "123-45-678")] {
                let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT label ENDSWITH 'QR kodu' AND NOT label ENDSWITH 'kopyala'", name)).firstMatch
                XCTAssertTrue(card.waitForExistence(timeout: 8))
                card.tap()
                XCTAssertTrue(app.buttons["Kopyala"].waitForExistence(timeout: 8))
                XCTAssertTrue(app.staticTexts[code].firstMatch.exists)
                sleep(1)
                keep("etiket-\(name)-\(dark ? "karanlik" : "aydinlik")", app)
                app.navigationBars.buttons.firstMatch.tap()
            }
            app.terminate()
        }
    }
}
