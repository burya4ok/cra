import AppKit
import CraCore

/// The roadmap's Vote button (`cra-vote:`, CraCore RoadmapVote): reads the ballot from crabrowser.app, asks, and sends
/// the vote on the user's yes. An idea already voted for offers to take the vote back.
@MainActor
enum RoadmapVoting {
    private static let file = JSONStore<VoteState>("votes.json")
    /// A click while the ballot is on its way asks nothing twice.
    private static var reading = false

    static func isVoteLink(_ url: String) -> Bool { RoadmapVote.isVoteLink(url) }

    /// Asks over `window` (the page's, or the front browser window).
    static func offer(_ url: String, over window: NSWindow?, from page: String) {
        guard let app = NSApp.delegate as? AppDelegate, let window = window ?? app.main?.window else { return }
        guard window.attachedSheet == nil, !reading else {
            CraLog.note("vote link from \(page) while another is asked about, ignored")
            return
        }
        let idea = RoadmapVote.idea(from: url)
        if let refusal = RoadmapVote.refusal(idea: idea, sendsData: app.store.settings.sendAnonymousData, mayReport: SharingService.shared.mayReport) {
            ask(refusal, over: window, from: page)
            return
        }
        guard let idea else { return }
        reading = true
        SharingService.shared.readBallot { [weak window] ballot in
            reading = false
            guard let window, window.isVisible, window.attachedSheet == nil else { return }
            guard let ballot else {
                CraLog.note("vote link from \(page): no ballot")
                unreachable(over: window)
                return
            }
            ask(RoadmapVote.question(idea: idea, ballot: ballot, state: file.load { VoteState() }), over: window, from: page)
        }
    }

    private static func ask(_ question: RoadmapVote.Question, over window: NSWindow, from page: String) {
        switch question {
        case .unreadable:
            CraLog.note("vote link from \(page) doesn't read")
            tell(L10n.tr("This Vote Link Doesn’t Work"), L10n.tr("It may have been cut short when it was copied."), over: window)
        case .sendingOff:
            CraLog.note("vote link from \(page): sending off, no vote")
            tell(L10n.tr("Voting Is Off on This Mac"),
                 L10n.tr("“Send anonymous data to Cra” is off in Settings ▸ Privacy, so Cra sends nothing, votes included."), over: window)
        case .notReleased:
            CraLog.note("vote link from \(page): not a released Cra, no vote")
            tell(L10n.tr("This Copy of Cra Can’t Vote"), L10n.tr("Only Cra from crabrowser.app sends votes."), over: window)
        case .notOnBallot:
            CraLog.note("vote link from \(page): not on the ballot")
            tell(L10n.tr("This Idea Isn’t Open for Votes"), L10n.tr("It may have shipped, or left the list since the page was opened."), over: window)
        case .vote(let idea):
            CraLog.note("vote link from \(page) offers idea \(idea.id)")
            let dialog = AppDialog(title: L10n.tr("Vote for “\(idea.title)”?"),
                                   message: L10n.tr("Your vote goes to crabrowser.app with a random voting ID, and nothing about you or this Mac. Click Vote again on the roadmap to take it back."),
                                   actions: [DialogAction(L10n.tr("Vote")), .cancel])
            dialog.present(over: window) { if $0 == .alertFirstButtonReturn { send(idea.id, vote: true, over: window) } }
        case .takeBack(let idea):
            CraLog.note("vote link from \(page) offers to take back idea \(idea.id)")
            let dialog = AppDialog(title: L10n.tr("Take Back Your Vote?"),
                                   message: L10n.tr("You voted for “\(idea.title)”. You can vote for it again later."),
                                   actions: [DialogAction(L10n.tr("Take Back Vote")), .cancel])
            dialog.present(over: window) { if $0 == .alertFirstButtonReturn { send(idea.id, vote: false, over: window) } }
        }
    }

    private static func send(_ idea: Int, vote: Bool, over window: NSWindow) {
        var state = file.load { VoteState() }
        let ticket = state.ticket(for: idea, vote: vote)
        // Kept before it goes: a vote whose answer is lost is sent again with the same ID, and counts once.
        file.save(state)
        SharingService.shared.sendVote(ticket) { [weak window] ok in
            CraLog.note("vote \(vote ? "for" : "taken back from") idea \(idea) \(ok ? "sent" : "not sent")")
            guard ok else {
                if let window, window.isVisible, window.attachedSheet == nil { unreachable(over: window) }
                return
            }
            state.record(ticket)
            file.save(state)
            guard let app = NSApp.delegate as? AppDelegate else { return }
            (app.mainWindows.first { $0.window === window } ?? app.main)?.showToast(vote ? L10n.tr("Vote Sent") : L10n.tr("Vote Taken Back"))
        }
    }

    private static func unreachable(over window: NSWindow) {
        tell(L10n.tr("Cra Couldn’t Reach crabrowser.app"), L10n.tr("Your vote wasn’t sent. Check your connection and try again."), over: window)
    }

    private static func tell(_ title: String, _ message: String, over window: NSWindow) {
        AppDialog(title: title, message: message).present(over: window) { _ in }
    }
}
