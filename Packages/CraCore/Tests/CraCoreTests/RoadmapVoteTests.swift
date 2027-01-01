import CraCore
import Foundation
import Testing

/// Votes on crabrowser.app/roadmap: the cra-vote: link, what Cra asks, and what a vote holds.
struct RoadmapVoteTests {
    private let ballot = RoadmapVote.Ballot(ideas: [.init(id: 1482, title: "Pull to refresh on the Mac"), .init(id: 901, title: "Tabs in sync")])

    @Test func aVoteLinkNamesItsIdea() {
        #expect(RoadmapVote.idea(from: "cra-vote:1482") == 1482)
        #expect(RoadmapVote.idea(from: "CRA-VOTE://1482") == 1482)
        #expect(RoadmapVote.idea(from: "cra-vote://1482/") == 1482)
        #expect(RoadmapVote.isVoteLink("cra-vote:") && RoadmapVote.isVoteLink("Cra-Vote:x"))
        #expect(!RoadmapVote.isVoteLink("cra-voter:1") && !RoadmapVote.isVoteLink("https://crabrowser.app/roadmap"))
    }

    @Test(arguments: ["cra-vote:", "cra-vote:0", "cra-vote:-4", "cra-vote:+4", "cra-vote:12345678", "cra-vote:14a", "cra-vote:1482?vote=1", "cra-vote:١٢", "cra-boost:1482"])
    func aLinkThatIsNotANumberNamesNone(_ url: String) {
        #expect(RoadmapVote.idea(from: url) == nil)
    }

    /// Off, unreleased or unreadable: known before anything is fetched.
    @Test func nothingIsFetchedWhenTheVoteCantGo() {
        #expect(RoadmapVote.refusal(idea: nil, sendsData: true, mayReport: true) == .unreadable)
        #expect(RoadmapVote.refusal(idea: 1482, sendsData: false, mayReport: true) == .sendingOff)
        #expect(RoadmapVote.refusal(idea: 1482, sendsData: false, mayReport: false) == .sendingOff)
        #expect(RoadmapVote.refusal(idea: 1482, sendsData: true, mayReport: false) == .notReleased)
        #expect(RoadmapVote.refusal(idea: 1482, sendsData: true, mayReport: true) == nil)
    }

    @Test func aVotedIdeaOffersToTakeTheVoteBack() {
        #expect(RoadmapVote.question(idea: 1482, ballot: ballot, state: VoteState()) == .vote(ballot.ideas[0]))
        #expect(RoadmapVote.question(idea: 1482, ballot: ballot, state: VoteState(ideas: [1482])) == .takeBack(ballot.ideas[0]))
        #expect(RoadmapVote.question(idea: 901, ballot: ballot, state: VoteState(ideas: [1482])) == .vote(ballot.ideas[1]))
        #expect(RoadmapVote.question(idea: 7, ballot: ballot, state: VoteState(ideas: [7])) == .notOnBallot)
    }

    /// One voting ID per Mac, made on the first vote: the site counts one vote per ID and idea.
    @Test func theVotingIDIsMadeOnceAndKept() {
        let first = UUID(uuidString: "11111111-1111-4111-8111-111111111111")!
        let second = UUID(uuidString: "22222222-2222-4222-8222-222222222222")!
        var state = VoteState()
        #expect(state.ticket(for: 1482, vote: true, make: { first }).id == first.uuidString)
        #expect(state.ticket(for: 901, vote: true, make: { second }).id == first.uuidString)
        #expect(state.votingID == first.uuidString)
        #expect(state.ideas.isEmpty)
    }

    @Test func aVoteIsKeptOnceAndGoneWhenTakenBack() {
        var state = VoteState(votingID: "x")
        state.record(.init(id: "x", idea: 1482, vote: true))
        state.record(.init(id: "x", idea: 1482, vote: true))
        state.record(.init(id: "x", idea: 901, vote: true))
        #expect(state.ideas == [1482, 901])
        state.record(.init(id: "x", idea: 1482, vote: false))
        #expect(state.ideas == [901])
    }

    /// The ID, the idea and the vote: nothing about the Mac, its user or the page (docs/sharing.md).
    @Test func aVoteHoldsOnlyTheIDTheIdeaAndTheVote() throws {
        let json = try #require(JSONSerialization.jsonObject(with: RoadmapVote.Ticket(id: "A", idea: 1482, vote: true).json()) as? [String: Any])
        #expect(Set(json.keys) == ["id", "idea", "vote"])
        #expect(json["id"] as? String == "A" && json["idea"] as? Int == 1482 && json["vote"] as? Bool == true)
    }

    @Test func votesJSONReadsBackAndAnEmptyOneHasNoVotes() throws {
        let state = VoteState(votingID: "11111111-1111-4111-8111-111111111111", ideas: [1482, 901])
        #expect(try ModelFixtureTests.roundTrips(state))
        #expect(try JSONDecoder().decode(VoteState.self, from: Data("{}".utf8)) == VoteState())
    }

    /// The site may add fields (the counts); Cra reads the two it needs.
    @Test func theBallotReadsAsTheSiteWritesIt() throws {
        let json = #"{"ideas":[{"id":1482,"title":"Pull to refresh on the Mac","votes":9}]}"#
        #expect(try JSONDecoder().decode(RoadmapVote.Ballot.self, from: Data(json.utf8)).ideas == [ballot.ideas[0]])
    }
}
