import Foundation

@main
struct PreviewStateSmokeTest {
    @MainActor
    static func main() {
        let bidding = GameStore.previewBidding()
        assert(bidding.phase == .bidding)
        assert(bidding.biddingSeat == .bottom)
        assert(bidding.landlord == nil)
        assert(bidding.bottomCards.count == 3)
        assert(bidding.humanHand.count == 17)
        assert(bidding.message.contains("新一局"))

        let playing = GameStore.previewPlaying()
        assert(playing.phase == .playing)
        assert(playing.landlord == .left)
        assert(playing.currentTurn == .bottom)
        assert(playing.bottomCards.count == 3)
        assert(playing.lastPlayOwner == .left)
        assert(playing.lastPlay?.kind == .pair)
        assert(playing.players[.right]?.didPass == true)
        assert(playing.pendingPlaySummary.contains("左侧AI"))

        let settlement = GameStore.previewSettlement()
        if case .finished(let result) = settlement.phase {
            assert(result.contains("农民获胜"))
        } else {
            assertionFailure("Settlement preview should be finished")
        }
        assert(settlement.lastSettlement?.title == "农民胜利")
        assert(settlement.lastSettlement?.landlord == .left)
        assert(settlement.lastSettlement?.multiplier == 4)
        assert(settlement.lastSettlement?.deltas[.left] == -800)

        print("Preview state smoke test passed")
    }
}
