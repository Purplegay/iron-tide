# RA3 苏联指挥官机密协议（Top Secret Protocols）迁移交接 · 2026-12-03

本交接记录用于给下一位接手者直接续作 **苏联 (RA3) 指挥官机密协议**。包含已查实的 RA3 SDK 原版 XML 数值、本轮已落地的规则/战场/特效代码，以及剩余待完成的 HUD 面板、回归测试与验收项。

---

## 1. 既有资源与数据（开局前已由 `import_soviet_protocols.py` 生成）

- 提取/编译脚本：`tools/ra3_mirage/import_soviet_protocols.py`（依赖 `refs/ra3-sdk/installed/SAGEXML` 与 `refs/ra3-t1-protocols`）
- 节点树配置：`iron_tide/data/ra3_soviet_protocols.json`
  - 15 个节点（3 列 × 5 级），`initial: 1`、`rate: 1.0` XP/秒、`ranks: [360, 360, 360, 360, 360, 360, 360, 360, 360, 0]`（Rank 1→10，每次升级 +1 点，最多 10 点）
- 图标资源：`iron_tide/assets/ra3/t1_soviet/protocols/Button_PlayerPower_*.png`（共 15 张，已导入 `.import`）
- 音频清单与素材：`iron_tide/data/ra3_t1_protocol_audio.json` + `iron_tide/assets/ra3/t1_soviet/protocol_audio/*.wav`（6 组事件、17 条 WAV，已导入 `.import`）
  - `r3sfx_p_bounty` (`SOV_CashBounty`)
  - `r3sfx_p_toxic` (`SOV_ToxicCorrosion_Launch`)
  - `r3sfx_p_sat` (`SOV_MagneticSatellite3_Start`)
  - `r3sfx_p_orbit` (`SOV_OrbitalDrop_SatteliteImpactExplosion1`)
  - `r3sfx_p_poison` (`SOV_DesolatorBomber_Beacon`)
  - `r3sfx_p_pull` (`SOV_MagneticSatellite_Attack`)

---

## 2. 已核对的 RA3 SDK 原版 XML 数值表

以下参数均直接核对自 `refs/ra3-sdk/installed/SAGEXML/`（距离按工程既有比例 `× 1.5` 换算）：

