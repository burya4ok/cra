import Foundation

/// ⌘-click and ⇧-click over Library ▸ Archived Tabs, for restoring or removing several tabs at once. Cra's own: Arc's
/// list isn't known to pick. Before, any click on a row previewed its page in a Peek, with ⌘ or ⇧ held too, whatever
/// Settings ▸ Links said of ⇧.
///
/// The clicks follow the sidebar's (SidebarRowPicks.click), without an open tab to join them: ⌘ picks a row or lets it
/// go, ⇧ picks the rows from the last ⌘-clicked one, over the days' headings. A plain click previews the page and lets
/// the picks go.
public enum ArchivePicks {
    /// The picks after a ⌘-click (`range` false) or ⇧-click (`range` true) on `id`, one of `rows`, the tabs listed.
    /// A ⇧-click whose start is gone (its row was removed) runs from the first pick left.
    public static func click(_ id: UUID, range: Bool, rows: [UUID], state: SidebarRowPicks.State) -> SidebarRowPicks.State {
        var s = state
        if range, s.anchor == nil { s.anchor = rows.first(where: s.picks.contains) }
        return SidebarRowPicks.click(id, range: range, rows: rows.map { .init(id: $0, pinned: false) }, state: s, open: nil)
    }

    /// The picks once the list shows `rows`: a search, Filter, or a tab that left the archive takes its row's pick with it,
    /// so nothing acts on a row out of sight.
    public static func kept(_ state: SidebarRowPicks.State, rows: [UUID]) -> SidebarRowPicks.State {
        guard !state.picks.isEmpty || state.anchor != nil else { return state }
        let shown = Set(rows)
        return .init(picks: state.picks.intersection(shown), anchor: state.anchor.flatMap { shown.contains($0) ? $0 : nil })
    }

    /// The tabs that Restore, Copy Link and Remove from Archive on row `id` take, in the list's order: every pick when the
    /// row is one of several, else the row alone.
    public static func acted(on id: UUID, picks: Set<UUID>, rows: [UUID]) -> [UUID] {
        SidebarRowPicks.acted(on: id, picks: picks, order: rows, folders: { _ in [] })
    }

    /// The row's menu, for `count` tabs.
    public static func restoreTitle(_ count: Int) -> String {
        count > 1 ? L10n.plural("Restore %lld Tabs", count) : L10n.tr("Restore")
    }

    public static func copyTitle(_ count: Int) -> String {
        count > 1 ? L10n.tr("Copy Links") : L10n.tr("Copy Link")
    }

    public static func removeTitle(_ count: Int) -> String {
        count > 1 ? L10n.plural("Remove %lld Tabs from Archive", count) : L10n.tr("Remove from Archive")
    }
}

/// Several archived tabs restored at once from the Library, for one ⌘Z to send back (SidebarStore.undoRestoredPicks).
/// In memory only.
public struct RestoredPicks: Equatable {
    /// One of them, as the archive held it.
    public struct Tab: Equatable {
        public var entry: ArchivedItem
        /// The entry under it in the archive that stayed there; nil: none did.
        public var above: UUID?
        /// Where Restore put it, and when it counts as last used.
        public var parent: UUID?
        public var stamp: Date?

        public init(entry: ArchivedItem, above: UUID?, parent: UUID?, stamp: Date?) {
            self.entry = entry
            self.above = above
            self.parent = parent
            self.stamp = stamp
        }
    }

    /// In the archive's order.
    public var tabs: [Tab]
    public var at: Date

    public init(tabs: [Tab], at: Date) {
        self.tabs = tabs
        self.at = at
    }

    /// The order to put `entries` (in the archive's order, newest first) back in, one after another, so that they stand in
    /// the sidebar as they were listed: a tab right in Today goes to its top, so those go last to first; one in a folder
    /// takes its old place there and one in Pinned the end, so those go first to last.
    public static func order(_ entries: [ArchivedItem]) -> [UUID] {
        let placed = entries.filter { $0.wasPinned || $0.sourceFolderID != nil }, loose = entries.filter { !$0.wasPinned && $0.sourceFolderID == nil }
        return placed.map(\.id) + loose.reversed().map(\.id)
    }

    /// The tabs ⌘Z sends back: those still where Restore put them and not opened since. One moved, opened or closed after
    /// the restore is the user's again, and a loaded page (`isOpen`) would lose what was typed in it.
    public func returning(item: (UUID) -> SidebarItem?, isOpen: (UUID) -> Bool) -> [Tab] {
        tabs.filter { t in
            guard let it = item(t.entry.id), let tab = it.tab, !isOpen(t.entry.id) else { return false }
            return it.parentID == t.parent && tab.timeLastActiveAt == t.stamp
        }
    }

    /// `archive` with `tabs` back at their places: over the entry each stood over, else by the time it was archived.
    public static func putBack(_ tabs: [Tab], into archive: [ArchivedItem]) -> [ArchivedItem] {
        var out = archive
        for t in tabs where !out.contains(where: { $0.id == t.entry.id }) {
            let place = t.above.flatMap { a in out.firstIndex { $0.id == a } }
                ?? out.firstIndex { $0.archivedAt < t.entry.archivedAt } ?? out.count
            out.insert(t.entry, at: place)
        }
        return out
    }
}
