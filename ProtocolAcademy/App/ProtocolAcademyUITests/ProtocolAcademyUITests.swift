import XCTest

/// Launch smoke tests.
///
/// The domain logic is covered far more thoroughly by the Swift Testing suites in
/// `Core/Tests`, which run anywhere including Linux CI. This target exists for the
/// things only a running app can show: that it launches, that the tabs are wired up,
/// and that a free user can reach real content without paying.
final class ProtocolAcademyUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                                 // xcodebuild does not pass the scheme's StoreKit
                                 // configuration through to the app under test.
                                 "-store-preview"]
        app.launch()
        return app
    }

    func testLaunchesOnToday() {
        let app = launch()
        XCTAssertTrue(app.navigationBars["Today"].waitForExistence(timeout: 10))
    }

    func testAllTabsAreReachable() {
        let app = launch()
        for tab in ["Today", "Library", "Tracks", "Settings"] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(
                app.navigationBars[tab].waitForExistence(timeout: 5),
                "\(tab) tab did not open"
            )
        }
    }

    func testFreeUserCanOpenAProtocolWithoutPaying() {
        let app = launch()
        app.tabBars.buttons["Library"].tap()

        // TLS 1.3 is free, so it must be reachable with no entitlement at all.
        let card = app.buttons.containing(NSPredicate(format: "label CONTAINS[c] %@", "TLS 1.3")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()

        XCTAssertTrue(app.staticTexts["Overview"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["How it works"].exists)
    }

    func testGlossaryIsBrowsable() {
        let app = launch()
        app.tabBars.buttons["Library"].tap()
        app.buttons["Glossary"].tap()
        XCTAssertTrue(app.staticTexts["Forward secrecy"].waitForExistence(timeout: 5))
    }

    func testPaywallShowsRestoreAndLegalLinks() {
        let app = launch()
        app.tabBars.buttons["Settings"].tap()
        app.buttons["View upgrade options"].tap()

        // All three are App Review requirements for selling non-consumables.
        XCTAssertTrue(app.buttons["Restore Purchases"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Terms of Use"].exists)
        XCTAssertTrue(app.buttons["Privacy Policy"].exists)
    }
}
