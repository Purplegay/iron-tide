# C&C4 GDI 全盘缺口一次性补齐（原生技能、防御建筑机制、履带印与语音/武器音效）交付记录

- **日期**：2026-12-03
- **版本**：`v0.38`（`iron_tide/project.godot`）

## 1. 核查范围与原图依据

对照 EA 官方 XML（`refs/ea-modding-support/Tiberian Twilight/Xml/GDI/`）、`tools/cnc4/audit_port.py`（50/50 对象 EA 动画 0 缺失）、`tools/check-cross-economy.mjs`（225/225 0 错）与全部运行时脚本完成 C&C4 GDI 全量体检：
- 确认 `C4GDI_DOZER`、`C4GDI_HAMMERHEAD`、`C4GDI_KODIAK`、`C4GDI_ION_CANNON` 在 EA 官方 XML 中均无独立 `*_DMG` 破损贴图声明。
- 识别并全部补齐以下缺口（连同同轮此前完成的语音/武器音效全补齐）：

## 2. 实际改动

### 2.1 原生命令映射与载具履带印
- **`iron_tide/scripts/rules/cnc4_native_commands.gd`**：
  - 修复区域队长跳崖喷射（`Command_GDIInfantryWFireJumpJets`）与推土机埋雷（`Command_GDIInfantryU_LayMines`）命令名不匹配 Bug；
  - 新增推土机前线筑堡（`Command_GDIInfantryU_BuildStructureA`）、大天使增伤/干扰光束（`Command_GDIAircraftDWeaponDamageBuff` / `Debuff`）、圣骑士反导开关（`Command_ToggleAntiRocketMode`）、火鹰返航补弹（`Command_GDIAircraftH_ReturnToProducer`）映射。
- **`iron_tide/scripts/world/vehicle_tracks.gd`**：将 7 辆新增扩展地面载具（`C4GDI_SPARTAN`、`C4GDI_ARMADILLO`、`C4GDI_RHINO`、`C4GDI_JUGGERNAUT`、`C4GDI_SHEPPARD`、`C4GDI_CONDUCTOR`、`C4GDI_DOZER`）登记至 `TRACKED` / `TRACKED_SET`（其中 `C4GDI_ARMADILLO`、`C4GDI_CONDUCTOR` 启用轮胎印样式）。

### 2.2 单位原版进阶主动技能与 GDI 工程师完整能力
- **`iron_tide/scripts/units/cnc4_gdi_abilities.gd`**：
  - 支持 `all_slots_for(unit_id)` 暴露单位全部原生技能槽位；
  - 新增 **推土机工兵前线筑堡**（`allied_cnc4_dozer_build`，免费 · 45s 冷却，前线原地架设 1 座 `C4GDI_BUNKER`）；
  - 新增 **圣骑士反导拦截开关**（`allied_cnc4_paladin_pd`，免费 · 2s 冷却，关闭反导时伤害 +20%、移速 +15%）；
  - 新增 **火鹰手动返航补弹**（`allied_cnc4_firehawk_rtb`，免费 · 2s 冷却，触发 `RETURN_TO_BASE` 返航爬行者补弹）；
  - 新增 **大天使增伤/干扰光束切换**（`allied_cnc4_arch_buff` / `allied_cnc4_arch_debuff`，免费 · 1.5s 冷却，3 线金色增伤光束 `+25%` 攻击 / 3 线紫红干扰光束施加独立 `cnc4_atk_debuff` `-25%` 攻击）；
  - 新增 **GDI 工程师自动扫雷**（`_tick_engineer_mine_sweep()`：自动清除半径 250 内敌方地雷）。