| 索引 | SDK ID | 中文名 | 级/前置 | 类型 | 冷却 | 原版 XML 依据与核心数值 |
|---:|---|---|---:|---|---:|---|
| 0 | `PlayerTech_Soviet_CrushPuppies` | 碾压强化 | Lv1 / -1 | 被动 | 0s | `Weapon.xml:SovietCrushWeapon`：`LeechPercentMaxHealthDamageNugget PercentMaxHealthToTake="50%"`（碾压回复目标最大生命 50%） |
| 1 | `PlayerTech_Soviet_TerrorDroneEggs` | 恐怖机器人奇袭 | Lv1 / -1 | 被动 | 0s | `Includes/SovietTerrorDroneSpawnUpgradePlayerPower.xml`：己方载具阵亡 20% 概率原地生成 `R3S_DRONE` |
| 2 | `PlayerTech_Soviet_ProductionKickbacks` | 现金悬赏 | Lv1 / -1 | 地点 | 120s | `SovietProductionKickbackHelper.xml`：半径 `100×1.5=150`，持续 `30s`，标记目标阵亡返还 `25%` 造价 |
| 3 | `PlayerTech_Soviet_IrradiateTarget` | 毒素腐蚀 | Lv2 / 0 | 目标 | 150s | `PlayerPowerIrradiateTargetWeapon` + `IrradiatedTargetDamageDealer` + `DesolatorField_IrradiatedTargetDeath`：每 `0.1s` 造成 `10` 点辐射伤害；被治疗/维修清除；移动每 `25×1.5=37.5` 留 `10s` 毒液节点；死亡留下 `30s`、半径 `80×1.5=120`、每 `0.5s` `20` 辐射伤害的毒云 |
| 4 | `PlayerTech_Soviet_OrbitalRefuse_Rank1` | 轨道垃圾投放 I | Lv2 / 1 | 地点 | 180s | `OrbitalRefuseSpawner/Effect` + `Weapon.xml`：预警 `3s`，主残骸 `1` 枚（伤 `300`→边缘 `75`，半径 `75×1.5=112.5`），额外残骸上限 `3` 枚（每枚 `200` 伤、半径 `30`，优先消耗磁力卫星轨道库） |
| 5 | `PlayerTech_Soviet_DesolatorBomb_Rank1` | 辐射空袭 I | Lv2 / 2 | 地点 | 180s | `OCL_SpecialPower_DesolatorBomb_Level1` + `DesolatorField_DesolatorBomb`：信标预警，1 架轰炸机投弹，生成 `30s`、半径 `150×1.5=225` 毒区（每 `0.1s` `20` 辐射伤 + 伤建筑内 1 名驻军） |
| 6 | `PlayerTech_Soviet_MagneticSatellite_Rank_1` | 磁力卫星 I | Lv3 / 3 | 地点 | 120s | `MagneticSatelliteEffectSpawnerLvl1/EffectLvl1`：延迟 `2s`，持续 `8s`，吸取半径 `30×1.5=45`，仅吸 T1 非铁幕地面/水面载具，吸顶销毁并存入 `orbit_store` |
| 7 | `PlayerTech_Soviet_OrbitalRefuse_Rank2` | 轨道垃圾投放 II | Lv3 / 4 | 地点 | 240s | 预警 `6s`，主残骸 `2` 枚（各伤 `500`→边缘 `125`，半径 `125×1.5=187.5`），额外残骸上限 `5` 枚；解锁时按 `LeechRechargePercentFromSpecialPower` 继承 Lv1 冷却比例 |
| 8 | `PlayerTech_Soviet_DesolatorBomb_Rank2` | 辐射空袭 II | Lv3 / 5 | 地点 | 180s | 2 架轰炸机侧翼偏移 `±50×1.5=±75` 投弹，继承 Lv1 冷却比例 |
| 9 | `PlayerTech_Soviet_MagneticSatellite_Rank_2` | 磁力卫星 II | Lv4 / 6 | 地点 | 150s | 延迟 `2s`，持续 `13s`，吸取半径 `40×1.5=60`，吸取 T1+T2 载具，继承 Lv1 冷却比例 |
| 10 | `PlayerTech_Soviet_OrbitalRefuse_Rank3` | 轨道垃圾投放 III | Lv4 / 7 | 地点 | 300s | 预警 `9s`，巨型空间站残骸 `1` 枚（伤 `1500`→边缘 `375`，半径 `175×1.5=262.5`），额外残骸上限 `7` 枚，继承 Lv2 冷却比例 |
| 11 | `PlayerTech_Soviet_DesolatorBomb_Rank3` | 辐射空袭 III | Lv4 / 8 | 地点 | 180s | 3 架轰炸机三角编队投弹，继承 Lv2 冷却比例 |
| 12 | `PlayerTech_Soviet_MagneticSatellite_Rank_3` | 磁力卫星 III | Lv5 / 9 | 地点 | 180s | 延迟 `5s`，持续 `18s`，吸取半径 `50×1.5=75`，吸取全等级（含 T3）载具，继承 Lv2 冷却比例 |
| 13 | `PlayerTech_ProductionBonus_Soviet` | 大规模生产 | Lv5 / 10 | 被动 | 0s | `PlayerSpellBook.xml:GiveProductionBonusSpecialPower`：`BuildCostBonus="-25%"`（己方所有单位与建筑造价 ×0.75） |
| 14 | `PlayerTech_Soviet_MagneticSingularity` | 磁力奇点 | Lv5 / 11 | 地点 | 120s | `MagneticSingularityEffectSpawner/Effect`：延迟 `5s`，持续 `10s`，半径 `200×1.5=300`，向心牵引瘫痪地面/水面单位并击杀步兵（排除恐怖机器人） |

**关键护甲校准（`GlobalData/Armor.xml`）**：
- `RADIATION` 伤害倍率：步兵 `100%`，载具/水面舰船 `5%`，建筑 `0%`，恐怖机器人 (`SovietScoutVehicleArmor`) `0%`。

---

## 3. 本轮已完成的代码与接入点

1. **数据与音频加载**：
   - `iron_tide/scripts/autoload/game_data.gd`：新增 `_load_yr_pack("ra3_t1_protocol_audio.json")` 与 `_load_json("ra3_soviet_protocols.json")`。
2. **核心规则引擎（新建）**：
   - `iron_tide/scripts/rules/ra3_soviet_protocols.gd`
   - 已实现：多方状态管理（存于 `world.allied_state["ra3_protocols"]` 与 `world.allied_state["ra3_protocol_events"]`，天然随快照持久化）、时间+击杀经验升级、3×5 前置与点数校验、同槽升级冷却按比例继承（6 个主动槽 `ACTIVE_SLOTS`）、全部 15 个协议的被动与主动逻辑、RA3 辐射护甲倍率、磁力卫星 T1/T2/T3 分级与 `orbit_store` 轨道垃圾库联动、以及 AI 自动点协议与释放逻辑。
