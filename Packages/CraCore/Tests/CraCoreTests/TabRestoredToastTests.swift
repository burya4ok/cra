import CraCore
import Foundation
import Testing

/// Arc 1.176's toast after Restore in Library ▸ Archived Tabs, which stays open: it names the tab's space.
struct TabRestoredToastTests {
    @Test func namesTheSpaceInArcsWords() {
        #expect(TabRestoredToast.text(spaceTitle: "new name") == "Tab restored to new name. Click to view.")
        #expect(TabRestoredToast.text(spaceTitle: "Work") == "Tab restored to Work. Click to view.")
    }

    @Test func aSpaceWithNoNameIsSpace() {
        #expect(TabRestoredToast.text(spaceTitle: "") == "Tab restored to Space. Click to view.")
    }

    /// Several tabs restored at once from the Library: one toast.
    @Test func severalTabsShareOneToast() {
        #expect(TabRestoredToast.text(spaceTitles: ["Work", "Work", "Work"]) == "3 tabs restored to Work. Click to view.")
        #expect(TabRestoredToast.text(spaceTitles: ["", ""]) == "2 tabs restored to Space. Click to view.")
        #expect(TabRestoredToast.text(spaceTitles: ["Work", "Home"]) == "2 tabs restored. Click to view.")
        #expect(TabRestoredToast.text(spaceTitles: ["Work"]) == "Tab restored to Work. Click to view.")
    }
}
