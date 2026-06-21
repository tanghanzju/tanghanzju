import Foundation

struct AIPlayer {
    func handStrength(_ hand: [Card]) -> Int {
        let groups = Dictionary(grouping: hand, by: \.rank)
        var score = 0
        score += groups[.bigJoker]?.count == 1 ? 5 : 0
        score += groups[.smallJoker]?.count == 1 ? 4 : 0
        score += (groups[.two]?.count ?? 0) * 3
        score += (groups[.ace]?.count ?? 0) * 2
        score += groups.values.filter { $0.count == 4 }.count * 7
        score += longestStraight(in: hand).count >= 5 ? 2 : 0
        let singles = groups.values.filter { $0.count == 1 }.count
        score -= max(0, singles - 5)
        return score
    }

    func bidScore(for hand: [Card], currentHighest: Int) -> Int {
        let strength = handStrength(hand) + Int.random(in: -1...1)
        let desired: Int
        if strength >= 15 { desired = 3 }
        else if strength >= 12 { desired = 2 }
        else if strength >= 9 { desired = 1 }
        else { desired = 0 }
        return desired > currentHighest ? desired : 0
    }

    func choosePlay(for seat: Seat, in snapshot: AISnapshot, allowRandom: Bool) -> PlayDecision? {
        let hand = snapshot.players[seat]?.hand ?? []
        guard !hand.isEmpty else { return nil }
        if let previous = snapshot.lastPlay, let owner = snapshot.lastPlayOwner {
            if snapshot.isTeammate(owner, of: seat) {
                return respondToTeammate(previous, hand: hand, allowRandom: allowRandom)
            }
            return respondToEnemy(previous, hand: hand, snapshot: snapshot, allowRandom: allowRandom)
        }
        return .play(leadPlay(hand))
    }

    func suggestedPlays(for seat: Seat, in snapshot: AISnapshot, respectTeamStrategy: Bool = true) -> [Play] {
        let hand = snapshot.players[seat]?.hand ?? []
        guard !hand.isEmpty else { return [] }
        if let previous = snapshot.lastPlay, let owner = snapshot.lastPlayOwner {
            if respectTeamStrategy && snapshot.isTeammate(owner, of: seat) {
                guard case .single = previous.kind, previous.mainRank.rawValue <= Rank.ten.rawValue else { return [] }
                return legalSingles(beating: previous, hand: hand, avoidHighCards: true)
            }
            var plays = candidates(for: previous.kind, hand: hand)
                .compactMap(RuleEngine.analyze)
                .filter { RuleEngine.canBeat($0, previous: previous) }
            plays.append(contentsOf: bombSuggestions(hand: hand, previous: previous, includeJokerBomb: true))
            return uniqueSorted(plays)
        }
        return leadSuggestions(hand: hand)
    }

    private func respondToTeammate(_ previous: Play, hand: [Card], allowRandom: Bool) -> PlayDecision {
        guard case .single = previous.kind, previous.mainRank.rawValue <= Rank.ten.rawValue else { return .pass }
        if allowRandom && Int.random(in: 1...100) > 70 { return .pass }
        if let play = singleBeating(previous, hand: handWithoutBombRanks(hand), avoidHighCards: true) {
            return .play(play)
        }
        return .pass
    }

    private func respondToEnemy(_ previous: Play, hand: [Card], snapshot: AISnapshot, allowRandom: Bool) -> PlayDecision {
        if let play = sameTypeBeating(previous, hand: hand) {
            if !allowRandom || snapshot.enemyControlStreak >= 2 || Int.random(in: 1...100) <= 90 {
                return .play(play)
            }
        }
        if shouldBomb(previous: previous, hand: hand, snapshot: snapshot),
           let bomb = smallestBomb(hand: hand, beating: previous) {
            if !allowRandom || snapshot.enemyControlStreak >= 3 || Int.random(in: 1...100) <= 80 {
                return .play(bomb)
            }
        }
        if shouldUseJokerBomb(snapshot: snapshot), let jokerBomb = jokerBomb(hand: hand) {
            return .play(jokerBomb)
        }
        return .pass
    }

