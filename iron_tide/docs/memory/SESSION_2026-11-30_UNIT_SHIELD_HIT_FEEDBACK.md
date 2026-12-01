# 单位全护盾受击反馈统一修复（2026-11-30）

## 问题定位

- 在 `scripts/units/unit.gd::receive_hit()` 中，此前仅统计 `TankHero.Shield.amount(self)` 的吸收量 `shield_absorbed`（仅覆盖重装英雄静止蓄盾与炉火壁垒两种护盾），并仅依据该变量控制护盾受击飘字（`TankHero.Shield.hit_caption`）、血条免闪白（`_hp_flash` / `_hp_ghost`）、以及阻断常规红字伤害飘字。
- 其余 18 种单位有限耐久护盾（远征护盾、折光护盾、废铁装甲、模块封装、余光护镜、发射隔舱、深潜耐压、护航弹仓、余波接力、电台掩护、补弹残盾、停机护罩、泅渡护盾、极限脱身、电磁夺盾、线圈护套、电能回收、停堆应急盾、车队救援护盾）虽然正常扣除护盾并挡伤，但 `shield_absorbed` 仍为 `0`，导致受击时：
  1. 不触发青色 `护盾 -X`（己方）或 `护盾受击`（敌方）飘字；
  2. 完全挡下伤害时反而飘出红色 `0`；
  3. 血条误触发白闪（`_hp_flash = 1.0`）与残影更新。

## 实际改动

1. **`scripts/units/unit.gd`（`receive_hit`）**：
   - 利用 `leizhu_shield_input` 到 `leizhu_absorbed` 之间严格只包含 19 种有限耐久护盾吸收的特性，并补充车队救援护盾吸收量 `convoy_shield_absorbed`（增加 `final_dmg > 0.0` 防护避免负伤害治疗误操作），汇总得到全链路吸收总量 `total_shield_absorbed := leizhu_absorbed + convoy_shield_absorbed`，与 `scripts/ui/shield_readout.gd` 展示的全部 20 种单位有限护盾严格对齐（不含比例减伤/矿斗配重等非护盾项）。
   - 保留 `TankHero.Shield.record_hit(...)` 对重装英雄 `LAST_HIT` 元数据的原语义写入不变。
   - 将护盾受击飘字（`Effects.spawn_text` + `TankHero.Shield.hit_caption` + 己方视野门控）、免血条闪白与免残影条件（`total_shield_absorbed <= 0.0 or final_dmg > 0.0`）、以及常规红字伤害飘字门控（`total_shield_absorbed <= 0.0`）统一切换至 `total_shield_absorbed`。
   - 同步将嘲讽解除 `progression_expansion.gd::contact` 与航母舰载机受击加力 `expansion_talents.gd::injured` 对齐至全护盾吸收总量。
2. **`tests/shield_catalog_regression.gd`**：
   - 在 `shield_case`（覆盖 19 种单位护盾）、`other_shields`（废铁装甲）、`stacking`（多层叠盾）以及新增的 `enemy_and_convoy_feedback`（视野内敌方单位 `护盾受击` 与车队救援护盾）中，补充共计 64 项断言，验证完全吸收时 `_hp_flash == 0.0`、青色护盾飘字且无红字 `0`，以及破盾溢出时 `_hp_flash == 1.0` 并合并上报护盾与生命扣除。

## 验证范围与证据

- 验证环境：Godot 4.7.2 控制台版（`--headless`、隐藏控制台窗口、独立隔离 `CodexIronTideValidation` 用户目录），证据目录 `C:\Users\admin\IronTide\.validation\unit-shield-hit-feedback-20261130\`：
  - `tests/shield_catalog_regression.tscn`：**285/285** 通过（`failed=0`；本次新增 64 项断言全通过；我们改动文件 0 报错，但 stderr 伴随工作区其他未提交文件 `ai_wall_builder.gd:164` / `objectives.gd:501` 的解析日志）
  - `tests/shield_damage_paths_regression.tscn`：**254/254** 通过（`failed=0`，stderr 空）
  - `tests/tank_shield_regression.tscn`：**144/144** 通过（`failed=0`，stderr 空）
  - `tests/mirror_shield_display_regression.tscn`：**169/169** 通过（`failed=0`，stderr 空）
  - `tests/water_relay_regression.tscn`：**78/78** 通过（`failed=0`，stderr 空）
  - 合计 **930/930** 项检查通过，0 失败。
- **未验证范围**：未打开有头图形窗口实机目检飘字渲染位置与高密度混战叠加可读性；`brutal_three_regression.tscn` 需带 `use_custom_user_dir` 副本运行，本次未改动建筑护盾逻辑故未重跑该项。
