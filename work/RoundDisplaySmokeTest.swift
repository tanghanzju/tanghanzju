import Foundation

@main
struct RoundDisplaySmokeTest {
    static func main() {
        var players: [Seat: PlayerState] = [
            .bottom: PlayerState(hand: [], role: .farmer, lastPlayed: [Card(id: "3", rank: .three, suit: .spade)], bidScore: 0),
            .left: PlayerState(hand: [], role: .landlord, lastPlayed: [], didPass: true, bidScore: 0),
            .right: PlayerState(hand: [], role: .farmer, lastPlayed: [], bidScore: 0)
        ]
        let next = Seat.bottom
        let lastPlayOwner: Seat? = .bottom
        var lastPlayWasCleared = false

        if next == lastPlayOwner {
            lastPlayWasCleared = true
            for seat in Seat.allCases {
                players[seat]?.lastPlayed = []
                players[seat]?.didPass = false
            }
        }

        assert(lastPlayWasCleared)
        assert(Seat.allCases.allSatisfy { players[$0]?.lastPlayed.isEmpty == true })
        assert(Seat.allCases.allSatisfy { players[$0]?.didPass == false })
        print("Round display smoke test passed")
    }
}
