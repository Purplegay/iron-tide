# 会话交接：肉鸽远征敌人增援三阵营混合与三路入场（2026-11-30）

## 实际改动入口
1. `scripts/expedition/campaign.gd`
   - 重做 `wave_units(stage, elite, tactic, convoy_raid, wave, naval)`、`defense_wave(stage, wave, elite, tactic, naval)` 与 `preview_wave_units(stage, route, wave_index)`。
   - 引入按章节（0–5，对应 1–30 关）递增的三阵营陆军三联组 `GROUND_MIX`（含第 10/15 关主题配置 `STAGE_GROUND_MIX`）、免机场三阵营空军池 `AIR_MIX`（`JUMPJET`/`SCHP`/`DISK`/`ZEP`）、海图三阵营海军池 `NAVAL_MIX`（`DEST`/`HYD`/`CARRIER`/`DRED`/`BSUB`）与三阵营防守组合 `DEFENSE_GROUPS`。
   - 精英战术追加单位（`rapid_raiders` / `armor_column`）改为跨三阵营轮换，且保持严格步兵/载具分类与战前情报高亮一致；新增 `naval_fallback_unit(id)` 作为无有效大水域时的同阵营陆军回退映射。
2. `scripts/expedition/escort_raids.gd`
   - 护送车队超时空侵袭调用 `Campaign.wave_units(..., true, raid_index + 1, false)`，使护送侵袭同样按波次轮换盟/苏/尤三阵营地面单位。
3. `scripts/world/american_paradrop.gd` & `scripts/units/allied_abilities.gd`
   - 扩展 `launch_story_manifest` 支持 `side` 参数，新增 `launch_manifest(...)` 支持 `para_order_goal`（落地自动攻击移动）、`para_elite_tactic`（同步套用精英加成）与 `para_drop_span`（按编队宽度展开投放线）。
   - `launch_story` 对水平同 `y` 边缘入场跳过多余 `para_approach` 绕飞。
   - `open_ground` 接收 `clearance` 半径：步兵（`<=10`）完全保持原 4 圈 28px 逻辑不破坏原版伞兵回归；载具（`>10`）扩展至 8 圈并校验建筑占位与单位半径间距，`descend()` 落地后自动执行 `para_order_goal` 的攻击移动。
   - `allied_abilities.gd::disguise_visual` 增加 `or unit.special.has("para_height")`，防止伞降中的幻影坦克（`MGTK`）在半空伪装成树。
4. `scripts/expedition/objectives.gd`
   - 重写 `wave()`：自动选择存活敌方房 `_wave_enemy_side()`，按 `air` / `naval` / 地面分流：
     - 地面单位（步兵+载具）：按每机最多 5 单位分批调用 `Drop.launch_manifest` 从最近水平边缘飞入并伞降，带降落伞着陆后自动向 `goal` 攻击移动；极端无法投放时回退地面生成。
     - 空军单位：按 `_air_edge_origin(home)` 从靠近敌营的地图边缘以 `air_lift = 1.0` 编队飞入并攻击移动至 `goal`。
     - 海军单位：通过 `_main_naval_zone()`（缓存最大 `>=25` 格通航水区）与 `_find_naval_warp_spot()` 在远离玩家基地且净空的水域经 `WARPOUT`（视野内叠加 `CHRONOTG` 与 `ChronoMinerTeleport` 音效）超时空入水并沿水路攻击移动至 `nearest_reachable(goal, at, true, 80)`；无可用水区时自动回退为同阵营地面伞降单位。

5. **未来科技亮白色敌方增援涂装（`#f4f8ff`）**
   - `scripts/core/house_color.gd`：新增 `EXPEDITION_REINFORCEMENT_HEX := "#f4f8ff"` 与 `expedition_reinforcement(node, side)` 判定（仅对敌方 AI 阵营的远征增援单位生效），在 `apply_to()` 中覆写房色为亮白色，走既有 `house_remap.gdshader` 保留全部 16 级原版体素/SHP 明暗层次。
   - `scripts/world/american_paradrop.gd` / `scripts/expedition/objectives.gd` / `scripts/expedition/escort_raids.gd`：为空降运输机 `PDPLANE`（及降落伞）、伞降陆军、边缘空军、超时空海军与护送侵袭兵统一打标 `expedition_reinforcement_paint = true` 并即时 `refresh_house_color()`。
   - `scripts/units/unit_logistics.gd` / `scripts/units/soviet_advanced.gd` / `scripts/units/unit.gd`：航母/驱逐舰舰载机（`HORNET`/`ASW`）与 V3/无畏/雷鸣导弹（`V3ROCKET`/`DMISL`/`CMISL`）继承亮白色涂装。
   - `scripts/ui/minimap.gd` / `scripts/save/battle_snapshot.gd`：小地图同步按 `u._col` 绘制亮白点；检查点读档自动恢复亮白色涂装；心控转为友军时切玩家色，释放回敌方后自动恢复亮白色。

## 实测结果（无头隔离环境）
- 因当前主工作区存在其他并发会话未提交的编译错误（`scripts/buildings/production_exit.gd:129,134`、`scripts/world/ai_wall_builder.gd:164`），使用基于 `HEAD` 叠加本次改动文件（及 `research.gd` 以核验研究面板测试）的隔离测试副本运行 Godot 4.7.2 无头测试，隔离 `APPDATA`/`LOCALAPPDATA` 与 `CodexIronTideValidation` / `IronTidePoolResearchValidation`：
  - 新增 `tests/expedition_mixed_wave_regression.tscn`：**36/36 通过（0 失败）** — 验证全 30 关三阵营混合、海图 `exp_fortress` 三路入场（陆军伞降+空军边缘+海军超时空）、运输机/陆/空/海全员 `#f4f8ff` 亮白色涂装与常规敌军区分、心控切玩家色与释放复白、`MGTK` 伞降不伪装、中途存读档续降与亮白保留、内陆图 `ore_frontier` 无海军刷出。
  - 更新 `tests/expedition_defense_regression.tscn`：**44/44 通过（0 失败）**
  - 更新 `tests/expedition_elite_persistence_regression.tscn`：**22/22 通过（0 失败）**
  - 更新 `tests/expedition_pool_research.tscn`：**241/241 通过（0 失败）**
  - `tests/american_paradrop_regression.tscn`：**32/32 通过（0 失败）**
  - `tests/expedition_convoy_cases.gd`：**56/56 通过（0 失败）**
  - 更新 `tests/expedition_field_missions_regression.gd`（波次情报断言已同步，该套件其余 154/155 通过，仅 1 项与本次无关的 `outpost starts offline` 在 clean HEAD 基线出现）。

## 待验证范围
- 有头窗口实机试玩：载具挂降落伞视觉高度与阴影观感、海图超时空入水特效与音效混音、边缘空军入场节奏与长局难度平衡。
- 主工作区并发改动（`production_exit.gd` / `ai_wall_builder.gd`）合拢后的全工作区联合烟测。
