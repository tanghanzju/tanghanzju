import Foundation
import SwiftUI

@MainActor
final class GameStore: ObservableObject {
    @Published var players: [Seat: PlayerState] = [:]
    @Published var landlord: Seat?
    @Published var currentTurn: Seat = .bottom
    @Published var phase: GamePhase = .bidding
    @Published var bottomCards: [Card] = []
    @Published var lastPlay: Play?
    @Published var lastPlayOwner: Seat?
    @Published var selectedCardIDs: Set<String> = []
    @Published var message: String = "叫地主吗？"
    @Published var biddingSeat: Seat = .bottom
    @Published var highBidder: Seat?
    @Published var highestBid: Int = 0
    @Published var bidsMade: Int = 0
    @Published var passCount: Int = 0
    @Published var enemyControlStreaks: [Seat: Int] = [.bottom: 0, .left: 0, .right: 0]
    @Published var lastControlOwner: Seat?
    @Published var scores: [Seat: Int] = [.bottom: 0, .left: 0, .right: 0]
    @Published var lastSettlement: Settlement?
    @Published var hintCursor: Int = 0
    @Published var gameVersion: Int = 0
    @Published var handSortDescending: Bool = true
    @Published var multiplier: Int = 1

    private let ai = AIPlayer()
    private var scheduledAIActionKey: String?

    init() {
        loadLocalProgress()
        newGame()
    }

    var humanHand: [Card] { players[.bottom]?.hand ?? [] }
    var selectedCards: [Card] { humanHand.filter { selectedCardIDs.contains($0.id) } }
    var currentPrompt: String { currentTurn == .bottom ? "轮到你出牌" : "\(currentTurn.name)思考中" }
    var canPass: Bool { lastPlay != nil && lastPlayOwner != .bottom }
    var pendingPlaySummary: String {
        guard let lastPlay else { return "自由出牌" }
        if let lastPlayOwner {
            return "待压：\(lastPlayOwner.name)的\(lastPlay.kind.title)"
        }
        return "待压：\(lastPlay.kind.title)"
    }
    var selectedPlay: Play? { RuleEngine.analyze(selectedCards) }
    var canPlaySelection: Bool {
        guard currentTurn == .bottom, case .playing = phase, let selectedPlay else { return false }
        return RuleEngine.canBeat(selectedPlay, previous: effectivePrevious(for: .bottom))
    }
    var humanPlayableSuggestions: [Play] {
        guard case .playing = phase, currentTurn == .bottom else { return [] }
        return ai.suggestedPlays(for: .bottom, in: snapshot(), respectTeamStrategy: false)
    }
    var humanCanBeatCurrentPlay: Bool {
        lastPlay == nil || !humanPlayableSuggestions.isEmpty
    }
    var passButtonTitle: String {
        humanCanBeatCurrentPlay ? "不出" : "要不起"
    }
    var biddingSummary: String {
        if let highBidder {
            return "当前最高：\(highBidder.name) \(highestBid) 分"
        }
        return "当前还无人叫分"
    }
    var selectionHint: String {
        guard case .playing = phase else { return "叫地主阶段" }
        guard currentTurn == .bottom else { return "等待 \(currentTurn.name) 出牌" }
        if lastPlay != nil && humanPlayableSuggestions.isEmpty {
            return "要不起，可以不出"
        }
        guard !selectedCards.isEmpty else { return "未选择手牌" }
        guard let selectedPlay else { return "当前选择不成牌型" }
        if RuleEngine.canBeat(selectedPlay, previous: effectivePrevious(for: .bottom)) {
            return "\(selectedPlay.kind.title)，可以出"
        }
        return "\(selectedPlay.kind.title)，压不过"
    }