3. **战场/单位/建筑/快照挂载**：
   - `iron_tide/scripts/world/battle.gd`：
     - 新增 `_armed_protocol_slot`、`arm_ra3_protocol(slot)`、`_process` 中调用 `tick()`
     - 接入 `command_mode == "ra3_protocol"`（含 `_emit_selection` 保留、`arm_command` 清理、`_mode_label`、`_issue_command_at` 施放、`_draw_command_cursor` 避让、`_draw_superweapon_footprint` 范围圈/目标高亮绘制）
     - `production_price()` 接入 `cost_multiplier()`（大规模生产 -25%）
     - `_gm_ready_superweapons()` 顺带清零我方 RA3 协议冷却
   - `iron_tide/scripts/buildings/building.gd`：
     - `setup()` 中 `build_cost` 改走 `battle.production_price(p_data, side)` 使现场施工逐帧扣款同步享受大规模生产折扣
     - `_die()` 接入 `on_actor_died()`
   - `iron_tide/scripts/units/unit.gd`：
     - `_SPECIAL_KEY_FLAGS` 注册 `"r3p_mag_lift": _SF_AIR_LIFT`，`_visual_lift()` 优先返回 `r3p_mag_lift`（磁力卫星抬升可视化）
     - `_crush_contacts()` 传入 `self` 并调用 `on_crush(self, e)`（碾压强化 50% 回血）
     - `heal()` 接入 `on_healed(self)`（治疗清除毒素腐蚀）
     - `_die()` 接入 `on_actor_died()`（悬赏返现、毒素死亡毒云、恐怖机器人 20% 生成、击杀经验）
   - `iron_tide/scripts/save/battle_snapshot.gd`：
     - `restore()` 接入 `Ra3SovietProtocols.restore(world)` 重建视觉节点
4. **2D 与 3D 舞台特效呈现**：
   - `iron_tide/scripts/units/ra3_protocol_fx.gd`（新建）：绘制悬赏标、毒液/辐射区、空袭信标与轰炸机掠过、轨道预警与陨石/爆炸、磁力卫星光柱、磁力奇点漩涡与电弧触手。
   - `iron_tide/scripts/world/ra3_stage_ra3_fx.gd`：接入 `ProtocolFx` 的 3D 舞台投射渲染（`_draw_protocol_fx`）。

---

## 4. 未完成与下一轮接手清单

1. **战场 HUD 与机密协议树 UI（尚未开始）**：
   - 新建 `scripts/ui/ra3_protocol_bar.gd` 并挂载到 `scripts/ui/hud.gd`（建议与 `_sw_sidebar` 同区或在 `_sw_sidebar` 下方/右侧联动排布，遵循 `hud._layout_selection_strip()` 和 `_pointer_over_ui` 列表）。
   - 需实现：
     - 协议入口按钮：显示当前 `Lv.X`、经验条、可用点数高亮徽章（如 `+1`）；
     - 3×5 机密协议树弹窗：使用 `assets/ra3/t1_soviet/protocols/*.png` 图标、按 3 列 × 5 行排列并画前置连线，区分已解锁/可解锁/锁定状态，显示中文名、冷却、详细描述，点击解锁并支持 `Esc` 关闭；
     - 已解锁主动协议快捷栏（最多 6 个槽位）：复刻 `SuperweaponSidebar.ChargeMask` 冷却遮罩，点击调用 `battle.arm_ra3_protocol(slot)`；
     - `hud.gd` `_on_command_mode("ra3_protocol")` 显示底部指令提示文案。
2. **自动化回归测试与验收（尚未运行专项测试）**：
   - 新建 `tests/ra3_soviet_protocols.tscn` / `.gd`（无头隔离 APPDATA）：逐项验证 15 个协议节点数据/图标/音频、经验升级、前置依赖、同线冷却继承、3 被动 + 12 主动实效（含辐射护甲、治疗清毒、磁力分级与入库、轨道消费、悬赏返现、量产 -25%、碾压吸血、机蛛生成、奇点牵引灭步兵）、AI 自动使用、HUD 弹窗点击解锁、以及 `BattleSnapshot` 存读档往返。
   - 回归 `tests/ra3_soviet_t1.tscn` 确保既有 388+ 项零回归。
   - 私有隔离桌面 GPU 截屏目检：协议树弹窗排版、快捷栏与战场特效。
3. **版本文档收口**：
   - 全部验收通过后同步更新 `../docs/CHANGELOG.md`、`../README.md` 与正式交付记忆。
4. **当前工作区与已核验范围**：
   - 本轮新增与修改文件均在本地未提交状态。
   - 已使用 Godot 4.7.2 无头隔离 `APPDATA`（`C:\Users\admin\IronTide\.validation\ra3_proto_check`）运行 `res://tests/ra3_soviet_t1.tscn`：`T1 version 0.38`，`RA3_T1 checks=388 failed=0`，无脚本或编译错误。
   - 尚未运行协议专项自动化测试、GPU 画面验收，也未做 HUD 界面接入、版本日志更新及打包。
