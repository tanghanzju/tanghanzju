import Foundation

@main
struct RulesSmokeTest {
    static func main() {
        let deck = RuleEngine.deck()
        assert(deck.count == 54)

        func card(_ rank: Rank, _ suit: Suit = .spade) -> Card {
            deck.first { $0.rank == rank && $0.suit == suit }!
        }

        let straight = RuleEngine.analyze([card(.three), card(.four), card(.five), card(.six), card(.seven)])
        assert(straight?.kind.family == PlayKind.straight(5).family)

        let pair = RuleEngine.analyze([card(.nine), card(.nine, .heart)])
        let biggerPair = RuleEngine.analyze([card(.ten), card(.ten, .heart)])
        assert(pair != nil && biggerPair != nil)
        assert(RuleEngine.canBeat(biggerPair!, previous: pair))

        let bomb = RuleEngine.analyze([card(.three), card(.three, .heart), card(.three, .club), card(.three, .diamond)])
        assert(bomb?.kind == .bomb)
        assert(RuleEngine.canBeat(bomb!, previous: biggerPair))

        let jokerBomb = RuleEngine.analyze([card(.smallJoker, .joker), card(.bigJoker, .joker)])
        assert(jokerBomb?.kind == .jokerBomb)
        assert(RuleEngine.canBeat(jokerBomb!, previous: bomb))

        let airplaneWithSingles = RuleEngine.analyze([
            card(.three), card(.three, .heart), card(.three, .club),
            card(.four), card(.four, .heart), card(.four, .club),
            card(.five), card(.six)
        ])
        assert(airplaneWithSingles?.kind == .airplane(2, wings: .singles))

        let invalidAirplaneWithPairAsSingles = RuleEngine.analyze([
            card(.three), card(.three, .heart), card(.three, .club),
            card(.four), card(.four, .heart), card(.four, .club),
            card(.five), card(.five, .heart)
        ])
        assert(invalidAirplaneWithPairAsSingles == nil)

        let ai = AIPlayer()
        let hand = [card(.three), card(.four), card(.five), card(.six), card(.seven), card(.nine), card(.nine, .heart), card(.ace), card(.two)]
        let players: [Seat: PlayerState] = [
            .bottom: PlayerState(hand: hand, role: .farmer, lastPlayed: [], bidScore: 0),
            .left: PlayerState(hand: [], role: .landlord, lastPlayed: [], bidScore: 0),
            .right: PlayerState(hand: [], role: .farmer, lastPlayed: [], bidScore: 0)
        ]
        let snapshot = AISnapshot(players: players, landlord: .left, currentTurn: .bottom, lastPlay: nil, lastPlayOwner: nil, enemyControlStreak: 0)
        if case .play(let play) = ai.choosePlay(for: .bottom, in: snapshot, allowRandom: false) {
            assert(play.kind.family == PlayKind.straight(5).family)
        } else {
            assertionFailure("AI should lead with a straight")
        }

        let teammateSingle = RuleEngine.analyze([card(.six)])!
        let teammateSnapshot = AISnapshot(
            players: [
                .bottom: PlayerState(hand: [card(.eight), card(.ace), card(.two)], role: .farmer, lastPlayed: [], bidScore: 0),
                .left: PlayerState(hand: [], role: .landlord, lastPlayed: [], bidScore: 0),
                .right: PlayerState(hand: [], role: .farmer, lastPlayed: [card(.six)], bidScore: 0)
            ],
            landlord: .left,
            currentTurn: .bottom,
            lastPlay: teammateSingle,
            lastPlayOwner: .right,
            enemyControlStreak: 0
        )
        if case .play(let play) = ai.choosePlay(for: .bottom, in: teammateSnapshot, allowRandom: false) {
            assert(play.kind == .single && play.mainRank == .eight)
        } else {
            assertionFailure("AI should lift teammate low single")
        }

        let enemyPair = RuleEngine.analyze([card(.ace), card(.ace, .heart)])!
        let defensiveHand = [
            card(.three), card(.three, .heart), card(.three, .club), card(.three, .diamond),
            card(.five), card(.seven)
        ]
        let bombSnapshot = AISnapshot(
            players: [
                .bottom: PlayerState(hand: defensiveHand, role: .farmer, lastPlayed: [], bidScore: 0),
                .left: PlayerState(hand: [], role: .landlord, lastPlayed: enemyPair.cards, bidScore: 0),
                .right: PlayerState(hand: [], role: .farmer, lastPlayed: [], bidScore: 0)
            ],
            landlord: .left,
            currentTurn: .bottom,
            lastPlay: enemyPair,
            lastPlayOwner: .left,
            enemyControlStreak: 2
        )
        if case .play(let play) = ai.choosePlay(for: .bottom, in: bombSnapshot, allowRandom: false) {
            assert(play.kind == .bomb)
        } else {
            assertionFailure("AI should use defensive bomb after enemy control streak")
        }

        let enemyLowPair = RuleEngine.analyze([card(.six), card(.six, .heart)])!
        let preserveBombSnapshot = AISnapshot(
            players: [
                .bottom: PlayerState(hand: defensiveHand, role: .farmer, lastPlayed: [], bidScore: 0),
                .left: PlayerState(hand: [card(.seven), card(.eight), card(.nine), card(.ten)], role: .landlord, lastPlayed: enemyLowPair.cards, bidScore: 0),
                .right: PlayerState(hand: [], role: .farmer, lastPlayed: [], bidScore: 0)
            ],
            landlord: .left,
            currentTurn: .bottom,
            lastPlay: enemyLowPair,
            lastPlayOwner: .left,
            enemyControlStreak: 0
        )
        assert(ai.choosePlay(for: .bottom, in: preserveBombSnapshot, allowRandom: false) == .pass)

        let leadSuggestions = ai.suggestedPlays(for: .bottom, in: snapshot)
        assert(leadSuggestions.count >= 4, "Player hints should offer multiple lead suggestions")
        assert(leadSuggestions.allSatisfy { RuleEngine.analyze($0.cards) != nil })

        let enemySingle = RuleEngine.analyze([card(.queen)])!
        let responseSnapshot = AISnapshot(
            players: [
                .bottom: PlayerState(hand: [card(.king), card(.ace), card(.two), card(.smallJoker, .joker)], role: .farmer, lastPlayed: [], bidScore: 0),
                .left: PlayerState(hand: [], role: .landlord, lastPlayed: enemySingle.cards, bidScore: 0),
                .right: PlayerState(hand: [], role: .farmer, lastPlayed: [], bidScore: 0)
            ],
            landlord: .left,
            currentTurn: .bottom,
            lastPlay: enemySingle,
            lastPlayOwner: .left,
            enemyControlStreak: 0
        )
        let responseSuggestions = ai.suggestedPlays(for: .bottom, in: responseSnapshot)
        assert(responseSuggestions.count == 4)
        assert(responseSuggestions.allSatisfy { RuleEngine.canBeat($0, previous: enemySingle) })

        let teammateHighSingle = RuleEngine.analyze([card(.jack)])!
        let teammateHighSnapshot = AISnapshot(
            players: [
                .bottom: PlayerState(hand: [card(.queen), card(.king), card(.ace)], role: .farmer, lastPlayed: [], bidScore: 0),
                .left: PlayerState(hand: [], role: .landlord, lastPlayed: [], bidScore: 0),
                .right: PlayerState(hand: [], role: .farmer, lastPlayed: teammateHighSingle.cards, bidScore: 0)
            ],
            landlord: .left,
            currentTurn: .bottom,
            lastPlay: teammateHighSingle,
            lastPlayOwner: .right,
            enemyControlStreak: 0
        )
        assert(ai.suggestedPlays(for: .bottom, in: teammateHighSnapshot).isEmpty)
        let humanTeamResponseSuggestions = ai.suggestedPlays(for: .bottom, in: teammateHighSnapshot, respectTeamStrategy: false)
        assert(humanTeamResponseSuggestions.count == 3)
        assert(humanTeamResponseSuggestions.allSatisfy { RuleEngine.canBeat($0, previous: teammateHighSingle) })

        let unbeatableSingle = RuleEngine.analyze([card(.ace)])!
        let noResponseSnapshot = AISnapshot(
            players: [
                .bottom: PlayerState(hand: [card(.three), card(.four), card(.five)], role: .farmer, lastPlayed: [], bidScore: 0),
                .left: PlayerState(hand: [], role: .landlord, lastPlayed: unbeatableSingle.cards, bidScore: 0),
                .right: PlayerState(hand: [], role: .farmer, lastPlayed: [], bidScore: 0)
            ],
            landlord: .left,
            currentTurn: .bottom,
            lastPlay: unbeatableSingle,
            lastPlayOwner: .left,
            enemyControlStreak: 0
        )
        assert(ai.suggestedPlays(for: .bottom, in: noResponseSnapshot).isEmpty)

        print("Rules smoke test passed")
    }
}
