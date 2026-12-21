import XCTest

/// Captures App Store / verification screenshots from inside the UI-test
/// runner, where the right window is guaranteed and no Screen Recording grant
/// for the terminal is needed. Run via scripts/ui-screenshots.sh, which
/// exports the attachments from the .xcresult (the runner is sandboxed and
/// cannot write files itself).
///
/// Fixtures cross over through a fixed-path JSON file because `xcodebuild
/// test` does not pass the shell environment into this process:
///   /tmp/<bundle-id>-uitest-config.json  →  {"fixture": "/path"}
final class ScreenshotTests: XCTestCase {
    static var config: [String: Any] {
        let id = Bundle(for: ScreenshotTests.self).bundleIdentifier?.replacingOccurrences(of: "UITests", with: "") ?? "app"
        let url = URL(fileURLWithPath: "/tmp/\(id)-uitest-config.json")
        guard let data = try? Data(contentsOf: url), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return obj
    }

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    private func launch(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = args
        if let fixture = Self.config["fixture"] as? String { app.launchArguments += ["-fixture", fixture] }
        app.launch()
        return app
    }

    /// Attach a screenshot of just the app (macOS: its front window; iOS: the screen).
    private func shoot(_ app: XCUIApplication, _ name: String) {
        #if os(macOS)
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5), "no window for \(name)")
        // Raise it: an occluded window screenshots stale content.
        if !window.isHittable { window.click() }
        let shot = window.screenshot()          // window only — never XCUIScreen.main (whole desktop)
        #else
        let shot = app.screenshot()
        #endif
        let a = XCTAttachment(screenshot: shot)
        a.name = name
        a.lifetime = .keepAlways                 // otherwise it is dropped from the .xcresult on success
        add(a)
    }

    func testScreenshots() throws {
        let app = launch(["-word", "livid"])
        XCTAssertTrue(app.descendants(matching: .any)["root"].waitForExistence(timeout: 10))
        sleep(1)                                 // animations settle
        shoot(app, "01-main")


        let widgets = launch(["-uiPreview", "widgets", "-word", "livid"])
        XCTAssertTrue(widgets.descendants(matching: .any)["root"].waitForExistence(timeout: 10))
        shoot(widgets, "02-widgets")
    }

    /// Adds the real widget to the Home Screen through SpringBoard, the only way to see the extension itself run.
    func testAddWidgetToHomeScreen() throws {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        _ = launch([])                           // the widget gallery lists an app only once it has run
        sleep(8)
        for _ in 1...3 { XCUIDevice.shared.press(.home); sleep(1) }   // leave the app, any edit mode, then go to page one
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 2)
        shoot(springboard, "10-jiggle")
        let edit = springboard.buttons["Edit"]
        if edit.waitForExistence(timeout: 3) { edit.tap() }
        let add = springboard.buttons["Add Widget"]
        if add.waitForExistence(timeout: 3) { add.tap() }
        shoot(springboard, "11-gallery")
        let search = springboard.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Vocab")
        shoot(springboard, "12-search")
        springboard.staticTexts["Vocab"].firstMatch.tap()
        sleep(2)
        shoot(springboard, "13-sizes")
        springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        sleep(3)
        XCUIDevice.shared.press(.home)
        sleep(2)
        shoot(springboard, "14-home")
    }

    /// The first Home Screen page as it stands, once widgets have had time to load.
    func testHomeScreen() throws {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        XCUIDevice.shared.press(.home)
        sleep(15)
        shoot(springboard, "20-home")
    }
}