    func newGame(message openingMessage: String = "新一局开始，先决定地主。") {
        gameVersion += 1
        var deck = RuleEngine.deck().shuffled()
        scheduledAIActionKey = nil
        players = [.bottom: PlayerState(), .left: PlayerState(), .right: PlayerState()]
        for _ in 0..<17 {
            for seat in Seat.allCases {
                players[seat]?.hand.append(deck.removeFirst())
            }
        }
        for seat in Seat.allCases {
            players[seat]?.hand = RuleEngine.sorted(players[seat]?.hand ?? [])
            players[seat]?.lastPlayed = []
            players[seat]?.didPass = false
            players[seat]?.bidScore = 0
            players[seat]?.role = .farmer
        }
        applyHumanHandSort()
        bottomCards = RuleEngine.sorted(Array(deck.prefix(3)))
        landlord = nil
        phase = .bidding
        biddingSeat = .bottom
        highBidder = nil
        highestBid = 0
        bidsMade = 0
        passCount = 0
        multiplier = 1
        currentTurn = .bottom
        lastPlay = nil
        lastPlayOwner = nil
        lastControlOwner = nil
        selectedCardIDs = []
        hintCursor = 0
        enemyControlStreaks = [.bottom: 0, .left: 0, .right: 0]
        lastSettlement = nil
        message = openingMessage
    }

    func bid(_ score: Int) {
        guard phase == .bidding, biddingSeat == .bottom else { return }
        recordBid(seat: .bottom, score: score)
        advanceBid()
    }

    func toggle(_ card: Card) {
        guard phase == .playing, currentTurn == .bottom else { return }
        if selectedCardIDs.contains(card.id) {
            selectedCardIDs.remove(card.id)
        } else {
            selectedCardIDs.insert(card.id)
        }
        hintCursor = 0
    }

    func clearSelection() {
        selectedCardIDs = []
        hintCursor = 0
    }

    func toggleHandSort() {
        handSortDescending.toggle()
        saveLocalProgress()
        applyHumanHandSort()
    }

    func resetScores() {
        scores = [.bottom: 0, .left: 0, .right: 0]
        if let settlement = lastSettlement {
            lastSettlement = Settlement(
                title: settlement.title,
                landlord: settlement.landlord,
                multiplier: settlement.multiplier,
                deltas: settlement.deltas,
                scores: scores
            )
        }
        saveLocalProgress()
    }

    func playSelected() {
        guard phase == .playing, currentTurn == .bottom else { return }
        guard let play = RuleEngine.analyze(selectedCards) else {
            message = "这组牌型不成立。"
            return
        }
        guard RuleEngine.canBeat(play, previous: effectivePrevious(for: .bottom)) else {
            message = "压不过上一手。"
            return
        }
        commit(play, by: .bottom)
    }

    func pass() {
        guard phase == .playing, currentTurn == .bottom, canPass else { return }
        commitPass(by: .bottom)
    }

    func hint() {
        guard phase == .playing, currentTurn == .bottom else { return }
        let suggestions = humanPlayableSuggestions
        if let chosen = suggestions[safe: hintCursor % max(suggestions.count, 1)] {
            selectedCardIDs = Set(chosen.cards.map(\.id))
            hintCursor += 1
            message = "提示：\(chosen.kind.title)（\(hintCursor)/\(suggestions.count)）"
        } else {
            selectedCardIDs = []
            hintCursor = 0
            message = "没有合适的牌，可以不出。"
        }
    }

