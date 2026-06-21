# 技能斗地主 MVP（无技能版）

这是「技能斗地主」第一版 MVP：先完成传统单机斗地主，不包含技能系统。App 内标记为「无技能MVP」，后续技能版可以在此基础上继续扩展。

## 设计目标

第一版的目标不是做一个“职业级强 AI 斗地主”，而是先做一个能稳定试玩、节奏自然、画面清楚的横屏单机版本。后续技能系统会改变开局、出牌和牌型解释，所以 MVP 特意把传统规则、AI 决策、UI 状态流先拆清楚，避免技能加入后和基础斗地主逻辑搅在一起。

核心取舍：

- 先保证传统斗地主闭环完整：发牌、叫地主、底牌、出牌、过牌、牌权、胜负、结算。
- AI 难度保持中等：像普通玩家优先按自己手牌打，不做复杂的“顶地主 / 跑队友”全局推演。
- UI 优先横屏手机可玩：牌桌、对手、桌面、手牌、操作按钮都在第一屏完成，不做营销页或多层导航。
- 技能系统先不写进 MVP，但代码结构要给技能留下入口。

## 模块结构

```text
SkillDouDiZhu/
  SkillDouDiZhuApp.swift   App 入口。
  ContentView.swift        SwiftUI 横屏牌桌、控件、预览状态。
  Models.swift             扑克牌、座位、角色、牌型、规则识别。
  GameEngine.swift         GameStore，牌局状态机、叫地主、出牌、结算、持久化。
  AIPlayer.swift           中等难度规则 AI 和提示候选。

work/
  run_checks.sh            本地验证入口。
  build_simulator.sh       完整 Xcode 环境下的模拟器构建入口。
  *SmokeTest.swift         规则、AI、布局、计分、工程配置等轻量验证。
```

主要分层思路：

- `Models.swift` 只放“斗地主世界里是什么”：牌、牌型、座位、规则比较。这里尽量保持纯函数，方便以后技能影响牌型时扩展。
- `GameEngine.swift` 负责“这一局进行到哪”：谁叫地主、谁出牌、上一手牌是谁、能不能过、谁赢、分数怎么结算。
- `AIPlayer.swift` 负责“AI 在当前状态下选什么”：叫分、首攻、跟牌、队友牌是否压、炸弹时机。
- `ContentView.swift` 负责“怎么呈现和操作”：横屏布局、手牌选择、按钮状态、提示文本、结算弹层、固定预览。

## 牌局状态流

当前牌局由 `GameStore` 驱动，核心状态如下：

- `phase`：叫地主、对局中、已结束。
- `players`：三名玩家的手牌、身份、上一手展示、是否刚刚不出。
- `landlord`：地主座位，未确定前底牌隐藏。
- `currentTurn`：当前行动座位。
- `lastPlay` / `lastPlayOwner`：桌面上待压的上一手牌。
- `selectedCardIDs`：玩家当前选中的手牌。
- `multiplier`：叫分起始倍数，炸弹 / 王炸翻倍。
- `scores` / `lastSettlement`：累计积分和最近一局结算。

流程：

1. `newGame()` 洗牌，三家各 17 张，留 3 张底牌。
2. `phase = .bidding`，从玩家开始叫地主，AI 依次叫分。
3. 如果三家都不叫，自动重新发牌。
4. 最高叫分者成为地主，拿底牌，`phase = .playing`。
5. 地主先出，之后按 `Seat.next` 轮转。
6. 如果两家都不压，上一手玩家获得牌权，`lastPlay` 清空。
7. 任意玩家手牌清空后 `finish()`，进入结算弹层。

注意：`runAIsIfNeeded()` 用 `gameVersion` 和 `scheduledAIActionKey` 防止 AI 延迟任务跨局误执行。后续如果加入动画或技能延迟，也要沿用这个思路。

## 规则系统

`RuleEngine.analyze(_:)` 负责把一组牌识别成 `Play`，当前支持：