    private func leadPlay(_ hand: [Card]) -> Play {
        if let all = RuleEngine.analyze(hand) { return all }
        if let straight = longestStraight(in: hand).firstPlay { return straight }
        if let pairs = longestConsecutivePairs(in: hand).firstPlay { return pairs }
        if let airplane = smallestAirplane(in: hand) { return airplane }
        if let triple = smallestTriplePlay(in: hand) { return triple }
        if let pair = smallestGroup(in: hand, count: 2).flatMap({ RuleEngine.analyze($0) }) { return pair }
        if let single = RuleEngine.analyze([RuleEngine.sorted(hand)[0]]) { return single }
        return RuleEngine.analyze(hand.prefix(1).map { $0 })!
    }

    private func sameTypeBeating(_ previous: Play, hand: [Card]) -> Play? {
        let searchHand = previous.kind == .bomb ? hand : handWithoutBombRanks(hand)
        let candidates = candidates(for: previous.kind, hand: searchHand)
            .compactMap(RuleEngine.analyze)
            .filter { RuleEngine.canBeat($0, previous: previous) }
            .sorted { $0.mainRank == $1.mainRank ? $0.cards.count < $1.cards.count : $0.mainRank < $1.mainRank }
        return candidates.first
    }

    private func candidates(for kind: PlayKind, hand: [Card]) -> [[Card]] {
        switch kind {
        case .single:
            return RuleEngine.sorted(hand).map { [$0] }
        case .pair:
            return groups(hand, count: 2)
        case .triple:
            return groups(hand, count: 3)
        case .tripleSingle:
            return tripleWithSingle(hand)
        case .triplePair:
            return tripleWithPair(hand)
        case .straight(let length):
            return sequences(hand: hand, unitCount: 1, length: length)
        case .consecutivePairs(let length):
            return sequences(hand: hand, unitCount: 2, length: length)
        case .airplane(let length, let wings):
            return airplanes(hand: hand, length: length, wings: wings)
        case .fourTwoSingles:
            return fourWithTwoSingles(hand)
        case .fourTwoPairs:
            return fourWithTwoPairs(hand)
        case .bomb:
            return groups(hand, count: 4)
        case .jokerBomb:
            return []
        }
    }

    private func singleBeating(_ previous: Play, hand: [Card], avoidHighCards: Bool) -> Play? {
        legalSingles(beating: previous, hand: hand, avoidHighCards: avoidHighCards).first
    }

    private func legalSingles(beating previous: Play, hand: [Card], avoidHighCards: Bool) -> [Play] {
        let maxRank = avoidHighCards ? Rank.ace.rawValue : Rank.bigJoker.rawValue
        return RuleEngine.sorted(hand)
            .filter { $0.rank > previous.mainRank && $0.rank.rawValue <= maxRank }
            .compactMap { RuleEngine.analyze([$0]) }
    }

    private func shouldBomb(previous: Play, hand: [Card], snapshot: AISnapshot) -> Bool {
        guard previous.kind != .jokerBomb else { return false }
        let enemyRemaining = snapshot.players
            .filter { !snapshot.isTeammate($0.key, of: snapshot.currentTurn) }
            .map { $0.value.hand.count }
            .min() ?? 99
        return snapshot.enemyControlStreak >= 2 || enemyRemaining <= 2
    }

    private func shouldUseJokerBomb(snapshot: AISnapshot) -> Bool {
        let enemyRemaining = snapshot.players
            .filter { !snapshot.isTeammate($0.key, of: snapshot.currentTurn) }
            .map { $0.value.hand.count }
            .min() ?? 99
        return snapshot.enemyControlStreak >= 3 || enemyRemaining <= 2
    }

