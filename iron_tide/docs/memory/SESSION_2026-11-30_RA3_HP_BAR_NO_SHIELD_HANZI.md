# 战场血条对齐红警3三段色与护盾去汉字显示（2026-11-30）

## 玩家可见改动与实现入口

1. **战场世界血条对齐《红色警戒3》绿/黄/红三段血色**
   - `scripts/ui/hp_bar.gd`：`HpBar.tier_color(frac)` 按 RA3 原版受损阈值（`assets/ra3/expansion/damage/rules.json` 的 `2/3` 与 `1/3`）区分绿（`> 2/3`）、黄（`≤ 2/3`）、红（`≤ 1/3`）；`HpBar.world_fill(_side, frac)` 直接复用 `tier_color(frac)`，己方、敌方、中立的战场血条均按剩余生命比例着三段色，不再按阵营涂装填色。
   - 敌方血条仍保留白色细描边 `rim_for("enemy")` 区分敌我；`HpBar.faction_color(side)` 接口保留不变，不影响涂装与战役原图紫色查询。
   - 批绘制路径（`world_health_bars.gd` + `world_health_bars.gdshader`）与回退绘制路径共用 `world_fill()`，自动一致。

2. **战场头顶与底部面板去掉护盾汉字**
   - `scripts/ui/hp_bar.gd`：
     - `HpBar.readout()` 对己方仅返回纯血量数字 `"%s/%s"`，不再在头顶拼接 `"护盾 N"`；
     - `HpBar.draw_shield()` 在战场头顶仅绘制青蓝色护盾条（有有限盾量时）或青蓝色空心框（非耐久防护状态如铁幕/力场/救援且无有限盾量时），不再绘制“护盾 N”或“防护中”文字；
     - `HpBar.psi_countdown()` 由 `"灵能护盾 %d 秒"` 精简为纯秒数 `"%ds"`（战场头顶与底部选中面板均以紫色显示，自动避开护盾条与血量数字）；
     - `HpBar.draw_readout()` 新增可选参数 `protected: bool = false`，当仅有防护空心框时也将头顶血量数字上抬避让，并在 `scripts/units/unit.gd` 与 `scripts/buildings/building.gd` 同步传入 `shield.protected`。
   - `scripts/ui/shield_readout.gd`：底部选中面板的护盾数值行去掉 `"护盾 "` 前缀，仅以青蓝色显示 `"当前 / 上限"` 或 `"当前"`（如 `"20 / 100"`、`"10"`）；鼠标悬停 `tooltip_text` 仍保留完整护盾来源明细；仅非耐久防护时底部面板保留 `"防护中"` 及悬停明细。

## 验证范围与结果

- 使用 Godot 4.7.2 控制台版（`--headless`、隐藏控制台窗口、独立隔离 `CodexIronTideValidation` 用户目录，不访问玩家存档），输出目录 `.validation/ra3-hp-shield-20261130/`：
  - `tests/shield_catalog_regression.tscn`：**221/221** 通过（exit 0，stderr 空；含新增三阵营红警3绿/黄/红三段色、`HpBar.readout` 不含护盾文字及 `HpBar.psi_countdown` 返回 `"5s"` 断言）
  - `tests/mirror_shield_display_regression.tscn`：**169/169** 通过（exit 0，stderr 空）
  - `tests/tank_shield_regression.tscn`：**144/144** 通过（exit 0，stderr 空，独立隔离目录防 `hud_prefs.cfg` 折叠状态串扰）
  - `tests/world_health_batch_regression.tscn`：**14,561/14,561** 通过（exit 0，stderr 空）
  - `tests/world_hud_batch_regression.tscn`：**2/2** 通过（exit 0，stderr 空）
  - `tests/water_relay_regression.tscn`：**78/78** 通过（exit 0，stderr 空）
  - 合计 **15,175 项检查全绿通过，0 失败，0 报错**。
- **未验证范围**：未打开有头图形窗口实机目检（`ground_capacitor_visual_regression.tscn` 要求非 headless 显示器，本次按规范未开启窗口）；不同缩放下的战场视觉观感、敌我辨识度与文字排版待实机试玩确认。
