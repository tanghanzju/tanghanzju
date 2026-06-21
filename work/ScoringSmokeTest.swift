import Foundation

@main
struct ScoringSmokeTest {
    static func main() {
        let landlordWin = deltas(landlord: .left, landlordWon: true, multiplier: 1)
        assert(landlordWin[.left] == 200)
        assert(landlordWin[.bottom] == -100)
        assert(landlordWin[.right] == -100)
        assert(landlordWin.values.reduce(0, +) == 0)

        let farmersWin = deltas(landlord: .left, landlordWon: false, multiplier: 1)
        assert(farmersWin[.left] == -200)
        assert(farmersWin[.bottom] == 100)
        assert(farmersWin[.right] == 100)
        assert(farmersWin.values.reduce(0, +) == 0)

        let doubledFarmersWin = deltas(landlord: .left, landlordWon: false, multiplier: 4)
        assert(doubledFarmersWin[.left] == -800)
        assert(doubledFarmersWin[.bottom] == 400)
        assert(doubledFarmersWin[.right] == 400)
        assert(doubledFarmersWin.values.reduce(0, +) == 0)

        print("Scoring smoke test passed")
    }

    private static func deltas(landlord: Seat, landlordWon: Bool, multiplier: Int) -> [Seat: Int] {
        let baseScore = 100 * multiplier
        var result: [Seat: Int] = [:]
        for seat in Seat.allCases {
            if seat == landlord {
                result[seat] = landlordWon ? baseScore * 2 : -baseScore * 2
            } else {
                result[seat] = landlordWon ? -baseScore : baseScore
            }
        }
        return result
    }
}