- 单张、对子、三张
- 三带一、三带二
- 顺子、连对
- 飞机、飞机带单、飞机带对
- 四带二、四带两对
- 炸弹、王炸

比较规则在 `RuleEngine.canBeat(_:previous:)`：

- 没有上一手时，任意合法牌可出。
- 同牌型同长度只比较主牌大小。
- 炸弹压非炸弹。
- 王炸最大。

后续如果做“癞子”技能，不建议直接把癞子硬塞进普通 `Card` 比较里。更稳的方向是增加一个“规则上下文”，例如：

```swift
struct RuleContext {
    var wildRank: Rank?
    var skillEffects: [SkillEffect]
}
```

然后让 `RuleEngine.analyze(cards, context:)` 返回“原始牌 + 解释后的牌型”。这样普通模式仍然走无上下文规则，技能模式只扩展解释层。

## AI 设计思路

AI 的目标是“普通玩家水平”，不是全局最优。

当前策略在 `AIPlayer.swift`：

- 叫地主：按大小王、2、A、炸弹、顺子、孤张数量估算手牌强度，再加一点随机扰动。
- 自由出牌：优先出整手合法牌，其次顺子、连对、飞机、三带、对子、单张。
- 压牌对手：能用同牌型压就尽量压，但普通跟牌不拆四张炸弹。
- 压队友：只会考虑压队友小于等于 10 的单张，并且避免用太高的牌。
- 炸弹：不是进攻型高手 AI；只有对手连续获得牌权，或对手剩 1-2 张时，才更倾向防御性炸弹。
- 王炸：比普通炸弹更保守，主要用于危险局面。

这套 AI 不做的事：

- 不判断复杂的“顶地主 / 放队友跑”。
- 不主动拆优秀牌型去卡对手。
- 不做多步搜索或胜率模拟。
- 不记牌。

如果后续要调难度，优先改这些点：

- `bidScore(for:currentHighest:)`：叫地主积极程度。
- `leadPlay(_:)`：AI 首攻偏好。
- `respondToEnemy(...)`：压对手的积极程度。
- `respondToTeammate(...)`：队友牌是否帮压。
- `shouldBomb(...)` / `shouldUseJokerBomb(...)`：炸弹防御阈值。

## UI 设计思路

UI 目标是横屏 iPhone 直接可玩：

- 顶部：标题、模式、帮助、底牌、倍数、玩家积分、新局。
- 左右：两个 AI 面板，显示身份、剩余牌数、当前行动高亮、地主皇冠。
- 中间：牌桌消息、当前轮次、待压信息、三家上一手牌 / 不出状态、操作按钮。
- 底部：玩家身份、选择提示、排序按钮、剩余牌数、横向手牌。
- 结束：结算弹层，显示胜方、地主、倍数、三家分数变化、再来一局、清零积分。

小屏适配由 `isCompact(size:)` 和 `isTiny(size:)` 控制，`LayoutSmokeTest.swift` 对常见横屏宽高做预算检查。这里的原则是宁愿减少装饰，也要保留完整操作路径。

`ContentView` 里有固定 SwiftUI Preview：

- 叫地主小屏
- 对局中标准屏
- 结算大屏
- 系统横屏方向

这些预览是给后续视觉验收用的。改 UI 后建议先看 Canvas，再跑 `work/run_checks.sh`。

## 技能系统接入建议

后续“技能斗地主”的技能建议分三层加，不要直接把技能逻辑散落到按钮和 AI 里。

建议新增：

```text
Skill.swift          技能定义、触发时机、描述文案。
SkillEngine.swift    开局抽卡、技能执行、技能对规则/牌局的影响。
SkillState.swift     每名玩家本局技能、是否已使用、技能临时状态。
```

推荐数据模型方向：

