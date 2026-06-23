import SwiftUI

struct ContentView: View {
    @StateObject private var store: GameStore
    @State private var showingNewGameConfirmation = false
    @State private var showingResetScoresConfirmation = false
    @State private var showingHelp = false

    @MainActor
    init(store: GameStore? = nil) {
        _store = StateObject(wrappedValue: store ?? GameStore())
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                TableBackground()
                VStack(spacing: 0) {
                    topBar(size: proxy.size)
                    HStack(alignment: .center, spacing: isCompact(size: proxy.size) ? 8 : 12) {
                        opponentPanel(.left, size: proxy.size)
                            .frame(width: sideWidth(proxy.size))
                        centerTable(size: proxy.size)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        opponentPanel(.right, size: proxy.size)
                            .frame(width: sideWidth(proxy.size))
                    }
                    .frame(maxHeight: .infinity)
                    playerArea(size: proxy.size)
                }
                .padding(.horizontal, isCompact(size: proxy.size) ? 8 : 14)
                .padding(.vertical, isCompact(size: proxy.size) ? 5 : 8)
                if case .finished = store.phase, let settlement = store.lastSettlement {
                    settlementOverlay(settlement: settlement, size: proxy.size)
                }
            }
            .preferredColorScheme(.dark)
            .onChange(of: store.currentTurn) { _, _ in store.runAIsIfNeeded() }
            .onChange(of: store.biddingSeat) { _, _ in store.runAIsIfNeeded() }
            .sheet(isPresented: $showingHelp) {
                HelpSheet()
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
            .confirmationDialog("重新开始这一局？", isPresented: $showingNewGameConfirmation, titleVisibility: .visible) {
                Button("重新发牌", role: .destructive) { store.newGame() }
                Button("继续当前局", role: .cancel) { }
            } message: {
                Text("当前手牌和牌局进度会丢失，积分会保留。")
            }
            .confirmationDialog("清零所有积分？", isPresented: $showingResetScoresConfirmation, titleVisibility: .visible) {
                Button("清零积分", role: .destructive) { store.resetScores() }
                Button("取消", role: .cancel) { }
            } message: {
                Text("三名玩家的累计积分都会归零。")
            }
        }
    }

    private func topBar(size: CGSize) -> some View {
        let compact = isCompact(size: size)
        let tiny = isTiny(size: size)
        return HStack(spacing: 12) {
            Text("技能斗地主")
                .font(.system(size: compact ? 16 : 20, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Text(compact ? "MVP" : "无技能MVP")
                .font(.system(size: compact ? 10 : 12, weight: .black, design: .rounded))
                .padding(.horizontal, compact ? 6 : 8)
                .padding(.vertical, compact ? 3 : 4)
                .background(.green.opacity(0.22), in: Capsule())
            Button("?") { showingHelp = true }
                .font(.system(size: compact ? 12 : 14, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: compact ? 24 : 28, height: compact ? 24 : 28)
                .background(.white.opacity(0.14), in: Circle())
                .accessibilityLabel("玩法说明")
            if size.width >= 720 && !compact {
                Text("传统模式")
                    .font(.system(size: 12, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.14), in: Capsule())
            }
            Spacer()
            bottomCardsView(compact: compact)
            Spacer()
            Text("倍数 x\(store.multiplier)")
                .font(.system(size: compact ? 12 : 14, weight: .heavy, design: .rounded))
                .padding(.horizontal, compact ? 8 : 10)
                .padding(.vertical, compact ? 5 : 6)
                .background(.orange.opacity(0.25), in: Capsule())
            Text("积分 \(store.scores[.bottom, default: 0])")
                .font(.system(size: compact ? 12 : 14, weight: .heavy, design: .rounded))
                .padding(.horizontal, compact ? 8 : 10)
                .padding(.vertical, compact ? 5 : 6)
                .background(.black.opacity(0.2), in: Capsule())
            Button("新局") { requestNewGame() }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .accessibilityLabel("开始新一局")
        }
        .foregroundStyle(.white)
        .frame(height: tiny ? 30 : (compact ? 34 : 42))
    }

    private func bottomCardsView(compact: Bool) -> some View {
        HStack(spacing: 5) {
            Text("底牌")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.8))
            ForEach(store.bottomCards) { card in
                MiniCard(card: card, hidden: store.landlord == nil, compact: compact)
            }
        }
    }

    private func centerTable(size: CGSize) -> some View {
        let compact = isCompact(size: size)
        let pileWidth: CGFloat = compact ? 86 : 120
        return VStack(spacing: compact ? 5 : 10) {
            Text(store.message)
                .font(.system(size: compact ? 15 : 17, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, compact ? 10 : 16)
                .padding(.vertical, compact ? 6 : 8)
                .background(.black.opacity(0.18), in: Capsule())

            HStack(spacing: compact ? 8 : 24) {
                lastPlayedPile(for: .left, width: pileWidth)
                turnBadge(compact: compact)
                lastPlayedPile(for: .right, width: pileWidth)
            }
            lastPlayedPile(for: .bottom, width: compact ? 180 : 240)
                .frame(minHeight: compact ? 38 : 60)

            controls(size: size)
                .padding(.top, 2)
        }
        .padding(compact ? 8 : 14)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.1), lineWidth: 1)
        )
    }

    private func turnBadge(compact: Bool) -> some View {
        VStack(spacing: 6) {
            Text(store.currentPrompt)
                .font(.system(size: compact ? 14 : 16, weight: .heavy, design: .rounded))
            Text(store.pendingPlaySummary)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(.white)
        .frame(width: compact ? 112 : 150, height: compact ? 52 : 70)
        .background(
            LinearGradient(colors: [.orange.opacity(0.85), .red.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
    }

    @ViewBuilder
    private func controls(size: CGSize) -> some View {
        let compact = isCompact(size: size)
        switch store.phase {
        case .bidding:
            if store.biddingSeat == .bottom {
                VStack(spacing: 6) {
                    Text(store.biddingSummary)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white.opacity(0.75))
                    HStack(spacing: 8) {
                        actionButton("不叫", tint: .gray, compact: compact) { store.bid(0) }
                        actionButton("1分", tint: .blue, compact: compact, disabled: store.highestBid >= 1) { store.bid(1) }
                        actionButton("2分", tint: .orange, compact: compact, disabled: store.highestBid >= 2) { store.bid(2) }
                        actionButton("3分", tint: .red, compact: compact, disabled: store.highestBid >= 3) { store.bid(3) }
                    }
                }
            } else {
                VStack(spacing: 6) {
                    Text(store.biddingSummary)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white.opacity(0.75))
                    Text("\(store.biddingSeat.name)正在叫地主")
                        .foregroundStyle(.white.opacity(0.8))
                        .font(.headline)
                }
            }
        case .playing:
            HStack(spacing: 8) {
                actionButton("提示", tint: .blue, compact: compact) { store.hint() }
                actionButton("清空", tint: .gray, compact: compact, disabled: store.selectedCardIDs.isEmpty || store.currentTurn != .bottom) { store.clearSelection() }
                actionButton(store.passButtonTitle, tint: store.humanCanBeatCurrentPlay ? .gray : .red, compact: compact, disabled: !store.canPass || store.currentTurn != .bottom) { store.pass() }
                actionButton("出牌", tint: .orange, compact: compact, disabled: !store.canPlaySelection) { store.playSelected() }
            }
        case .finished(let result):
            HStack(spacing: 12) {
                Text(result)
                    .font(.headline)
                    .foregroundStyle(.white)
                actionButton("再来一局", tint: .green, compact: compact) { store.newGame() }
            }
        }
    }

    private func actionButton(_ title: String, tint: Color, compact: Bool = false, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: compact ? 13 : 15, weight: .heavy, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(minWidth: compact ? 46 : 52)
        }
        .buttonStyle(GameButtonStyle(tint: tint, compact: compact))
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
        .accessibilityLabel(title)
    }

    private func opponentPanel(_ seat: Seat, size: CGSize) -> some View {
        let compact = isCompact(size: size)
        let player = store.players[seat] ?? PlayerState()
        return VStack(spacing: compact ? 6 : 10) {
            if compact {
                VStack(spacing: 4) {
                    AvatarView(seat: seat, role: player.role, isActive: store.currentTurn == seat)
                    Text(seat.name)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    roleBadge(player.role, compact: true)
                }
                .frame(maxWidth: .infinity)
            } else {
                HStack {
                    AvatarView(seat: seat, role: player.role, isActive: store.currentTurn == seat)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(seat.name)
                            .font(Font.headline.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        roleBadge(player.role, compact: false)
                    }
                    Spacer()
                }
            }
            HStack(spacing: compact ? 8 : 10) {
                CardBack(width: compact ? 26 : 32, height: compact ? 36 : 46)
                Text("\(player.hand.count)")
                    .font(.system(size: compact ? 18 : 22, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(remainingColor(player.hand.count))
                    .frame(minWidth: compact ? 26 : 32, alignment: .leading)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(compact ? 8 : 12)
        .frame(maxHeight: .infinity)
        .background(.black.opacity(0.16), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(store.currentTurn == seat ? .green.opacity(0.85) : .white.opacity(0.08), lineWidth: store.currentTurn == seat ? 2 : 1)
        )
    }

    private func lastPlayedPile(for seat: Seat, width: CGFloat) -> some View {
        let player = store.players[seat] ?? PlayerState()
        let cards = player.lastPlayed
        return VStack(spacing: 6) {
            Text(seat.name)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.55))
            if cards.isEmpty {
                Text(emptyPileText(for: seat, didPass: player.didPass))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.35))
                    .frame(height: width < 100 ? 28 : 38)
            } else {
                CompactCards(cards: cards, maxWidth: width)
                    .frame(height: width < 100 ? 34 : 46)
            }
        }
        .frame(width: width)
    }

    private func emptyPileText(for seat: Seat, didPass: Bool) -> String {
        if didPass { return "不出" }
        if store.lastPlay == nil { return seat == store.currentTurn ? "待出" : "等待" }
        return seat == store.currentTurn ? "待压" : "等待"
    }

    private func playerArea(size: CGSize) -> some View {
        let compact = isCompact(size: size)
        let tiny = isTiny(size: size)
        return VStack(spacing: tiny ? 3 : (compact ? 5 : 8)) {
            HStack {
                AvatarView(seat: .bottom, role: store.players[.bottom]?.role ?? .farmer, isActive: store.currentTurn == .bottom)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("你的手牌")
                            .font((compact ? Font.subheadline : Font.headline).weight(.bold))
                        roleBadge(store.players[.bottom]?.role ?? .farmer, compact: compact)
                    }
                    Text(store.selectionHint)
                        .font(.caption)
                        .foregroundStyle(selectionHintColor)
                }
                Spacer()
                Button(store.handSortDescending ? "大到小" : "小到大") {
                    store.toggleHandSort()
                }
                .font(.system(size: compact ? 11 : 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, compact ? 7 : 9)
                .padding(.vertical, compact ? 5 : 6)
                .background(.white.opacity(0.12), in: Capsule())
                .accessibilityLabel("切换手牌排序")
                Text("剩 \(store.humanHand.count) 张")
                    .font(.system(size: compact ? 15 : 18, weight: .black, design: .rounded))
                    .foregroundStyle(remainingColor(store.humanHand.count))
            }
            .foregroundStyle(.white)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: cardSpacing(for: size)) {
                    ForEach(store.humanHand) { card in
                        PlayingCard(card: card, selected: store.selectedCardIDs.contains(card.id), compact: compact, tiny: tiny)
                            .onTapGesture { store.toggle(card) }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, tiny ? 7 : (compact ? 11 : 16))
                .padding(.bottom, tiny ? 2 : 4)
            }
            .frame(height: tiny ? 78 : (compact ? 88 : 118))
        }
        .padding(.horizontal, compact ? 8 : 12)
        .padding(.vertical, tiny ? 4 : (compact ? 5 : 8))
        .background(.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func settlementOverlay(settlement: Settlement, size: CGSize) -> some View {
        let compact = isCompact(size: size)
        return ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
            VStack(spacing: compact ? 8 : 12) {
                Text(settlement.title)
                    .font(.system(size: compact ? 22 : 28, weight: .black, design: .rounded))
                    .foregroundStyle(.yellow)
                Text("地主：\(settlement.landlord.name)")
                    .font(.system(size: compact ? 13 : 15, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
                Text("结算倍数 x\(settlement.multiplier)")
                    .font(.system(size: compact ? 12 : 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.orange)
                HStack(spacing: compact ? 8 : 14) {
                    ForEach(Seat.allCases, id: \.self) { seat in
                        settlementSeat(seat: seat, settlement: settlement, compact: compact)
                    }
                }
                HStack(spacing: 10) {
                    Button("清零积分") { showingResetScoresConfirmation = true }
                        .buttonStyle(GameButtonStyle(tint: .gray))
                    Button("再来一局") { store.newGame() }
                        .buttonStyle(GameButtonStyle(tint: .green))
                }
            }
            .padding(compact ? 14 : 20)
            .frame(maxWidth: compact ? 420 : 520)
            .background(
                LinearGradient(colors: [Color(red: 0.12, green: 0.22, blue: 0.21), Color(red: 0.04, green: 0.12, blue: 0.14)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.4), radius: 24, y: 10)
            .padding(.horizontal, 24)
        }
    }

    private func settlementSeat(seat: Seat, settlement: Settlement, compact: Bool) -> some View {
        let delta = settlement.deltas[seat, default: 0]
        let total = settlement.scores[seat, default: 0]
        return VStack(spacing: 4) {
            Text(seat.name)
                .font(.system(size: compact ? 12 : 14, weight: .bold))
                .foregroundStyle(.white)
            Text(delta >= 0 ? "+\(delta)" : "\(delta)")
                .font(.system(size: compact ? 17 : 21, weight: .black, design: .rounded))
                .foregroundStyle(delta >= 0 ? .green : .red)
            Text("总分 \(total)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.65))
        }
        .frame(width: compact ? 82 : 110)
        .padding(.vertical, compact ? 8 : 10)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func roleBadge(_ role: Role, compact: Bool) -> some View {
        Text(role.rawValue)
            .font(.system(size: compact ? 10 : 11, weight: .black, design: .rounded))
            .foregroundStyle(role == .landlord ? .black : .white.opacity(0.9))
            .padding(.horizontal, compact ? 6 : 7)
            .padding(.vertical, compact ? 2 : 3)
            .background(role == .landlord ? .yellow : .white.opacity(0.14), in: Capsule())
    }

    private func remainingText(_ count: Int) -> String {
        count <= 2 ? "剩 \(count) 张！" : "剩 \(count) 张"
    }

    private func remainingColor(_ count: Int) -> Color {
        count <= 2 ? .red.opacity(0.95) : .white
    }

    private func requestNewGame() {
        if case .finished = store.phase {
            store.newGame()
        } else {
            showingNewGameConfirmation = true
        }
    }

    private func sideWidth(_ size: CGSize) -> CGFloat {
        let compact = isCompact(size: size)
        return max(compact ? 82 : 92, min(compact ? 118 : 148, size.width * (compact ? 0.13 : 0.15)))
    }

    private func cardSpacing(for size: CGSize) -> CGFloat {
        let count = max(store.humanHand.count, 1)
        let compact = isCompact(size: size)
        let tiny = isTiny(size: size)
        let available = size.width - (compact ? 38 : 56)
        let cardWidth: CGFloat = tiny ? 42 : (compact ? 46 : 58)
        let fitSpacing = (available - CGFloat(count) * cardWidth) / CGFloat(max(count - 1, 1))
        return min(compact ? 3 : 5, max(compact ? -18 : -22, fitSpacing))
    }

    private var selectionHintColor: Color {
        if store.selectedCardIDs.isEmpty { return .white.opacity(0.65) }
        return store.canPlaySelection ? .green.opacity(0.95) : .yellow.opacity(0.95)
    }

    private func isCompact(size: CGSize) -> Bool {
        size.width < 760 || size.height <= 430
    }

    private func isTiny(size: CGSize) -> Bool {
        size.height <= 380
    }
}

struct TableBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.02, green: 0.32, blue: 0.25), Color(red: 0.01, green: 0.16, blue: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [.white.opacity(0.14), .clear], center: .center, startRadius: 10, endRadius: 420)
        }
        .ignoresSafeArea()
    }
}

struct PlayingCard: View {
    let card: Card
    let selected: Bool
    let compact: Bool
    let tiny: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [.white, Color(red: 0.95, green: 0.96, blue: 0.93)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(selected ? .yellow : .black.opacity(0.08), lineWidth: selected ? 3 : 1)
            if card.rank == .smallJoker || card.rank == .bigJoker {
                jokerFace
            } else {
                standardFace
            }
        }
        .frame(width: tiny ? 42 : (compact ? 46 : 58), height: tiny ? 62 : (compact ? 68 : 86))
        .shadow(color: .black.opacity(0.3), radius: selected ? 8 : 4, y: selected ? 2 : 3)
        .offset(y: selected ? (tiny ? -8 : (compact ? -10 : -15)) : 0)
        .animation(.spring(response: 0.22, dampingFraction: 0.75), value: selected)
        .accessibilityLabel(card.title)
        .accessibilityValue(selected ? "已选择" : "未选择")
        .accessibilityAddTraits(.isButton)
    }

    private var standardFace: some View {
        ZStack {
            VStack {
                cornerLabel
                Spacer()
                cornerLabel
                    .rotationEffect(.degrees(180))
            }
            .padding(compact ? 4 : 5)
            Text(card.suit.rawValue)
                .font(.system(size: compact ? 24 : 32, weight: .black))
                .opacity(0.9)
        }
        .foregroundStyle(card.isRed ? .red : .black)
    }

    private var cornerLabel: some View {
        VStack(spacing: -1) {
            Text(card.rank.label)
                .font(.system(size: compact ? 10 : 13, weight: .black, design: .rounded))
                .minimumScaleFactor(0.65)
            Text(card.suit.rawValue)
                .font(.system(size: compact ? 9 : 11, weight: .bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var jokerFace: some View {
        VStack(spacing: compact ? 3 : 5) {
            Text(card.rank == .bigJoker ? "JOKER" : "joker")
                .font(.system(size: compact ? 8 : 10, weight: .heavy, design: .rounded))
                .rotationEffect(.degrees(-8))
            Text(card.rank.label)
                .font(.system(size: compact ? 13 : 17, weight: .black, design: .rounded))
                .minimumScaleFactor(0.6)
        }
        .foregroundStyle(card.isRed ? .red : .black)
        .padding(4)
    }
}

struct MiniCard: View {
    let card: Card
    let hidden: Bool
    let compact: Bool

    var body: some View {
        Group {
            if hidden {
                CardBack(width: compact ? 24 : 30, height: compact ? 32 : 42)
                    .accessibilityLabel("隐藏底牌")
            } else {
                Text(card.rank.label)
                    .font(.caption.weight(.black))
                    .foregroundStyle(card.isRed ? .red : .black)
                    .frame(width: compact ? 24 : 30, height: compact ? 32 : 42)
                    .background(.white, in: RoundedRectangle(cornerRadius: 5))
                    .accessibilityLabel("底牌 \(card.title)")
            }
        }
    }
}

struct CompactCards: View {
    let cards: [Card]
    let maxWidth: CGFloat

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: cards.count > 6 ? -14 : -8) {
                ForEach(cards) { card in
                    Text(card.rank.label)
                        .font(.caption.weight(.black))
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(card.isRed ? .red : .black)
                        .frame(width: 28, height: 38)
                        .background(.white, in: RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(.black.opacity(0.08)))
                }
            }
            .padding(.horizontal, 2)
        }
        .frame(width: maxWidth)
    }
}

struct CardBack: View {
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(LinearGradient(colors: [.red, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: width, height: height)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(.white.opacity(0.6), lineWidth: 1)
                    .padding(4)
            )
            .shadow(color: .black.opacity(0.18), radius: 3, y: 2)
    }
}

struct AvatarView: View {
    let seat: Seat
    let role: Role
    let isActive: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(role == .landlord ? .yellow.opacity(0.95) : .white.opacity(0.16))
            Text(seat == .bottom ? "我" : "AI")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(role == .landlord ? .black : .white)
            if role == .landlord {
                Image(systemName: "crown.fill")
                    .font(.system(size: 11, weight: .black))
                    .foregroundStyle(.orange)
                    .offset(x: 14, y: -16)
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            }
        }
        .frame(width: 42, height: 42)
        .overlay(Circle().stroke(isActive ? .green : .white.opacity(0.18), lineWidth: isActive ? 3 : 1))
    }
}

