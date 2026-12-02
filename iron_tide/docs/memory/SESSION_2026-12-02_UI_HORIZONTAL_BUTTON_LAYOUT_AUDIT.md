# 全仓 UI 操作按钮组横排与 `HFlowContainer` 多分辨率巡检交接（2026-12-02 · v0.37）

## 背景与根因

用户反馈技能抽卡顶栏三枚按钮（「每日免费单抽 · 免费」「抽 1 次」「抽 10 次」）竖排堆叠并要求「横着放，检测其他所有」。

根因查实：Godot 4 中 `HFlowContainer` 的默认最小宽度仅等于**最宽单个子节点的宽度**。当它作为 `HBoxContainer` 的子节点且同级兄弟节点设置了 `SIZE_EXPAND_FILL` 时，`HBoxContainer` 只会给 `HFlowContainer` 分配单按钮宽度，导致其中的多枚操作按钮在任意分辨率（1280×720 / 1600×900 / 2048×1152）下都被迫折行成右对齐竖排。

## 全仓巡检范围与 5 处修复明细

通过无头多分辨率自动化巡检覆盖 `meta`（全 8 页签含技能卡池 3 支付态与英雄契约）、`furnace_demo`、`expedition`（开局 + 5 营地页签）、`yuriko_school`（全 6 页签含待分配好感升级与礼物商店）、`paint`、`lobby`、`campaign_command`、`settings`、`cg_collection`、`main`、`warzone`、`chronicles_tps` 全部 `HFlowContainer` 与操作按钮组，共定位并修复 5 处实际问题：

1. **技能抽卡顶栏操作组**（`scripts/ui/skill_pool_view.gd`）：
   - 将 `DrawControls` 从 `HFlowContainer` 改为 `HBoxContainer`（`ALIGNMENT_END`，`separation = 6`），统一三枚抽卡按钮高度为 `36px`。纯钻石、技能券、混合支付三态在 1280×720 / 1600×900 / 2048×1152 下均严格单行横排且无视口右越界。
2. **百合子好感升级底部浮坞**（`scripts/screens/yuriko_school.gd`）：
   - 原 `AffinityChoices` 为 `HFlowContainer` 且 `AffinityChoicesDock` 初始宽 460px，导致 1280×720 与 1600×900 下 3 枚选项按钮折成 2 行，同时 `layout_bubbles()` 以折行前单行高度定位，使第 3 枚按钮顶出屏幕底边（720p 下 `end.y = 770`、900p 下 `end.y = 950`）。
   - 修复为 `HBoxContainer`（字号 13、内边距 7×5、图标 16px、间距 5px）并按真实最小宽度与 `maxf(540.0, side * 1.18)` 放宽浮坞，三分辨率下均单行横排且严格贴合屏幕底边内。
3. **百合子礼物商店行**（`scripts/screens/yuriko_school.gd`）：
   - 保留原按钮报价文案与图标不变，收紧礼物行两按钮为字号 15、内边距 7×6、`h_separation = 8`，使 1280×720（行宽 590px）下「赠送 ×1」与「购买 ×1」稳稳并排在同一行，不再竖向折行。
4. **英雄契约完成奖励卡**（`scripts/ui/hero_contract_reward.gd`）：
   - 将原单一 `HFlowContainer` 拆为独立标题行（`HBoxContainer`：图标 + 标题）与独立操作按钮行（`RewardActions_<id>`），双卡并排时「技能演示」「快速装配」「升级」统一横向并排在一行，不再被标题拆成两行。
5. **驻防基地商店碎片兑换按钮**（`scripts/screens/meta_screen.gd`）：
   - 将 `_refresh_shop()` 中两枚 320px 宽胜利券碎片兑换按钮放入 `ShopExchangeRow` 横向并排，不再在 `VBoxContainer` 中竖排拉满整行。

## 验证范围与结果

- **引擎与环境**：Godot 4.7.2 无头控制台（`Godot_v4.7.2-stable_win64_console.exe --headless`），独立隔离 `APPDATA` / `custom_user_dir`，不触碰玩家存档。
- **通过的自动化回归（合计 1,189 / 1,189，0 失败）**：
  - 新增 `tests/ui_flow_layout_regression.tscn`：**425 / 425**（1280×720 / 1600×900 / 1920×1080 三分辨率覆盖上述全部 5 处场景及远征开局/5 营地页签零塌缩竖排、零越界）；
  - 更新 `tests/skill_pool_ui_regression.tscn`：**84 / 84**（新增多分辨率 `DrawControls` 横排顺序与视口内边界断言）；
  - `tests/meta_screen_layout_regression.tscn`：**63 / 63**；
  - `tests/hero_progression_layout_b_regression.tscn`：**55 / 55**；
  - `tests/daily_free_draw_dot_regression.tscn`：**23 / 23**；
  - `tests/yuriko_bonds_regression.tscn`：**539 / 539**。
- **未验证 / 待确认范围**：
  - 本次验证全部在无头模式完成，未打开有头窗口做实机视觉目检；
  - `yuriko_school_regression.tscn` 完整长程测试（含 3D 骨架动画帧检查）在本轮未跑出终态结果，留待后续单跑复核；礼物按钮图标、报价文案与布局已由 `ui_flow_layout_regression.tscn` 实测覆盖。