    func runAIsIfNeeded() {
        guard case .playing = phase, currentTurn != .bottom else {
            if case .bidding = phase, biddingSeat != .bottom { runAIBidIfNeeded() }
            return
        }
        let seat = currentTurn
        let version = gameVersion
        let key = aiActionKey(prefix: "play", seat: seat)
        guard scheduledAIActionKey != key else { return }
        scheduledAIActionKey = key
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            guard self.scheduledAIActionKey == key else { return }
            self.scheduledAIActionKey = nil
            guard self.gameVersion == version, self.currentTurn == seat, case .playing = self.phase else { return }
            if let decision = self.ai.choosePlay(for: seat, in: self.snapshot(), allowRandom: true) {
                switch decision {
                case .play(let play): self.commit(play, by: seat)
                case .pass: self.commitPass(by: seat)
                }
            } else {
                self.commitPass(by: seat)
            }
        }
    }

    private func runAIBidIfNeeded() {
        let seat = biddingSeat
        let version = gameVersion
        let key = aiActionKey(prefix: "bid", seat: seat)
        guard scheduledAIActionKey != key else { return }
        scheduledAIActionKey = key
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard self.scheduledAIActionKey == key else { return }
            self.scheduledAIActionKey = nil
            guard self.gameVersion == version, self.biddingSeat == seat, self.phase == .bidding else { return }
            let score = self.ai.bidScore(for: self.players[seat]?.hand ?? [], currentHighest: self.highestBid)
            self.recordBid(seat: seat, score: score)
            self.advanceBid()
        }
    }

    private func aiActionKey(prefix: String, seat: Seat) -> String {
        let lastPlayID = lastPlay?.cards.map(\.id).sorted().joined(separator: ",") ?? "none"
        let handCount = players[seat]?.hand.count ?? 0
        return "\(prefix)-v\(gameVersion)-seat\(seat.rawValue)-bid\(bidsMade)-turn\(currentTurn.rawValue)-bidding\(biddingSeat.rawValue)-hand\(handCount)-last\(lastPlayOwner?.rawValue ?? -1)-\(lastPlayID)"
    }

    private func recordBid(seat: Seat, score: Int) {
        players[seat]?.bidScore = score
        bidsMade += 1
        if score > highestBid {
            highestBid = score
            highBidder = seat
            passCount = 0
            message = "\(seat.name)叫 \(score) 分"
        } else {
            passCount += 1
            message = "\(seat.name)不叫"
        }
    }

    private func advanceBid() {
        if bidsMade >= 3 && highBidder == nil {
            newGame(message: "无人叫地主，重新发牌。")
            return
        }
        if highestBid == 3 || bidsMade >= 3 || passCount >= 3 {
            startPlaying()
            return
        }
        biddingSeat = biddingSeat.next
        runAIsIfNeeded()
    }

    private func startPlaying() {
        let chosenLandlord = highBidder ?? Seat.allCases.max { ai.handStrength(players[$0]?.hand ?? []) < ai.handStrength(players[$1]?.hand ?? []) } ?? .bottom
        landlord = chosenLandlord
        for seat in Seat.allCases {
            players[seat]?.role = seat == chosenLandlord ? .landlord : .farmer
        }
        var landlordHand = players[chosenLandlord]?.hand ?? []
        landlordHand.append(contentsOf: bottomCards)
        players[chosenLandlord]?.hand = RuleEngine.sorted(landlordHand)
        if chosenLandlord == .bottom {
            applyHumanHandSort()
        }
        phase = .playing
        currentTurn = chosenLandlord
        multiplier = max(1, highestBid)
        message = "\(chosenLandlord.name)成为地主，地主先出。"
        runAIsIfNeeded()
    }

    private func effectivePrevious(for seat: Seat) -> Play? {
        guard lastPlayOwner != seat else { return nil }
        return lastPlay
    }

    private func commit(_ play: Play, by seat: Seat) {
        let hand = players[seat]?.hand ?? []
        players[seat]?.hand = RuleEngine.remove(play.cards, from: hand)
        for playerSeat in Seat.allCases {
            players[playerSeat]?.lastPlayed = playerSeat == seat ? play.cards : []
            players[playerSeat]?.didPass = false
        }
        selectedCardIDs = []
        hintCursor = 0
        lastPlay = play
        lastPlayOwner = seat
        if play.kind == .bomb || play.kind == .jokerBomb {
            multiplier *= 2
        }
        message = "\(seat.name)出了 \(play.kind.title)"

        if players[seat]?.hand.isEmpty == true {
            finish(winner: seat)
            return
        }
        currentTurn = seat.next
        runAIsIfNeeded()
    }

    private func commitPass(by seat: Seat) {
        players[seat]?.lastPlayed = []
        players[seat]?.didPass = true
        selectedCardIDs = []
        hintCursor = 0
        message = "\(seat.name)不出"
        let next = seat.next
        if next == lastPlayOwner {
            currentTurn = next
            lastPlay = nil
            for playerSeat in Seat.allCases {
                players[playerSeat]?.lastPlayed = []
                players[playerSeat]?.didPass = false
            }
            if let owner = lastPlayOwner {
                updateControl(owner: owner)
            }
            message = "\(next.name)获得牌权"
        } else {
            currentTurn = next
        }
        runAIsIfNeeded()
    }

    private func updateControl(owner: Seat) {
        for seat in Seat.allCases {
            if isEnemy(owner, of: seat) {
                if let lastControlOwner, isEnemy(lastControlOwner, of: seat) {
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

    private func finish(winner: Seat) {
        let landlordWon = winner == landlord
        let result: String
        if landlordWon {
            result = "地主 \(winner.name) 获胜"
        } else {
            result = "农民获胜，\(winner.name)率先出完"
        }
        settle(landlordWon: landlordWon)
        phase = .finished(result)
        message = result
    }

    private func settle(landlordWon: Bool) {
        guard let landlord else { return }
        let baseScore = 100 * multiplier
        var deltas: [Seat: Int] = [:]
        for seat in Seat.allCases {
            let delta: Int
            if seat == landlord {
                delta = landlordWon ? baseScore * 2 : -baseScore * 2
            } else {
                delta = landlordWon ? -baseScore : baseScore
            }
            scores[seat, default: 0] += delta
            deltas[seat] = delta
        }
        saveLocalProgress()
        lastSettlement = Settlement(
            title: landlordWon ? "地主胜利" : "农民胜利",
            landlord: landlord,
            multiplier: multiplier,
            deltas: deltas,
            scores: scores
        )
    }

    private func applyHumanHandSort() {
        let sorted = RuleEngine.sorted(players[.bottom]?.hand ?? [])
        players[.bottom]?.hand = handSortDescending ? Array(sorted.reversed()) : sorted
    }

    private func loadLocalProgress() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: StorageKey.handSortDescending) != nil {
            handSortDescending = defaults.bool(forKey: StorageKey.handSortDescending)
        } else {
            handSortDescending = true
        }
        for seat in Seat.allCases {
            let key = StorageKey.scorePrefix + "\(seat.rawValue)"
            if defaults.object(forKey: key) != nil {
                scores[seat] = defaults.integer(forKey: key)
            }
        }
    }

    private func saveLocalProgress() {
        let defaults = UserDefaults.standard
        defaults.set(handSortDescending, forKey: StorageKey.handSortDescending)
        for seat in Seat.allCases {
            defaults.set(scores[seat, default: 0], forKey: StorageKey.scorePrefix + "\(seat.rawValue)")
        }
    }

    private func isEnemy(_ a: Seat, of b: Seat) -> Bool {
        !RuleEngine.isSameTeam(a, b, landlord: landlord)
    }

    func snapshot() -> AISnapshot {
        AISnapshot(
            players: players,
            landlord: landlord,
            currentTurn: currentTurn,
            lastPlay: effectivePrevious(for: currentTurn),
            lastPlayOwner: lastPlayOwner,
            enemyControlStreak: enemyControlStreaks[currentTurn, default: 0]
        )
    }
}

private enum StorageKey {
    static let handSortDescending = "skill_doudizhu_hand_sort_descending"
    static let scorePrefix = "skill_doudizhu_score_"
}

struct Settlement: Equatable {
    let title: String
    let landlord: Seat
    let multiplier: Int
    let deltas: [Seat: Int]
    let scores: [Seat: Int]
}

struct AISnapshot {
    let players: [Seat: PlayerState]
    let landlord: Seat?
    let currentTurn: Seat
    let lastPlay: Play?
    let lastPlayOwner: Seat?
    let enemyControlStreak: Int

    func isTeammate(_ seat: Seat, of other: Seat) -> Bool {
        RuleEngine.isSameTeam(seat, other, landlord: landlord)
    }
}

extension GameStore {
    static func previewBidding() -> GameStore {
        let store = GameStore()
        store.players[.bottom]?.hand = displaySorted([
            previewCard(.three), previewCard(.four), previewCard(.five), previewCard(.six), previewCard(.seven),
            previewCard(.eight), previewCard(.nine), previewCard(.ten), previewCard(.jack), previewCard(.queen),
            previewCard(.queen, .heart), previewCard(.king), previewCard(.ace), previewCard(.ace, .heart),
            previewCard(.two), previewCard(.smallJoker, .joker), previewCard(.bigJoker, .joker)
        ])
        store.players[.left]?.hand = Array(repeating: previewCard(.three, .heart), count: 17)
        store.players[.right]?.hand = Array(repeating: previewCard(.four, .heart), count: 17)
        store.bottomCards = [previewCard(.two, .heart), previewCard(.king, .heart), previewCard(.nine, .heart)]
        store.phase = .bidding
        store.biddingSeat = .bottom
        store.highestBid = 0
        store.highBidder = nil
        store.message = "新一局开始，先决定地主。"
        return store
    }

    static func previewPlaying() -> GameStore {
        let store = GameStore()
        store.landlord = .left
        store.phase = .playing
        store.currentTurn = .bottom
        store.bottomCards = [previewCard(.two, .heart), previewCard(.king, .heart), previewCard(.nine, .heart)]
        store.multiplier = 2
        store.message = "左侧AI出了 对子"
        store.players = [
            .bottom: PlayerState(
                hand: displaySorted([
                    previewCard(.three), previewCard(.three, .heart), previewCard(.five), previewCard(.six), previewCard(.seven),
                    previewCard(.eight), previewCard(.nine), previewCard(.ten), previewCard(.jack), previewCard(.queen),
                    previewCard(.king), previewCard(.ace), previewCard(.two), previewCard(.smallJoker, .joker)
                ]),
                role: .farmer
            ),
            .left: PlayerState(
                hand: Array(repeating: previewCard(.five, .heart), count: 2),
                role: .landlord,
                lastPlayed: [previewCard(.queen), previewCard(.queen, .heart)]
            ),
            .right: PlayerState(
                hand: Array(repeating: previewCard(.six, .heart), count: 8),
                role: .farmer,
                didPass: true
            )
        ]
        store.lastPlay = RuleEngine.analyze([previewCard(.queen), previewCard(.queen, .heart)])
        store.lastPlayOwner = .left
        return store
    }

    static func previewSettlement() -> GameStore {
        let store = previewPlaying()
        store.phase = .finished("农民获胜，你率先出完")
        store.message = "农民获胜，你率先出完"
        store.multiplier = 4
        store.lastSettlement = Settlement(
            title: "农民胜利",
            landlord: .left,
            multiplier: 4,
            deltas: [.bottom: 400, .left: -800, .right: 400],
            scores: [.bottom: 1200, .left: -1800, .right: 600]
        )
        return store
    }

    private static func previewCard(_ rank: Rank, _ suit: Suit = .spade) -> Card {
        RuleEngine.deck().first { $0.rank == rank && $0.suit == suit } ?? Card(id: "preview-\(rank.rawValue)-\(suit.rawValue)", rank: rank, suit: suit)
    }

    private static func displaySorted(_ cards: [Card]) -> [Card] {
        Array(RuleEngine.sorted(cards).reversed())
    }
}
