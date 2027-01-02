import Foundation

/// Votes on the roadmap (crabrowser.app/roadmap). The page's Vote button is a `cra-vote:<idea>` address,
/// the idea being its number in the Ideas discussions: macOS hands it to Cra from any browser, as it does a
/// gallery boost's. Cra reads the ballot from the site, so the question names the idea as the site does and never
/// as the page that asked does, and sends the vote only on the user's yes.
///
/// A vote holds a random voting ID, the idea and whether the vote stands. The voting ID is made on the first vote
/// and kept in votes.json; it is not the install id of the daily check-in, so a vote can't be tied to it.
/// docs/sharing.md lists every field, and crabrowser.app/privacy says the same.
public enum RoadmapVote {
    public static let scheme = "cra-vote"

    /// Whether `url` is a vote. Then Cra deals with it and it must not load or open.
    public static func isVoteLink(_ url: String) -> Bool { url.lowercased().hasPrefix(scheme + ":") }

    /// The idea a vote link names, nil when it doesn't read. A browser may write it `cra-vote://1482`.
    public static func idea(from url: String) -> Int? {
        guard isVoteLink(url) else { return nil }
        var number = url.dropFirst(scheme.count + 1).drop { $0 == "/" }
        if number.last == "/" { number = number.dropLast() }
        guard (1...7).contains(number.count), number.allSatisfy({ $0.isASCII && $0.isNumber }), let idea = Int(number), idea > 0 else { return nil }
        return idea
    }

    /// The ideas open for votes, as `GET /api/votes` lists them.
    public struct Ballot: Codable, Equatable, Sendable {
        public struct Idea: Codable, Equatable, Sendable {
            public var id: Int
            public var title: String
            public init(id: Int, title: String) {
                self.id = id
                self.title = title
            }
        }
        public var ideas: [Idea]
        public init(ideas: [Idea]) { self.ideas = ideas }
    }

    /// What a vote link asks. Before the ballot is read only the first three can be known, and with one of them
    /// nothing is sent or fetched.
    public enum Question: Equatable, Sendable {
        /// The link names no idea.
        case unreadable
        /// "Send anonymous data to Cra" is off: Cra sends nothing, votes included.
        case sendingOff
        /// A build from source or a test copy: only the released app votes, as only it is counted.
        case notReleased
        /// Shipped, declined or never on the ballot.
        case notOnBallot
        case vote(Ballot.Idea)
        case takeBack(Ballot.Idea)
    }

    /// Why the link can't be voted on at all, nil when the ballot should be read.
    public static func refusal(idea: Int?, sendsData: Bool, mayReport: Bool) -> Question? {
        if idea == nil { return .unreadable }
        if !sendsData { return .sendingOff }
        return mayReport ? nil : .notReleased
    }

    public static func question(idea: Int, ballot: Ballot, state: VoteState) -> Question {
        guard let found = ballot.ideas.first(where: { $0.id == idea }) else { return .notOnBallot }
        return state.ideas.contains(idea) ? .takeBack(found) : .vote(found)
    }

    /// The body of `POST /api/votes`: these three fields and nothing else.
    public struct Ticket: Codable, Equatable, Sendable {
        public var id: String
        public var idea: Int
        /// True for a vote, false to take it back.
        public var vote: Bool

        public init(id: String, idea: Int, vote: Bool) {
            self.id = id
            self.idea = idea
            self.vote = vote
        }

        public func json() -> Data {
            let e = JSONEncoder()
            e.outputFormatting = [.prettyPrinted, .sortedKeys]
            return (try? e.encode(self)) ?? Data()
        }
    }
}

/// votes.json in the data folder: this Mac's voting ID and the ideas it has voted for.
public struct VoteState: Codable, Equatable, Sendable {
    public var votingID: String?
    public var ideas: [Int]

    public init(votingID: String? = nil, ideas: [Int] = []) {
        self.votingID = votingID
        self.ideas = ideas
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        votingID = try c.decodeIfPresent(String.self, forKey: .votingID)
        ideas = try c.decodeIfPresent([Int].self, forKey: .ideas) ?? []
    }

    /// The vote to send. The voting ID is the one kept here, or a new random one kept from now on.
    public mutating func ticket(for idea: Int, vote: Bool, make: () -> UUID = UUID.init) -> RoadmapVote.Ticket {
        let id = votingID ?? make().uuidString
        votingID = id
        return RoadmapVote.Ticket(id: id, idea: idea, vote: vote)
    }

    /// The site took the vote: remembered, so the next click offers to take it back.
    public mutating func record(_ ticket: RoadmapVote.Ticket) {
        ideas.removeAll { $0 == ticket.idea }
        if ticket.vote { ideas.append(ticket.idea) }
    }
}
