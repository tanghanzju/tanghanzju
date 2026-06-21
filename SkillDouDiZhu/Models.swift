import Foundation

enum Suit: String, CaseIterable, Codable {
    case spade = "♠"
    case heart = "♥"
    case club = "♣"
    case diamond = "♦"
    case joker = ""
}

enum Rank: Int, CaseIterable, Comparable, Codable {
    case three = 3, four, five, six, seven, eight, nine, ten, jack, queen, king, ace, two
    case smallJoker = 16
    case bigJoker = 17

    static func < (lhs: Rank, rhs: Rank) -> Bool { lhs.rawValue < rhs.rawValue }

    var label: String {
        switch self {
        case .jack: "J"
        case .queen: "Q"
        case .king: "K"
        case .ace: "A"
        case .two: "2"
        case .smallJoker: "小王"
        case .bigJoker: "大王"
        default: "\(rawValue)"
        }
    }

    var canBeInSequence: Bool { rawValue >= 3 && rawValue <= 14 }
}

struct Card: Identifiable, Hashable, Comparable, Codable {
    let id: String
    let rank: Rank
    let suit: Suit

    static func < (lhs: Card, rhs: Card) -> Bool {
        if lhs.rank == rhs.rank { return lhs.suit.rawValue < rhs.suit.rawValue }
        return lhs.rank < rhs.rank
    }

    var title: String {
        rank == .smallJoker || rank == .bigJoker ? rank.label : "\(suit.rawValue)\(rank.label)"
    }

    var isRed: Bool { suit == .heart || suit == .diamond || rank == .bigJoker }
}

enum Seat: Int, CaseIterable, Codable {
    case bottom = 0
    case left = 1
    case right = 2

    var next: Seat { Seat(rawValue: (rawValue + 1) % 3)! }
    var name: String {
        switch self {
        case .bottom: "你"
        case .left: "左侧AI"
        case .right: "右侧AI"
        }
    }
}

enum Role: String, Codable {
    case landlord = "地主"
    case farmer = "农民"
}

enum GamePhase: Equatable {
    case bidding
    case playing
    case finished(String)
}

enum PlayKind: Equatable, Codable {
    case single
    case pair
    case triple
    case tripleSingle
    case triplePair
    case straight(Int)
    case consecutivePairs(Int)
    case airplane(Int, wings: WingKind)
    case fourTwoSingles
    case fourTwoPairs
    case bomb
    case jokerBomb

    enum WingKind: String, Codable {
        case none, singles, pairs
    }

    var title: String {
        switch self {
        case .single: "单张"
        case .pair: "对子"
        case .triple: "三张"
        case .tripleSingle: "三带一"
        case .triplePair: "三带二"
        case .straight: "顺子"
        case .consecutivePairs: "连对"
        case .airplane(_, let wings): wings == .none ? "飞机" : "飞机带翅膀"
        case .fourTwoSingles: "四带二"
        case .fourTwoPairs: "四带两对"
        case .bomb: "炸弹"
        case .jokerBomb: "王炸"
        }
    }

    var family: String {
        switch self {
        case .single: "single"
        case .pair: "pair"
        case .triple: "triple"
        case .tripleSingle: "tripleSingle"
        case .triplePair: "triplePair"
        case .straight(let length): "straight-\(length)"
        case .consecutivePairs(let length): "consecutivePairs-\(length)"
        case .airplane(let length, let wings): "airplane-\(length)-\(wings.rawValue)"
        case .fourTwoSingles: "fourTwoSingles"
        case .fourTwoPairs: "fourTwoPairs"
        case .bomb: "bomb"
        case .jokerBomb: "jokerBomb"
        }
    }
}

struct Play: Equatable, Codable {
    let cards: [Card]
    let kind: PlayKind
    let mainRank: Rank

    var title: String { "\(kind.title) \(cards.map(\.title).joined(separator: " "))" }
}

enum PlayDecision: Equatable {
    case play(Play)
    case pass
}

struct PlayerState: Codable {
    var hand: [Card] = []
    var role: Role = .farmer
    var lastPlayed: [Card] = []
    var didPass: Bool = false
    var bidScore: Int = 0
}

enum RuleEngine {
    static func deck() -> [Card] {
        var cards: [Card] = []
        for rank in Rank.allCases where rank != .smallJoker && rank != .bigJoker {
            for suit in [Suit.spade, .heart, .club, .diamond] {
                cards.append(Card(id: "\(suit.rawValue)-\(rank.rawValue)", rank: rank, suit: suit))
            }
        }
        cards.append(Card(id: "small-joker", rank: .smallJoker, suit: .joker))
        cards.append(Card(id: "big-joker", rank: .bigJoker, suit: .joker))
        return cards
    }

    static func sorted(_ cards: [Card]) -> [Card] {
        cards.sorted()
    }

