# 控制与心灵控制阵营色修复记录（2026-12-01）

## 问题根因

1. **单位与建筑按自身模板 `faction` 而非当前所属阵营解析房色**
   - `Unit.refresh_house_color()` / `Unit.setup()` 与 `Building.refresh_house_color()`（除 `CAOILD` 特判外）直接传入 `_faction_hex(self.faction)`。
   - 在无显式 `skirmish_config.houses` 配色列表的对局（1v1 远征、战区指挥、无 `houses` 遭遇战、单位测试场 `gm_unit_lab`、常规任务）中，`HouseColor.color_for_side()` 回落到 `enemy_color_for(faction_hex)`，导致敌方（如尤里紫 `#a867cb`）心控或占领异阵营单位/建筑（如盟军灰熊 `#57a8ff`、苏军犀牛 `#ff5b4a`、中立民房）时，仍按目标原始阵营做撞色避让而变成红/蓝/青/灰等错误颜色。
   - `Battle.spawn_unit()` 先调用 `u.setup()` 再赋值 `u._combat_world = self`，导致新生成的非己方异阵营单位首次上色时无法读取战场所属阵营。
   - `HouseColor.color_for_side("neutral", ...)` 未兜底返回中立灰，在非战役图中回中立时误入 `enemy_color_for()`。

2. **多子阵营同侧战役与远征亮白增援未按控制者继承涂装**
   - 《时空转移》（`yr_time_shift`）：同为 `side == "enemy"` 的盟军（蓝）与尤里（紫）仅按目标自身 `faction == "yuri"` / `time_shift_native_house` 判定，导致尤里心控玩家苏军坦克误变盟军蓝。
   - 《时光倒流》（`yr_allied_first`）：玩家新造单位无 `allied_first_room`，被敌方尤里心控后未进入房间映射分支而误变红；`Soviet2House` 被尤里心控仍保持深红。
   - 《智力游戏》（`yr_allied_finale`）：`YuriCountry`(hue 211) 与 `Yuri2`(hue 191) 心控玩家单位回落默认 hue 201；盟军百合子魅惑苏军步兵误变苏军红。
   - 《首脑游戏》（`yr_head_games`）：左右分翼（wing 0 / wing 1）心控玩家单位未继承分翼紫阶。
   - 远征亮白增援（`#f4f8ff`）：被另一敌方 AI 心控仍卡白色；亮白增援尤里心控玩家单位未同步亮白。

3. **联动组件与存读档缺口**
   - `yuri_support.gd` 心灵控制器超武在 `change_side` 之后才写 `dominator_source`，且切换控制者时未清理残留旧 `controller`/`psi_controller`。
   - `R3REAPERTURRET` 转属时未同步更新内部 `ReaperMount` 的 `side` 与房色；`Ra3ExpansionModel.sync_pose()` 未即时同步 `house_color` uniform。
   - `Unit` 阵营色激光（`IsHouseColor=yes`）使用 `HouseColor.color_for_side(side, "")` 而非 `_col`。
   - `BattleSnapshot.restore()` 仅对 4 关尤复战役和少数特判刷新房色，未对所有恢复单位与建筑刷新受控房色。

## 实际改动文件

- `iron_tide/scripts/core/house_color.gd`：中立 `side == "neutral"` 兜底灰；新增 `paint_identity()` / `_resolved_control_paint()`；扩展 `expedition_reinforcement()` 与 `apply_to()` 支持 `control_paint` 优先解析并兼容旧档存活控制者回推，修复《时空转移》《时光倒流》《智力游戏》《首脑游戏》多子阵营控制着色。
- `iron_tide/scripts/world/battle.gd`：新增 `house_faction(owner_side)`；`spawn_unit()` 绑定 `_combat_world` 后刷新非己方单位房色。
- `iron_tide/scripts/units/unit.gd`：新增 `_house_owner_faction()` 统一用于 `setup()` 与 `refresh_house_color()`；`refresh_house_color()` 覆盖全部 `_ra3_model`；`IsHouseColor` 激光改用 `_col`。
- `iron_tide/scripts/buildings/building.gd`：`refresh_house_color()` 统一改用 `battle.house_faction(side)`；同步更新 `R3REAPERTURRET` 的 `ReaperMount`。
- `iron_tide/scripts/buildings/ra3_reaper_emplacement.gd`：`mount()` 创建 `ReaperMount` 后立即刷新房色。
- `iron_tide/scripts/units/ra3_expansion_model.gd`：`sync_pose()` 同步 `house_color` uniform 与 `SubViewport.UPDATE_ONCE`。
- `iron_tide/scripts/units/allied_abilities.gd`：`change_side()` 新增可选 `source` 参数，维护纯视觉 `special.control_paint`（同步覆盖运输车乘员）并清理被顶替的旧 `controller`/`psi_controller`；在 `apply_mind_control()` 与工程师占领传入 `source`。
- `iron_tide/scripts/world/yuri_support.gd`：心灵控制器超武向 `change_side()` 传入 `source`。
- `iron_tide/scripts/units/yuriko.gd`：精神魅惑记录 `psi_controller` 并传入 `change_side()`，释放时清理。
- `iron_tide/scripts/units/civilian_orders.gd`、`iron_tide/scripts/world/slave_mining.gd`：驻军占领与奴隶解放向 `change_side()` 传入触发者。
- `iron_tide/scripts/save/battle_snapshot.gd`：读档恢复全部字段后统一调用 `object.refresh_house_color()`。
- `iron_tide/tests/mind_control_color_regression.gd/.tscn`：新增全覆盖回归测试。

## 验证范围与结果

- 验证方式：Godot 4.7.2 无头模式 + 隔离存档（`CodexIronTideValidation/MindControlColor`，隐藏控制台窗口，不触碰玩家正式存档）。
- 新增专项 `tests/mind_control_color_regression.tscn`：**54/54 通过，0 失败，退出码 0**。
- 既有相关回归：
  - `tests/yr_campaigns_house_colors.tscn`：**29/29 通过，退出码 0**。
  - `tests/yr_mind_control_link.tscn`：**18/18 通过，退出码 0**。
  - `tests/mind_control_audio_regression.tscn`：**34/34 通过，退出码 0**。
  - `tests/allied_abilities_regression.tscn`：**240/240 通过，退出码 0**。
  - `tests/yuriko_score_regression.tscn`：百合子魅惑/举起房色与存读档断言均通过（该套件另有 9 项与本次无关的探索曲目/立绘既有失败）。
  - `tests/special_mechanics_regression.tscn`：全部油井占领与读档房色断言均通过（该套件另有 6 项与本次无关的军犬绕障啃咬既有失败）。
- 待验证范围：有头实机窗口下的 2D/3D 单位与建筑心控即时变色及解控还原视觉观感待试玩目视确认。