    private func smallestBomb(hand: [Card], beating previous: Play) -> Play? {
        groups(hand, count: 4)
            .compactMap(RuleEngine.analyze)
            .filter { RuleEngine.canBeat($0, previous: previous) }
            .sorted { $0.mainRank < $1.mainRank }
            .first
    }

    private func jokerBomb(hand: [Card]) -> Play? {
        let jokers = hand.filter { $0.rank == .smallJoker || $0.rank == .bigJoker }
        guard jokers.count == 2 else { return nil }
        return RuleEngine.analyze(jokers)
    }

    private func handWithoutBombRanks(_ hand: [Card]) -> [Card] {
        let bombRanks = Dictionary(grouping: hand, by: \.rank)
            .filter { $0.value.count == 4 }
            .map(\.key)
        guard !bombRanks.isEmpty else { return hand }
        let excluded = Set(bombRanks)
        return hand.filter { !excluded.contains($0.rank) }
    }

    private func bombSuggestions(hand: [Card], previous: Play?, includeJokerBomb: Bool) -> [Play] {
        var plays = groups(hand, count: 4)
            .compactMap(RuleEngine.analyze)
            .filter { RuleEngine.canBeat($0, previous: previous) }
        if includeJokerBomb, let jokerBomb = jokerBomb(hand: hand), RuleEngine.canBeat(jokerBomb, previous: previous) {
            plays.append(jokerBomb)
        }
        return uniqueSorted(plays)
    }

    private func groups(_ hand: [Card], count: Int) -> [[Card]] {
        Dictionary(grouping: hand, by: \.rank)
            .filter { $0.value.count >= count }
            .sorted { $0.key < $1.key }
            .map { Array(RuleEngine.sorted($0.value).prefix(count)) }
    }

    private func smallestGroup(in hand: [Card], count: Int) -> [Card]? {
        groups(hand, count: count).first
    }

    private func tripleWithSingle(_ hand: [Card]) -> [[Card]] {
        groups(hand, count: 3).flatMap { triple in
            RuleEngine.sorted(hand).filter { $0.rank != triple[0].rank }.map { triple + [$0] }
        }
    }

    private func tripleWithPair(_ hand: [Card]) -> [[Card]] {
        groups(hand, count: 3).flatMap { triple in
            groups(hand.filter { $0.rank != triple[0].rank }, count: 2).map { triple + $0 }
        }
    }

    private func fourWithTwoSingles(_ hand: [Card]) -> [[Card]] {
        groups(hand, count: 4).compactMap { four in
            let singles = RuleEngine.sorted(hand).filter { $0.rank != four[0].rank }.prefix(2)
            return singles.count == 2 ? four + singles : nil
        }
    }

    private func fourWithTwoPairs(_ hand: [Card]) -> [[Card]] {
        groups(hand, count: 4).compactMap { four in
            let pairs = groups(hand.filter { $0.rank != four[0].rank }, count: 2).prefix(2).flatMap { $0 }
            return pairs.count == 4 ? four + pairs : nil
        }
    }

    private func sequences(hand: [Card], unitCount: Int, length: Int) -> [[Card]] {
        let grouped = Dictionary(grouping: hand.filter { $0.rank.canBeInSequence }, by: \.rank)
            .filter { $0.value.count >= unitCount }
        let ranks = grouped.keys.sorted()
        var result: [[Card]] = []
        for run in RuleEngine.consecutiveRuns(ranks) where run.count >= length {
            for start in 0...(run.count - length) {
                let slice = Array(run[start..<start + length])
                let cards = slice.reduce(into: [Card]()) { cards, rank in
                    cards.append(contentsOf: Array(RuleEngine.sorted(grouped[rank]!).prefix(unitCount)))
                }
                result.append(cards)
            }
        }
        return result
    }

    func longestStraight(in hand: [Card]) -> [Card] {
        let runs = sequences(hand: hand, unitCount: 1, length: 5)
        return runs.max { $0.count < $1.count } ?? []
    }

