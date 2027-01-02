import Foundation

extension TidyTabs {
    /// What ⌘Z needs to take one tidy, or one new header, back.
    public struct Undo: Equatable, Sendable {
        /// How many of them in a row ⌘Z can take back, newest first.
        public static let kept = 50

        public var spaceID: UUID
        /// Today's rows before it.
        public var todayBefore: [UUID]
        /// The tabs it put under a header.
        public var moved: [UUID]

        public init(spaceID: UUID, todayBefore: [UUID], moved: [UUID]) {
            self.spaceID = spaceID; self.todayBefore = todayBefore; self.moved = moved
        }

        /// The tabs that go back to being loose: those still under one of `today`'s headers. One that was pinned, put
        /// in a split or moved to another space since stays where the person put it.
        public func returning(to today: UUID, item: (UUID) -> SidebarItem?) -> [UUID] {
            moved.filter { id in
                guard let parent = item(id)?.parentID.flatMap(item) else { return false }
                return parent.isTabGroup && parent.parentID == today
            }
        }

        /// Today's rows once those tabs are loose again: as before the tidy, under what came since.
        public func rows(_ now: [UUID]) -> [UUID] {
            let here = Set(now), old = todayBefore.filter(here.contains), back = Set(old)
            return now.filter { !back.contains($0) } + old
        }
    }
}
