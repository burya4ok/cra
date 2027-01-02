import CraCore
import Foundation
import Testing

/// ⌘-click and ⇧-click in Library ▸ Archived Tabs (asked for on Discord, 2 Jan 2027: any click there opened a Peek).
struct ArchivePicksTests {
    let rows = (0..<6).map { _ in UUID() }

    /// Clicks in turn, from no picks: "c" ⌘, "s" ⇧, on a row's number; the picked rows' numbers.
    func clicks(_ steps: [(String, Int)]) -> [Int] {
        var s = SidebarRowPicks.State()
        for (kind, i) in steps { s = ArchivePicks.click(rows[i], range: kind == "s", rows: rows, state: s) }
        return numbers(s.picks)
    }

    func numbers(_ picks: Set<UUID>) -> [Int] { rows.indices.filter { picks.contains(rows[$0]) } }

    @Test func commandPicksARowAndLetsItGo() {
        #expect(clicks([("c", 1)]) == [1], "no open tab joins, as it does in the sidebar")
        #expect(clicks([("c", 1), ("c", 4)]) == [1, 4])
        #expect(clicks([("c", 1), ("c", 4), ("c", 1)]) == [4])
    }

    @Test func shiftPicksTheRowsBetween() {
        #expect(clicks([("c", 1), ("s", 4)]) == [1, 2, 3, 4])
        #expect(clicks([("c", 4), ("s", 1)]) == [1, 2, 3, 4], "upwards too")
        #expect(clicks([("s", 2), ("s", 4)]) == [2, 3, 4], "the first ⇧-click picks its row, where the next one starts")
        #expect(clicks([("c", 1), ("s", 4), ("s", 2)]) == [1, 2], "a second ⇧-click moves the end")
    }

    @Test func aRowThatGoesTakesItsPickWithIt() {
        let state = SidebarRowPicks.State(picks: [rows[0], rows[2], rows[3]], anchor: rows[0])
        let kept = ArchivePicks.kept(state, rows: [rows[1], rows[2], rows[3], rows[5]])
        #expect(kept == .init(picks: [rows[2], rows[3]], anchor: nil))
        #expect(ArchivePicks.kept(state, rows: rows) == state)
        #expect(ArchivePicks.kept(state, rows: []) == .init())
        #expect(ArchivePicks.kept(.init(), rows: rows) == .init())
        // ⇧ then starts at the first pick left, and doesn't let a picked row go.
        #expect(numbers(ArchivePicks.click(rows[3], range: true, rows: rows, state: kept).picks) == [2, 3])
    }

    @Test func anActionTakesEveryPickFromOneOfThem() {
        let picks: Set<UUID> = [rows[3], rows[1]]
        #expect(ArchivePicks.acted(on: rows[3], picks: picks, rows: rows) == [rows[1], rows[3]])
        #expect(ArchivePicks.acted(on: rows[2], picks: picks, rows: rows) == [rows[2]], "a row not picked acts alone")
        #expect(ArchivePicks.acted(on: rows[1], picks: [rows[1]], rows: rows) == [rows[1]])
    }

    @Test func theMenuSaysHowMany() {
        #expect([ArchivePicks.restoreTitle(1), ArchivePicks.copyTitle(1), ArchivePicks.removeTitle(1)] == ["Restore", "Copy Link", "Remove from Archive"])
        #expect([ArchivePicks.restoreTitle(3), ArchivePicks.copyTitle(3), ArchivePicks.removeTitle(3)]
            == ["Restore 3 Tabs", "Copy Links", "Remove 3 Tabs from Archive"])
    }
}

/// One ⌘Z sends back the archived tabs that one Restore brought back.
struct RestoredPicksTests {
    let today = UUID(), day = Date(timeIntervalSince1970: 1_800_000_000)

    func entry(_ age: TimeInterval, pinned: Bool = false, folder: UUID? = nil) -> ArchivedItem {
        ArchivedItem(archivedAt: day.addingTimeInterval(-age), reason: .manual, sourceSpaceID: nil, wasPinned: pinned,
                     item: SidebarItem(id: UUID(), parentID: nil, title: nil, children: [], isUnread: false, createdAt: day,
                                       data: .tab(TabData(url: "https://example.com/\(Int(age))"))), sourceFolderID: folder)
    }

    /// Today's tabs go to the top one by one, so the last goes first; a pinned or a folder's tab keeps the list's order.
    @Test func theyComeBackInTheListsOrder() {
        let a = entry(1), b = entry(2, pinned: true), c = entry(3), d = entry(4, folder: UUID()), e = entry(5, pinned: true)
        #expect(RestoredPicks.order([a, b, c, d, e]) == [b, d, e, c, a].map(\.id))
        #expect(RestoredPicks.order([]) == [])
    }

    @Test func onlyATabLeftAloneGoesBack() {
        let all = (0..<6).map { entry(Double($0)) }
        let restored = RestoredPicks(tabs: all.map { .init(entry: $0, above: nil, parent: today, stamp: day) }, at: day)
        func item(_ id: UUID) -> SidebarItem? {
            guard let i = all.firstIndex(where: { $0.id == id }), i != 1 else { return nil } // 1: closed since
            var it = all[i].item
            it.parentID = i == 2 ? UUID() : today // 2: moved
            guard var t = it.tab else { return nil }
            t.timeLastActiveAt = i == 3 ? day.addingTimeInterval(9) : day // 3: looked at
            it.data = .tab(t)
            return it
        }
        let back = restored.returning(item: item, isOpen: { $0 == all[4].id }) // 4: its page is loaded
        #expect(back.map(\.entry.id) == [all[0].id, all[5].id])
    }

    @Test func theyGoBackToTheirPlacesInTheArchive() {
        let all = (0..<6).map { entry(Double($0)) }
        let tabs: [RestoredPicks.Tab] = [1, 2, 5].map { i in
            .init(entry: all[i], above: i == 5 ? nil : all[3].id, parent: today, stamp: day)
        }
        let left = [all[0], all[3], all[4]]
        #expect(RestoredPicks.putBack(tabs, into: left) == all)
        // The entry they stood over has gone too: by age.
        #expect(RestoredPicks.putBack(tabs, into: [all[0], all[4]]) == [all[0], all[1], all[2], all[4], all[5]])
        // One that is in the archive again isn't put there twice.
        #expect(RestoredPicks.putBack(tabs, into: all) == all)
    }
}
