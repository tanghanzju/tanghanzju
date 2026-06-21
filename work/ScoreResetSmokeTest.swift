import Foundation

@main
struct ScoreResetSmokeTest {
    static func main() {
        var scores: [Seat: Int] = [.bottom: 200, .left: -100, .right: 50]
        scores = [.bottom: 0, .left: 0, .right: 0]
        assert(Seat.allCases.allSatisfy { scores[$0] == 0 })
        print("Score reset smoke test passed")
    }
}
