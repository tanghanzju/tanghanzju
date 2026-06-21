import Foundation

@main
struct HandSortSmokeTest {
    static func main() {
        let deck = RuleEngine.deck()
        func card(_ rank: Rank, _ suit: Suit = .spade) -> Card {
            deck.first { $0.rank == rank && $0.suit == suit }!
        }

        let hand = [card(.two), card(.three), card(.ace), card(.smallJoker, .joker), card(.ten)]
        let ascending = RuleEngine.sorted(hand)
        let descending = Array(ascending.reversed())

        assert(ascending.map(\.rank) == [.three, .ten, .ace, .two, .smallJoker])
        assert(descending.map(\.rank) == [.smallJoker, .two, .ace, .ten, .three])
        print("Hand sort smoke test passed")
    }
}