- **`iron_tide/scripts/units/unit.gd`**：新增独立 `cnc4_atk_debuff` 乘法减攻（避免被敌军正攻击增益 `maxf` 覆盖）与 `cnc4_stasis_left` 水晶停滞力场冻结与伤害免疫。
- **`iron_tide/scripts/units/allied_abilities.gd`**：`is_engineer()` 纳入 `C4GDI_ENGINEER`，允许 GDI 工程师占领中立/敌方可占领建筑、拆炸弹与修桥且**占领后保留自身存活**（己方受损建筑仍走远程治疗光束）；新增 `"cnc4_tunnel_enter"` 地面单位右键进入己方地下通道动作。

### 2.3 防御建筑原版专属机制、单体升阶与 HUD 操作栏
- **`iron_tide/scripts/rules/cnc4_defense_systems.gd`**（新增）：
  - **地下通道网络（`C4GDI_TUNNEL`）**：阵营共享地下通道储兵池（基础容量 6、升阶后 8），任意地面非 MCV 单位右键进入任意通道口，点击任意己方通道口「释放通道部队（免费）」一键跨图瞬移释放；最后一座通道被毁或出售时自动安全弹出。
  - **水晶护盾塔（`C4GDI_CRYSTAL_SHIELD`）**：每 0.75s 为半径 260 内友军提供并维持最多 200（升阶 280）点折射护盾；主动「水晶停滞力场」（免费 · 45s 冷却）令半径 150 内单位/建筑进入 6 秒无敌冻结态。
  - **聚焦光束塔（`C4GDI_FOCUS`）**：切换 EMP 瘫痪光束模式（免费，激光伤害 70% 但命中附带 2.5s EMP 瘫痪 + 4s 35% 减速）。
  - **猎鹰多管火箭炮（`C4GDI_FALCON`）**：主动「猎鹰火箭弹幕 (×8)」（免费 · 25s 冷却，发射 8 枚范围高爆火箭）。
- **`iron_tide/scripts/rules/cnc4_progression.gd`** & **`iron_tide/scripts/units/cnc4_gdi_abilities.gd`** & **`iron_tide/scripts/buildings/building.gd`**：
  - 将 `start_reinforcement()` / `is_structure_upgraded()` 与强化加成从守护者/导弹塔 2 座扩展至全部 6 座可强化防御建筑（新增碉堡 HP+250/机枪+25%/驻军+2、地下通道 HP+250/护盾+350/容量+2、猎鹰 HP+200/伤害+22%/射程+50、聚焦塔 HP+200/伤害+25%/射程+45）；
  - `building.gd` 接入 `Cnc4DefenseSystems.tick_building()`、停滞无敌禁开火、聚焦塔 EMP 命中瘫痪及通道摧毁/出售安全弹出。
- **`iron_tide/scripts/ui/hud.gd`**：在选中防御建筑面板挂载全 6 座「强化装甲 · 免费 · 10 秒」、地下通道储兵提示与「释放通道部队 · 免费」、水晶护盾塔「水晶停滞力场 · 免费 · 6 秒」、聚焦塔「切换 EMP 瘫痪光束 · 免费」及猎鹰「猎鹰火箭弹幕 (×8) · 免费」按钮。

## 3. 测试方法与验证结果

- **资源导入**：Godot 4.7.2 无头隔离 `--import` 0 报错（所有变更脚本零编译错误）。
- **无头隔离回归**（隐藏控制台 + 独立临时 `APPDATA`）：
  - `res://tests/cnc4_gdi_full_roster_regression.tscn`：**844/844** 全通过（`failed=0`，包含第 9 节全部新增命令映射、7 辆载具履带印、5 个单位进阶技能、工程师自动排雷与占领不自毁、地下通道双口瞬移、水晶护盾光环与停滞无敌、聚焦塔 EMP、猎鹰弹幕与碉堡强化装甲实机断言）。
  - `res://tests/cnc4_gdi_skirmish_regression.tscn` & `res://tests/allied_abilities_regression.tscn`：验证通过（见当轮实测结果）。
  - `node ../tools/check-cross-economy.mjs`：`mapped=225, errors=0`。
- **未验证范围**：有头实机 UI 排版、按钮连续点击反馈、多系混战长局平衡与混音听感待进局试玩确认。
