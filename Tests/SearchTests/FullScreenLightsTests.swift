import AppKit
import XCTest
@testable import Search

/// Settings › Window buttons beside the tabs in full screen (idea 1679): off
/// unless turned on, and on, the room for the buttons stays in full screen
/// and Search lays its own there.
@MainActor
final class FullScreenLightsTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testOffByDefaultAndKeepsTheRoomOnlyWhenTurnedOn() {
        let keys = ["sidebar", "window.lightsFullScreen"]
        let saved = keys.map { ($0, Store.settings.object(forKey: $0)) }
        defer { for (key, value) in saved { Store.settings.set(value, forKey: key) } }
        keys.forEach(Store.settings.removeObject(forKey:))

        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }
        XCTAssertFalse(browser.prefs.lightsInFullScreen)
        XCTAssertFalse(browser.lightsAway, "out of full screen the room is there")
        XCTAssertFalse(browser.ownLights)

        browser.fullScreen = true
        XCTAssertTrue(browser.lightsAway, "off, full screen lets the room go, as before")
        XCTAssertFalse(browser.ownLights)
        XCTAssertEqual(SideBar.lights(240, lightsAway: browser.lightsAway, fold: false, prefs: browser.prefs), 0)

        XCTAssertTrue(SettingsIndex.apply("window.lightsFullScreen", true, to: browser.prefs))
        XCTAssertTrue(Preferences().lightsInFullScreen, "kept")
        XCTAssertFalse(browser.lightsAway)
        XCTAssertTrue(browser.ownLights)
        XCTAssertEqual(SideBar.lights(240, lightsAway: browser.lightsAway, fold: false, prefs: browser.prefs),
                       SideBar.lights(240, lightsAway: false, fold: false, prefs: browser.prefs),
                       "the column keeps the room it has in a window")

        browser.fullScreen = false
        XCTAssertFalse(browser.ownLights, "out of full screen the buttons are macOS's again")
    }

    /// Zooming into full screen, macOS's three are still on screen until the
    /// zoom ends (FullScreenTransition puts the mask in last): the room for
    /// them stays, so back, forward and reload don't slide under them.
    func testTheRoomStaysWhileZoomingIn() {
        let keys = ["sidebar", "window.lightsFullScreen"]
        let saved = keys.map { ($0, Store.settings.object(forKey: $0)) }
        defer { for (key, value) in saved { Store.settings.set(value, forKey: key) } }
        keys.forEach(Store.settings.removeObject(forKey:))

        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }
        browser.zoomingIn = true
        browser.fullScreen = true
        XCTAssertFalse(browser.lightsAway, "macOS's buttons are still there")
        XCTAssertEqual(SideBar.lights(240, lightsAway: browser.lightsAway, fold: false, prefs: browser.prefs),
                       SideBar.lights(240, lightsAway: false, fold: false, prefs: browser.prefs))

        XCTAssertTrue(SettingsIndex.apply("window.lightsFullScreen", true, to: browser.prefs))
        XCTAssertFalse(browser.ownLights, "Search's own three wait too: not two rows of them")

        browser.zoomingIn = false
        XCTAssertTrue(browser.ownLights, "once there, Search's own")
        XCTAssertTrue(SettingsIndex.apply("window.lightsFullScreen", false, to: browser.prefs))
        XCTAssertTrue(browser.lightsAway, "once there, the room goes")
    }

    /// Shrinking out of full screen, the room comes back with a slide as
    /// macOS's three fade in: until then it is still away.
    func testTheRoomWaitsWhileZoomingOut() {
        let keys = ["sidebar", "window.lightsFullScreen"]
        let saved = keys.map { ($0, Store.settings.object(forKey: $0)) }
        defer { for (key, value) in saved { Store.settings.set(value, forKey: key) } }
        keys.forEach(Store.settings.removeObject(forKey:))

        let browser = Browser(record: WindowRecord())
        defer { browser.closeAll() }
        browser.zoomingOut = true
        browser.fullScreen = false
        XCTAssertTrue(browser.lightsAway, "the room opens with the slide, not at willExit")
        XCTAssertFalse(browser.ownLights, "out of full screen the buttons are macOS's")
        FullScreenTransition.slideLights(browser) { $0.zoomingOut = false }
        XCTAssertFalse(browser.lightsAway)
    }

    func testFindable() {
        let row = SettingsIndex.item("window.lightsFullScreen")
        XCTAssertEqual(row?.advanced, true)
        XCTAssertEqual(row?.page, .appearance)
        // A line of The column, beside the card in full screen: no row of its
        // own (SettingsIndexTests.testHalfAsLong). That row shows with either layout.
        XCTAssertEqual(row?.within, "window.column")
        XCTAssertTrue(SettingsIndex.find("traffic lights full screen").contains { $0.id == "window.lightsFullScreen" })
    }

    /// The three are AppKit's, minimize off, laid where Lights puts macOS's:
    /// along the strip's middle, or stacked from Lights.stackTop down.
    func testTheRowLaysThemWhereLightsDoes() throws {
        let row = FullScreenLights.Row(vertical: false)
        row.frame = NSRect(x: 0, y: 0, width: 100, height: 40)
        row.layout()
        XCTAssertEqual(row.buttons.count, 3)
        XCTAssertEqual(row.buttons.map(\.isEnabled), [true, false, true])
        let centres = row.buttons.map { CGPoint(x: $0.frame.midX, y: $0.frame.midY) }
        XCTAssertEqual(centres[0].x, Lights.centre.x, accuracy: 1)
        XCTAssertEqual(Set(centres.map { $0.y.rounded() }), [20])
        XCTAssertEqual(centres[1].x - centres[0].x, 20, accuracy: 1, "no window to read the spacing off: 20, as Lights")

        row.vertical = true
        row.layout()
        let stacked = row.buttons.map { CGPoint(x: $0.frame.midX, y: $0.frame.midY) }
        XCTAssertEqual(Set(stacked.map { $0.x.rounded() }), [Lights.centre.x])
        XCTAssertEqual(stacked[0].y, Lights.stackTop, accuracy: 1)
        XCTAssertEqual(stacked[2].y - stacked[0].y, 40, accuracy: 1)
    }
}
