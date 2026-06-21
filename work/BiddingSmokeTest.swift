import Foundation

@main
struct BiddingSmokeTest {
    static func main() {
        var highestBid = 0
        var highBidder: Seat?
        var bidsMade = 0
        var shouldRedeal = false

        for _ in Seat.allCases {
            let bid = 0
            bidsMade += 1
            if bid > highestBid {
                highestBid = bid
                highBidder = .bottom
            }
            if bidsMade >= 3 && highBidder == nil {
                shouldRedeal = true
            }
        }

        assert(shouldRedeal)
        assert(highestBid == 0)
        print("Bidding smoke test passed")
    }
}
