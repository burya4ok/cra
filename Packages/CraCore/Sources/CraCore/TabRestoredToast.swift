import Foundation

/// What Arc's toast says after Restore in Library ▸ Archived Tabs. Arc 1.176 leaves the Library up and
/// says where the tab went, "Tab restored to <space>. Click to view." (its `tabUnarchived` toast, "Toast
/// indicating that a tab was unarchived and put back in a space, with a prompt to view it"); a click on it
/// shows the tab in that space.
public enum TabRestoredToast {
    /// The toast's text for a tab put back in the space named `spaceTitle`. A space with no name is
    /// "Space", as Cra calls it elsewhere (FolderMoveTarget).
    public static func text(spaceTitle: String) -> String {
        let space = spaceTitle.isEmpty ? L10n.tr("Space") : spaceTitle
        return L10n.tr("Tab restored to \(space). Click to view.")
    }

    /// The same for several tabs restored at once (ArchivePicks, not in Arc), `spaceTitles` the space each went to: one
    /// toast, which names the space when they all went to the same one.
    public static func text(spaceTitles: [String]) -> String {
        guard spaceTitles.count > 1 else { return text(spaceTitle: spaceTitles.first ?? "") }
        let tabs = L10n.plural("%lld tabs", spaceTitles.count)
        guard Set(spaceTitles).count == 1, let title = spaceTitles.first else { return L10n.tr("\(tabs) restored. Click to view.") }
        return L10n.tr("\(tabs) restored to \(title.isEmpty ? L10n.tr("Space") : title). Click to view.")
    }
}
