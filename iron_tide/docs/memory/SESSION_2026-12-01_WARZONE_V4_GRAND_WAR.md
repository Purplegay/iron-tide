# 会话记录：2026-12-01 单机 SLG《铁潮：战区指挥》V4 史诗大兵团与局外军工改造重构

## 需求背景与目标
- 解决“SLG 现在小打小闹、军队太少”的问题：将单局重塑为 **40 分钟快节奏一把**，中后期可迅速形成 **50~60 单位大兵团会战**；
- 解决“敌人只有军队、缺乏前线与后排层次”的问题：为敌方战略据点引入 **前线军营（会波次出兵）、重装副大本营（副建造厂+兵营+战车工厂+后排电厂）与总司令部大本营**，并让双方所有兵种在 RTS 与自动战斗中严格按 **前线 / 中坚 / 后排** 立体纵深交锋；
- 引入 **超时空转移** 等战略指令与战场 Buff（支持切敌后排、铁幕护盾、空降伞兵、战地超频、间谍断电、轨道轰炸）；
- 扩展战局外可玩深度：设计 **「军工改造局」**，为 3 套开局战略学说、全部 12 类基地建筑（2 选 1 改装）与全部 28 种作战单位打造独特战略与 RTS 改造特技。

## 实际改动入口
- `scripts/warzone/armory.gd`（新增）：定义 3 套战略学说（`swarm` 钢铁洪流 / `blitz` 闪电超时空 / `fortress` 重工超武）、12 类基地建筑 24 项 2 选 1 改造方案、28 种兵种 `front/mid/rear` 定位与专属改造特技、6 大战区战略指令与 4 种军团 Buff，提供 `compute_armory_effects()` 统一聚合。
- `scripts/autoload/meta_progress.gd`：新增 `warzone_doctrine`、`warzone_building_mods_unlocked`、`warzone_building_mods_equipped`、`warzone_unit_mods_unlocked`、`warzone_unit_mods_disabled` 持久化存档与购买/装配/开关接口（完全向后兼容旧档）。
- `scripts/warzone/world_map.gd`：调整为 36 回合 40 分钟节奏，`MAX_LEGION_UNITS` 10 → 24（科技满 30），`MAX_PLAYER_LEGIONS` 6 → 8，税收/采矿/矿场提速与维护下调；开局双军团扩容至 12 + 10 编队，敌军按前线军营（8~11）、副大本营（14~18）、总司令部（24+波次增援）分层扩容；新增 `enemy_site_tier()`。
- `scripts/warzone/rules.gd`：升级 `enemy_battle_mode()` 为 4 级（`army_only` / `camp` / `forward_base` / `hq`），新增 `formation_breakdown()`、`allied_support_legions()`、`strategic_energy_max/regen()`，将兵营人海半运力、车厂运力、局外建筑/单位改造与战略 Buff 全部接入补给、经济、视野、预演与分层自动结算。
- `scripts/warzone/manager.gd`：升级 `SAVE_VERSION = 6`，实现开局学说预设（起手 `$2,100`、保持霜港 0 采矿车自建铁律）、`recruit_at_base_batch()` / `recruit_units_batch()`（×1/×3/×5 批量出兵 + 双倍克隆仓 + 出厂复合装甲）、`toggle_engagement_support()`（联合协同参战 + 按 `warzone_legion_id` 分军团精确回写）、`can_cast_strategic_power()` / `cast_strategic_power()` 6 大指令，以及回合末防塔自动炮击、国库 8% 利息、实验室自动破译蓝图、维修厂废铁回收与英雄破基掠夺。
- `scripts/warzone/battle_runtime.gd`：实现 `_find_layered_spawn_spot()` 三层立体大兵团布阵（支持 50~60 单位）、`_setup_enemy_projection()` 敌方 4 级基地与 `_tick_enemy_base_waves()` 有限波次增援、超时空突袭前锋切敌后排、铁幕前排 15 秒无敌护盾（原生 `convoy_invulnerable`）、间谍 EMP 25 秒低电停塔与停产、首帧加载尖峰防误判保护及全部局外改造实战属性接入；清理 `minimap_markers()` 重复红标消除小地图重影。
- `scripts/warzone/screen.gd` & `scripts/warzone/map_canvas.gd`：顶栏新增战略能量与「军工改造局」入口，左侧新增 6 指令悬浮快捷条与地图瞄准施放，招募窗新增 ×1/×3/×5 批量出兵与前线/中坚/后排标签，开局窗新增战略学说切换，战前简报新增前线/中坚/后排对比、Buff 徽章与一键勾选联合协同军团；大地图节点标牌新增 `敌军营 / 副大本营 / 总司令部 / ⚡EMP` 醒目标识。
- `tests/warzone_v4_grand_war_regression.gd/.tscn`（新增）及 `warzone_slg_regression.gd` / `warzone_enemy_army_only_regression.gd` / `warzone_enemy_marks_regression.gd`（同步 V4 敌方基地与大兵团规则）。

## 验证方法与结果
- 全部使用 Godot 4.7.2 无头模式与 `.validation\CodexIronTideValidation\*` 隔离存档目录，共 11 套战区专项回归 **537 / 537 项全通过，0 失败，退出码 0**：
  - `warzone_v4_grand_war_regression.tscn`：**57 / 57**
  - `warzone_slg_regression.tscn`：**168 / 168**
  - `warzone_mcv_wf_rules_regression.tscn`：**61 / 61**
  - `warzone_tech_march_recruit_regression.tscn`：**52 / 52**
  - `warzone_tech_buildings_defense_regression.tscn`：**45 / 45**
  - `warzone_mine_refinery_regression.tscn`：**44 / 44**
  - `warzone_defense_map_placement_regression.tscn`：**30 / 30**
  - `warzone_enemy_army_only_regression.tscn`：**21 / 21**
  - `warzone_enemy_marks_regression.tscn`：**20 / 20**
  - `warzone_no_ap_alert_regression.tscn`：**20 / 20**
  - `warzone_drag_and_dock_anim_regression.tscn`：**19 / 19**
- 待验证范围：有头实机窗口下 50~60 单位大规模会战视觉观感与帧率、军工改造局弹窗滚动排版、左侧战略指令条与 3D 沙盘避让效果，以及 40 分钟完整通关经济曲线手感。
