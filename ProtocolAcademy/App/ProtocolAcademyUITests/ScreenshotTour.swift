import XCTest

/// Walks the app and captures a screenshot of every screen.
///
/// This is how the app gets looked at without a Mac: CI runs this on a simulator and
/// uploads the images as a build artifact. It is deliberately tolerant — a missing
/// element skips that shot rather than aborting the tour, so a partial failure still
/// produces pictures of everything that did work.
final class ScreenshotTour: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                                 // xcodebuild does not pass the scheme's StoreKit
                                 // configuration through to the app under test.
                                 "-store-preview"]
        app.launch()
    }

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Taps if the element shows up; reports and moves on if it does not.
    @discardableResult
    private func tapIfPresent(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 8) -> Bool {
        guard element.waitForExistence(timeout: timeout) else {
            XCTContext.runActivity(named: "skipped: \(what) not found") { _ in }
            return false
        }
        element.tap()
        return true
    }

    func testTourEveryScreen() {
        // 1. Today — the launch screen, with its suggestion card and stat strip.
        XCTAssertTrue(app.navigationBars["Today"].waitForExistence(timeout: 20), "app did not launch")
        snap("01-Today")

        // 2. Library, protocol list.
        if tapIfPresent(app.tabBars.buttons["Library"], "Library tab") {
            _ = app.navigationBars["Library"].waitForExistence(timeout: 8)
            snap("02-Library-Protocols")

            // 3. Glossary — the cross-cutting concepts.
            if tapIfPresent(app.buttons["Glossary"], "Glossary segment", timeout: 5) {
                snap("03-Library-Glossary")
                tapIfPresent(app.buttons["Protocols"], "Protocols segment", timeout: 5)
            }

            // 4. A protocol detail page. TLS 1.3 is free, so it always opens.
            let card = app.buttons
                .containing(NSPredicate(format: "label CONTAINS[c] %@", "TLS 1.3"))
                .firstMatch
            if tapIfPresent(card, "TLS 1.3 card") {
                _ = app.staticTexts["Overview"].waitForExistence(timeout: 8)
                snap("04-Protocol-Detail")

                // Scroll to the sections that only exist in this version.
                app.swipeUp()
                app.swipeUp()
                snap("05-Protocol-Misconception")
                app.swipeUp()
                app.swipeUp()
                snap("06-Protocol-ThreatModel")

                // 5. Training: a lesson, then the quiz.
                app.swipeDown(); app.swipeDown(); app.swipeDown(); app.swipeDown()
                if tapIfPresent(app.buttons.containing(
                    NSPredicate(format: "label CONTAINS[c] %@", "training")
                ).firstMatch, "Start training") {
                    snap("07-Training-Lesson")

                    if tapIfPresent(app.buttons["Next lesson"], "Next lesson", timeout: 5) {
                        snap("08-Training-Lesson-2")
                    }
                    tapIfPresent(app.buttons["Close"], "Close training", timeout: 5)
                }

                // Back to the list.
                tapIfPresent(app.navigationBars.buttons.element(boundBy: 0), "back", timeout: 5)
            }
        }

        // 6. Tracks.
        if tapIfPresent(app.tabBars.buttons["Tracks"], "Tracks tab") {
            _ = app.navigationBars["Tracks"].waitForExistence(timeout: 8)
            snap("09-Tracks")

            let firstTrack = app.scrollViews.buttons.element(boundBy: 0)
            if tapIfPresent(firstTrack, "first track", timeout: 5) {
                snap("10-Track-Detail")
                tapIfPresent(app.navigationBars.buttons.element(boundBy: 0), "back", timeout: 5)
            }
        }

        // 7. Settings.
        if tapIfPresent(app.tabBars.buttons["Settings"], "Settings tab") {
            _ = app.navigationBars["Settings"].waitForExistence(timeout: 8)
            snap("11-Settings")

            // 8. The paywall — the screen App Review looks hardest at.
            if tapIfPresent(app.buttons["View upgrade options"], "upgrade button", timeout: 5) {
                _ = app.navigationBars["Upgrade"].waitForExistence(timeout: 8)
                snap("12-Paywall")
                app.swipeUp()
                snap("13-Paywall-Restore-And-Legal")
            }
        }
    }
}