    static func analyze(_ input: [Card]) -> Play? {
        let cards = sorted(input)
        guard !cards.isEmpty else { return nil }
        let ranks = cards.map(\.rank)
        let counts = Dictionary(grouping: ranks, by: { $0 }).mapValues(\.count)
        let countValues = counts.values.sorted()
        let uniqueRanks = counts.keys.sorted()

        if cards.count == 1 { return Play(cards: cards, kind: .single, mainRank: cards[0].rank) }
        if ranks.sorted() == [.smallJoker, .bigJoker] {
            return Play(cards: cards, kind: .jokerBomb, mainRank: .bigJoker)
        }
        if cards.count == 2, countValues == [2] {
            return Play(cards: cards, kind: .pair, mainRank: uniqueRanks[0])
        }
        if cards.count == 3, countValues == [3] {
            return Play(cards: cards, kind: .triple, mainRank: uniqueRanks[0])
        }
        if cards.count == 4, countValues == [4] {
            return Play(cards: cards, kind: .bomb, mainRank: uniqueRanks[0])
        }
        if cards.count == 4, countValues == [1, 3], let triple = rankWithCount(counts, 3).first {
            return Play(cards: cards, kind: .tripleSingle, mainRank: triple)
        }
        if cards.count == 5, countValues == [2, 3], let triple = rankWithCount(counts, 3).first {
            return Play(cards: cards, kind: .triplePair, mainRank: triple)
        }
        if cards.count >= 5, uniqueRanks.count == cards.count, isConsecutive(uniqueRanks), uniqueRanks.allSatisfy(\.canBeInSequence) {
            return Play(cards: cards, kind: .straight(cards.count), mainRank: uniqueRanks.last!)
        }
        if cards.count >= 6, cards.count.isMultiple(of: 2), countValues.allSatisfy({ $0 == 2 }), isConsecutive(uniqueRanks), uniqueRanks.allSatisfy(\.canBeInSequence) {
            return Play(cards: cards, kind: .consecutivePairs(cards.count / 2), mainRank: uniqueRanks.last!)
        }
        if let airplane = analyzeAirplane(cards: cards, counts: counts) {
            return airplane
        }
        if cards.count == 6, countValues == [1, 1, 4], let four = rankWithCount(counts, 4).first {
            return Play(cards: cards, kind: .fourTwoSingles, mainRank: four)
        }
        if cards.count == 8, countValues == [2, 2, 4], let four = rankWithCount(counts, 4).first {
            return Play(cards: cards, kind: .fourTwoPairs, mainRank: four)
        }
        return nil
    }

    static func canBeat(_ play: Play, previous: Play?) -> Bool {
        guard let previous else { return true }
        if play.kind == .jokerBomb { return previous.kind != .jokerBomb }
        if previous.kind == .jokerBomb { return false }
        if play.kind == .bomb && previous.kind != .bomb { return true }
        if previous.kind == .bomb && play.kind != .bomb { return false }
        return play.kind.family == previous.kind.family && play.mainRank > previous.mainRank
    }

    static func remove(_ cards: [Card], from hand: [Card]) -> [Card] {
        let ids = Set(cards.map(\.id))
        return hand.filter { !ids.contains($0.id) }
    }

    static func isSameTeam(_ a: Seat, _ b: Seat, landlord: Seat?) -> Bool {
        guard let landlord else { return false }
        if a == landlord || b == landlord { return a == b }
        return true
    }

    private static func rankWithCount(_ counts: [Rank: Int], _ count: Int) -> [Rank] {
        counts.filter { $0.value == count }.map(\.key).sorted()
    }

    private static func isConsecutive(_ ranks: [Rank]) -> Bool {
        guard ranks.count > 1 else { return false }
        return zip(ranks, ranks.dropFirst()).allSatisfy { $1.rawValue == $0.rawValue + 1 }
    }

    private static func analyzeAirplane(cards: [Card], counts: [Rank: Int]) -> Play? {
        let triples = counts.filter { $0.value >= 3 && $0.key.canBeInSequence }.map(\.key).sorted()
        guard triples.count >= 2 else { return nil }
        let runs = consecutiveRuns(triples).filter { $0.count >= 2 }
        for run in runs.sorted(by: { $0.count > $1.count }) {
            let n = run.count
            let tripleCardCount = n * 3
            if cards.count == tripleCardCount {
                return Play(cards: cards, kind: .airplane(n, wings: .none), mainRank: run.last!)
            }
            if cards.count == tripleCardCount + n {
                let remainingCounts = counts.filter { !run.contains($0.key) }.values.sorted()
                if remainingCounts.count == n && remainingCounts.allSatisfy({ $0 == 1 }) {
                    return Play(cards: cards, kind: .airplane(n, wings: .singles), mainRank: run.last!)
                }
            }
            if cards.count == tripleCardCount + n * 2 {
                let remainingCounts = counts.filter { !run.contains($0.key) }.values.sorted()
                if remainingCounts.count == n && remainingCounts.allSatisfy({ $0 == 2 }) {
                    return Play(cards: cards, kind: .airplane(n, wings: .pairs), mainRank: run.last!)
                }
            }
        }
        return nil
    }

    static func consecutiveRuns(_ ranks: [Rank]) -> [[Rank]] {
        var runs: [[Rank]] = []
        var current: [Rank] = []
        for rank in ranks.sorted() {
            if let last = current.last, rank.rawValue == last.rawValue + 1 {
                current.append(rank)
            } else {
                if !current.isEmpty { runs.append(current) }
                current = [rank]
            }
        }
        if !current.isEmpty { runs.append(current) }
        return runs
    }
}

extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

extension Array {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
