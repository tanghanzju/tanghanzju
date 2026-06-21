import Foundation

@main
struct AutoGameSmokeTest {
    static func main() {
        for index in 1...60 {
            let result = runGame(seedLabel: index)
            assert(result.finished, "Auto game \(index) did not finish in \(result.turns) turns")
            assert(result.turns < 500, "Auto game \(index) took too many turns: \(result.turns)")
        }
        print("Auto game smoke test passed")
    }

    private static func runGame(seedLabel: Int) -> (finished: Bool, turns: Int) {
        let ai = AIPlayer()
        var deck = RuleEngine.deck().shuffled()
        var players: [Seat: PlayerState] = [.bottom: PlayerState(), .left: PlayerState(), .right: PlayerState()]
        for _ in 0..<17 {
            for seat in Seat.allCases {
                players[seat]?.hand.append(deck.removeFirst())
            }
        }
        let bottomCards = Array(deck.prefix(3))
        let landlord = Seat.allCases.max {
            ai.handStrength(players[$0]?.hand ?? []) < ai.handStrength(players[$1]?.hand ?? [])
        } ?? .bottom
        for seat in Seat.allCases {
            players[seat]?.role = seat == landlord ? .landlord : .farmer
            let hand = players[seat]?.hand ?? []
            players[seat]?.hand = RuleEngine.sorted(hand)
        }
        var landlordHand = players[landlord]?.hand ?? []
        landlordHand.append(contentsOf: bottomCards)
        players[landlord]?.hand = RuleEngine.sorted(landlordHand)

        var currentTurn = landlord
        var lastPlay: Play?
        var lastPlayOwner: Seat?
        var lastControlOwner: Seat?
        var enemyControlStreaks: [Seat: Int] = [.bottom: 0, .left: 0, .right: 0]
        var turns = 0

        while turns < 500 {
            turns += 1
            let snapshot = AISnapshot(
                players: players,
                landlord: landlord,
                currentTurn: currentTurn,
                lastPlay: lastPlayOwner == currentTurn ? nil : lastPlay,
                lastPlayOwner: lastPlayOwner,
                enemyControlStreak: enemyControlStreaks[currentTurn, default: 0]
            )
            let decision = ai.choosePlay(for: currentTurn, in: snapshot, allowRandom: true) ?? .pass

            switch decision {
            case .play(let play):
                assert(RuleEngine.canBeat(play, previous: snapshot.lastPlay), "Illegal AI play in smoke test \(seedLabel)")
                let hand = players[currentTurn]?.hand ?? []
                players[currentTurn]?.hand = RuleEngine.remove(play.cards, from: hand)
                lastPlay = play
                lastPlayOwner = currentTurn
                if players[currentTurn]?.hand.isEmpty == true {
                    return (true, turns)
                }
                currentTurn = currentTurn.next
            case .pass:
                let next = currentTurn.next
                if next == lastPlayOwner {
                    currentTurn = next
                    lastPlay = nil
                    if let owner = lastPlayOwner {
                        updateControl(owner: owner, landlord: landlord, lastControlOwner: &lastControlOwner, enemyControlStreaks: &enemyControlStreaks)
                    }
                } else {
                    currentTurn = next
                }
            }
        }
        return (false, turns)
    }

    private static func updateControl(owner: Seat, landlord: Seat, lastControlOwner: inout Seat?, enemyControlStreaks: inout [Seat: Int]) {
        for seat in Seat.allCases {
            let ownerIsEnemy = !RuleEngine.isSameTeam(owner, seat, landlord: landlord)
            if ownerIsEnemy {
                if let lastControlOwner, !RuleEngine.isSameTeam(lastControlOwner, seat, landlord: landlord) {
                    enemyControlStreaks[seat, default: 0] += 1
                } else {
                    enemyControlStreaks[seat] = 1
                }
            } else {
                enemyControlStreaks[seat] = 0
            }
        }
        lastControlOwner = owner
    }
}