    private func longestConsecutivePairs(in hand: [Card]) -> [Card] {
        let all = (3...10).flatMap { length in sequences(hand: hand, unitCount: 2, length: length) }
        return all.max { $0.count < $1.count } ?? []
    }

    private func smallestAirplane(in hand: [Card]) -> Play? {
        airplanes(hand: hand, length: 2, wings: .none).compactMap(RuleEngine.analyze).first
    }

    private func airplanes(hand: [Card], length: Int, wings: PlayKind.WingKind) -> [[Card]] {
        let tripleSeqs = sequences(hand: hand, unitCount: 3, length: length)
        return tripleSeqs.compactMap { triples in
            let tripleRanks = Set(triples.map(\.rank))
            let rest = hand.filter { !tripleRanks.contains($0.rank) }
            switch wings {
            case .none:
                return triples
            case .singles:
                let singles = RuleEngine.sorted(rest).prefix(length)
                return singles.count == length ? triples + singles : nil
            case .pairs:
                let pairs = groups(rest, count: 2).prefix(length).flatMap { $0 }
                return pairs.count == length * 2 ? triples + pairs : nil
            }
        }
    }

    private func smallestTriplePlay(in hand: [Card]) -> Play? {
        if let withPair = tripleWithPair(hand).compactMap(RuleEngine.analyze).first { return withPair }
        if let withSingle = tripleWithSingle(hand).compactMap(RuleEngine.analyze).first { return withSingle }
        return groups(hand, count: 3).compactMap(RuleEngine.analyze).first
    }

    private func leadSuggestions(hand: [Card]) -> [Play] {
        var plays: [Play] = []
        if let all = RuleEngine.analyze(hand) { plays.append(all) }
        for length in stride(from: 12, through: 5, by: -1) {
            plays.append(contentsOf: sequences(hand: hand, unitCount: 1, length: length).compactMap(RuleEngine.analyze))
        }
        for length in stride(from: 10, through: 3, by: -1) {
            plays.append(contentsOf: sequences(hand: hand, unitCount: 2, length: length).compactMap(RuleEngine.analyze))
        }
        for length in stride(from: 5, through: 2, by: -1) {
            plays.append(contentsOf: airplanes(hand: hand, length: length, wings: .none).compactMap(RuleEngine.analyze))
            plays.append(contentsOf: airplanes(hand: hand, length: length, wings: .singles).compactMap(RuleEngine.analyze))
            plays.append(contentsOf: airplanes(hand: hand, length: length, wings: .pairs).compactMap(RuleEngine.analyze))
        }
        plays.append(contentsOf: tripleWithPair(hand).compactMap(RuleEngine.analyze))
        plays.append(contentsOf: tripleWithSingle(hand).compactMap(RuleEngine.analyze))
        plays.append(contentsOf: groups(hand, count: 3).compactMap(RuleEngine.analyze))
        plays.append(contentsOf: groups(hand, count: 2).compactMap(RuleEngine.analyze))
        plays.append(contentsOf: RuleEngine.sorted(hand).compactMap { RuleEngine.analyze([$0]) })
        plays.append(contentsOf: bombSuggestions(hand: hand, previous: nil, includeJokerBomb: true))
        return uniqueSorted(plays)
    }

    private func uniqueSorted(_ plays: [Play]) -> [Play] {
        var seen: Set<String> = []
        let unique = plays.filter { play in
            let key = play.cards.map(\.id).sorted().joined(separator: "|")
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }
        return unique.sorted {
            if $0.cards.count != $1.cards.count { return $0.cards.count > $1.cards.count }
            if $0.mainRank != $1.mainRank { return $0.mainRank < $1.mainRank }
            return $0.kind.title < $1.kind.title
        }
    }
}

private extension Array where Element == Card {
    var firstPlay: Play? { isEmpty ? nil : RuleEngine.analyze(self) }
}