```swift
enum SkillTiming {
    case beforeDeal
    case afterDealBeforeBidding
    case beforeFirstPlay
    case beforePlay
    case afterPlay
    case passiveRuleModifier
}

struct SkillCard {
    let id: String
    let name: String
    let description: String
    let timing: SkillTiming
}
```

第一批技能可以先做低耦合的：

- 开局 3 选 1：在 `newGame()` 发牌后、叫地主前进入技能选择阶段。
- 换牌：在叫地主前执行，从自己手牌选最多 3 张，指定另一名玩家交换。
- 癞子：选择一个普通数字作为本局癞子，传给规则上下文，不影响大小王。
- 看底牌：在地主确定前临时展示底牌。
- 加倍类：修改 `multiplier` 或结算倍率。

状态机建议从现在的：

```swift
case bidding
case playing
case finished(String)
```

扩展为类似：

```swift
case skillDraft
case skillResolve
case bidding
case playing
case finished(String)
```

技能 UI 建议先做成一层弹层：每局开始展示三张技能卡，玩家选一张，AI 随机或按简单权重选。不要一开始做复杂卡组、稀有度、成长系统。

## 后续开发顺序

建议公司电脑上的 Codex 按这个顺序继续：

1. 先用完整 Xcode 跑起来，确认模拟器横屏真实画面。
2. 在 Xcode Canvas 看三种固定预览，微调 UI 间距、字号、遮挡。
3. 做技能系统的数据模型，但先不接 UI。
4. 做开局 3 选 1 技能选择弹层。
5. 先实现“换牌”和“看底牌”这类不改牌型规则的技能。
6. 再实现“癞子”这类会影响 `RuleEngine.analyze` 的技能。
7. 最后让 AI 认识技能，不要第一版技能就强行做智能策略。

## 已知限制

- 当前没有技能系统，只是传统斗地主 MVP。
- 规则接近常见 QQ 斗地主体验，但没有做所有地方玩法差异。
- AI 是规则算法，不是机器学习，也不做记牌。
- 当前环境没有完整 Xcode / `simctl` 时，只能跑 Swift 类型检查和 smoke tests，不能完成真实模拟器截图验收。
- 还没有音效、动画、设置页、头像资源和 App Icon。

## 当前功能

- iPhone 横屏 SwiftUI 牌桌。
- 三人斗地主：玩家 + 两个 AI。
- 发牌、底牌、叫地主、无人叫地主重发。
- 地主先出、轮流出牌、不出、牌权回合。
- 牌型识别与比较：单张、对子、三张、三带一、三带二、顺子、连对、飞机、四带二、炸弹、王炸。
- 中等难度规则 AI：
  - 对手能压尽量压。
  - 队友小于等于 10 的单牌可以压。
  - 普通压牌不拆炸弹。
  - 敌方连续控场或快出完时使用防御型炸弹。
- 玩家操作：
  - 点选手牌。
  - 出牌 / 不出 / 要不起。
  - 循环提示。
  - 手牌小到大 / 大到小排序。
  - 新局误触确认。
- 结算：
  - 叫分决定初始倍数，炸弹 / 王炸会让倍数翻倍。
  - 地主赢：地主 +2 份，农民各 -1 份。
  - 农民赢：农民各 +1 份，地主 -2 份。
  - 本地保存累计积分和排序偏好。
  - 结算面板支持清零积分。

## 运行方式

用完整 Xcode 打开：

```text
SkillDouDiZhu.xcodeproj
```

选择 `SkillDouDiZhu` scheme，使用任意 iPhone Simulator，横屏运行。

也可以在完整 Xcode 环境中用脚本构建模拟器版本：

```sh
sh work/build_simulator.sh
```

脚本会优先使用当前 `xcode-select` 指向的开发工具；如果系统仍指向 Command Line Tools，但 `/Applications/Xcode.app` 已安装，脚本会自动用这个完整 Xcode 构建，并把 DerivedData 放到 `work/DerivedData`。

工程已配置：

