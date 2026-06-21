import Foundation

@main
struct LayoutSmokeTest {
    static func main() {
        let landscapeSizes: [(width: Double, height: Double)] = [
            (667, 375),
            (736, 414),
            (812, 375),
            (844, 390),
            (852, 393),
            (896, 414),
            (932, 430)
        ]
        for size in landscapeSizes {
            let width = size.width
            let height = size.height
            let safeAreaHorizontal = width >= 812 ? 88.0 : 0.0
            let layoutWidth = width - safeAreaHorizontal
            let compact = width < 760 || height <= 430
            let tiny = height <= 380
            let horizontalPadding = compact ? 16.0 : 28.0
            let verticalPadding = compact ? 10.0 : 16.0
            let tableSpacing = compact ? 16.0 : 24.0
            let sideWidth = max(compact ? 82.0 : 92.0, min(compact ? 118.0 : 148.0, layoutWidth * (compact ? 0.13 : 0.15)))
            let centerWidth = layoutWidth - horizontalPadding - tableSpacing - sideWidth * 2
            let requiredSideHeader = compact ? 76.0 : 104.0
            assert(sideWidth >= requiredSideHeader, "Side panel \(width)x\(height) is too narrow: side \(sideWidth), required \(requiredSideHeader)")

            let pileWidth = compact ? 86.0 : 120.0
            let turnBadge = compact ? 112.0 : 150.0
            let centerSpacing = compact ? 16.0 : 48.0
            let centerPadding = compact ? 16.0 : 28.0
            let requiredWidth = pileWidth * 2 + turnBadge + centerSpacing + centerPadding
            assert(centerWidth >= requiredWidth, "Landscape width \(width)x\(height) is too narrow: center \(centerWidth), required \(requiredWidth)")

            let topTitle = compact ? 72.0 : 92.0
            let versionBadge = compact ? 34.0 : 62.0
            let helpButton = compact ? 24.0 : 28.0
            let bottomCards = compact ? 98.0 : 122.0
            let multiplier = compact ? 62.0 : 72.0
            let score = compact ? 68.0 : 82.0
            let newGame = 58.0
            let topSpacing = 72.0
            let requiredTopBar = topTitle + versionBadge + helpButton + bottomCards + multiplier + score + newGame + topSpacing
            assert(layoutWidth - horizontalPadding >= requiredTopBar, "Top bar \(width)x\(height) is too narrow: available \(layoutWidth - horizontalPadding), required \(requiredTopBar)")

            let settlementCards = compact ? 82.0 * 3 + 8.0 * 2 : 110.0 * 3 + 14.0 * 2
            let settlementPadding = compact ? 28.0 : 40.0
            let settlementHorizontalMargins = 48.0
            let requiredSettlementWidth = settlementCards + settlementPadding + settlementHorizontalMargins
            assert(layoutWidth >= requiredSettlementWidth, "Settlement \(width)x\(height) is too narrow: available \(layoutWidth), required \(requiredSettlementWidth)")

            let topBarHeight = tiny ? 30.0 : (compact ? 34.0 : 42.0)
            let playerAreaHeight = tiny ? 128.0 : (compact ? 145.0 : 184.0)
            let availableCenterHeight = height - verticalPadding - topBarHeight - playerAreaHeight
            let requiredCenterHeight = compact ? 195.0 : 246.0
            assert(availableCenterHeight >= requiredCenterHeight, "Landscape height \(width)x\(height) is too short: center \(availableCenterHeight), required \(requiredCenterHeight)")

            let settlementHeight = compact ? 244.0 : 296.0
            assert(height >= settlementHeight, "Settlement \(width)x\(height) is too tall: height \(height), required \(settlementHeight)")

            let playerHeaderPadding = compact ? 16.0 : 24.0
            let avatar = 42.0
            let titleAndHint = compact ? 150.0 : 190.0
            let sortButton = compact ? 56.0 : 68.0
            let remaining = compact ? 58.0 : 72.0
            let playerHeaderSpacing = 28.0
            let requiredPlayerHeader = playerHeaderPadding + avatar + titleAndHint + sortButton + remaining + playerHeaderSpacing
            assert(layoutWidth - horizontalPadding >= requiredPlayerHeader, "Player header \(width)x\(height) is too narrow: available \(layoutWidth - horizontalPadding), required \(requiredPlayerHeader)")
        }
        print("Layout smoke test passed")
    }
}
