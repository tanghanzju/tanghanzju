# 技能斗地主 MVP（无技能版）

这是「技能斗地主」第一版 MVP：先完成传统单机斗地主，不包含技能系统。App 内标记为「无技能MVP」，后续技能版可以在此基础上继续扩展。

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

如果系统尚未选择完整 Xcode，脚本会提示如何用 `xcode-select` 切换。

工程已配置：

- 仅 iPhone。
- 横屏方向。
- 全屏显示。
- 隐藏状态栏。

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
- `BiddingSmokeTest.swift`
- `RoundDisplaySmokeTest.swift`
- `HandSortSmokeTest.swift`
- `ScoreResetSmokeTest.swift`
- `ScoringSmokeTest.swift`

这些测试覆盖规则、AI、自动对局、横屏布局预算、工程横屏配置、叫地主流局、回合展示、排序、积分清零和计分。