struct GameButtonStyle: ButtonStyle {
    let tint: Color
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 8 : 10)
            .padding(.vertical, compact ? 7 : 9)
            .background(tint.gradient, in: RoundedRectangle(cornerRadius: compact ? 8 : 10, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .shadow(color: tint.opacity(0.28), radius: 8, y: 4)
    }
}

struct HelpSheet: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.04, green: 0.18, blue: 0.17), Color(red: 0.02, green: 0.09, blue: 0.12)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("玩法说明")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundStyle(.yellow)
                    HelpRow(title: "叫地主", detail: "可选择不叫、1分、2分、3分。无人叫地主会重新发牌。")
                    HelpRow(title: "出牌", detail: "点选手牌后点击出牌；不合法或压不过时按钮会变灰。")
                    HelpRow(title: "提示", detail: "连续点击提示会循环推荐可出的合法牌。")
                    HelpRow(title: "要不起", detail: "如果没有牌能压上一手，系统会直接提示要不起，可以不出。")
                    HelpRow(title: "排序", detail: "可在小到大和大到小之间切换手牌排序，偏好会本地保存。")
                    HelpRow(title: "倍数", detail: "叫分决定初始倍数；炸弹和王炸会让倍数翻倍。")
                    HelpRow(title: "结算", detail: "地主赢得两份分，农民各输一份；农民赢则相反。")
                }
                .padding(22)
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct HelpRow: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline.weight(.heavy))
                .foregroundStyle(.white)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView(store: .previewBidding())
            .previewDisplayName("Bidding - iPhone SE Landscape")
            .previewLayout(.fixed(width: 667, height: 375))

        ContentView(store: .previewPlaying())
            .previewDisplayName("Playing - iPhone 15 Landscape")
            .previewLayout(.fixed(width: 852, height: 393))

        ContentView(store: .previewSettlement())
            .previewDisplayName("Settlement - iPhone Pro Max Landscape")
            .previewLayout(.fixed(width: 932, height: 430))

        ContentView(store: .previewPlaying())
            .previewDisplayName("Landscape Orientation")
            .previewInterfaceOrientation(.landscapeLeft)
    }
}
