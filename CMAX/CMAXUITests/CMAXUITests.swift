import XCTest

final class CMAXUITests: XCTestCase {
    func testNavigationAndSettings() {
        let app = XCUIApplication()
        app.launch()
        for section in ["Radar", "Forecast", "Nowcast", "Overview"] {
            let button = app.buttons[section]
            XCTAssertTrue(button.waitForExistence(timeout: 10))
            button.tap()
        }
        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.switches["Automatic location"].exists)
        app.buttons["Done"].tap()
    }

    func testLocationPicker() {
        let app = XCUIApplication()
        app.launch()
        let location = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Change location")).firstMatch
        XCTAssertTrue(location.waitForExistence(timeout: 10))
        location.tap()
        XCTAssertTrue(app.navigationBars["Locations"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Use current location"].exists)
        XCTAssertTrue(app.searchFields.firstMatch.exists)
        app.buttons["Done"].tap()
    }
}