- 仅 iPhone。
- 横屏方向。
- 全屏显示。
- 隐藏状态栏。

### Simulator 排障

如果 `sh work/build_simulator.sh` 能构建成功，但运行 `simctl` 或 Xcode 启动模拟器时报类似错误：

```text
CoreSimulatorService connection became invalid
Error opening log file ... Operation not permitted
unable to find utility "simctl"
```

优先检查：

1. 系统是否已经切到完整 Xcode：

   ```sh
   xcode-select -p
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   ```

2. Xcode 是否完成首次启动和许可确认：

   ```sh
   xcodebuild -license check
   xcodebuild -checkFirstLaunchStatus
   ```

3. Xcode 里是否安装了 iOS Simulator Runtime：
   - 打开 Xcode。
   - 进入 Settings / Platforms。
   - 确认 iOS runtime 已安装。

4. 重新打开 Simulator：

   ```sh
   open /Applications/Xcode.app/Contents/Developer/Applications/Simulator.app
   xcrun simctl list devices available
   ```

当前 Codex 沙盒里已经验证过：完整 Xcode 26.5 可以成功编译 iOS Simulator 包，但由于沙盒无法写入 `~/Library/Logs/CoreSimulator`，真实 Simulator 启动和截图验收仍需要在本机正常的 Xcode/Simulator 环境中完成。

## 视觉预览

`ContentView` 提供了几个固定横屏尺寸和固定牌局状态的 SwiftUI Preview：

- Bidding - iPhone SE Landscape：`667 x 375`，检查叫地主和小屏横屏。
- Playing - iPhone 15 Landscape：`852 x 393`，检查对局中、待压、过牌和手牌操作区。
- Settlement - iPhone Pro Max Landscape：`932 x 430`，检查结算弹层和大屏横屏。
- Landscape Orientation：用系统横屏方向预览对局中状态。

在完整 Xcode 中打开 Canvas，可以先用这些预览快速检查小屏、标准屏和大屏横屏布局。

## 手动试玩验收清单

在完整 Xcode / iPhone Simulator 中建议至少走一遍：

- 横屏启动后没有竖屏布局、状态栏不占用牌桌空间。
- iPhone SE Landscape、iPhone 15 Landscape、iPhone Pro Max Landscape 三档预览不重叠、不裁切。
- 叫地主阶段能看到当前最高叫分；三家都不叫时会重新发牌。
- 地主确定后底牌翻开，地主头像和角色标识清楚。
- 玩家能点选手牌，合法牌可出，非法牌/压不过时按钮置灰。
- 连续点击提示会循环推荐不同合法牌。
- 无牌可压时显示“要不起，可以不出”。
- 一轮过牌结束后桌面清空，进入“待出/自由出牌”状态。
- AI 剩 1-2 张时有明显红色预警。
- 炸弹 / 王炸后顶部倍数翻倍。
- 一局结束后结算面板显示地主、倍数、三家分数变化和累计分。
- “再来一局”能继续；“清零积分”需要二次确认。
- 退出重进后累计积分和手牌排序偏好仍保留。

## 本地验证

当前环境只有 Command Line Tools，没有完整 Xcode / simctl，所以无法在这里启动 iOS Simulator 做视觉截图验收。

可运行验证：

```sh
sh work/run_checks.sh
```

脚本包含：

- `RulesSmokeTest.swift`
- `AutoGameSmokeTest.swift`
- `LayoutSmokeTest.swift`
- `ProjectConfigSmokeTest.swift`
- `PreviewStateSmokeTest.swift`
- `BiddingSmokeTest.swift`
- `RoundDisplaySmokeTest.swift`
- `HandSortSmokeTest.swift`
- `ScoreResetSmokeTest.swift`
- `ScoringSmokeTest.swift`

这些测试覆盖规则、AI、自动对局、横屏布局预算、工程横屏配置、固定预览状态、叫地主流局、回合展示、排序、积分清零和计分。
