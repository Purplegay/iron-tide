# 2026-12-03 · v0.38 C&C4 GDI 全 46 单位/防御建筑产线、15 项指挥官支援技能与四项核心机制补全

## 一、任务范围与排除项
- **补全范围**（全量对应正版 C&C4 GDI XML 与 `StaticStream.big` / `WorldBuilder.big` 零售资产）：
  1. **全部 28 个新增独特 GDI 单位与防御建筑**（补齐 30 项未实装授权，使进攻/防御/支援三系达成 **46/46** 全部可生产、可建造）：
     - 通用/进攻（1）：`C4GDI_ENGINEER`（`GDIInfantryJ`）
     - 防御系地面单位（10）：`C4GDI_DOZER`（`GDIInfantryU`）、`C4GDI_SPARTAN`（`GDIVehicleY`）、`C4GDI_LANCER`（`GDIInfantryT`）、`C4GDI_ENFORCER`（`GDIInfantryS`）、`C4GDI_DEFENDER`（`GDIInfantryO`）、`C4GDI_RAIDER`（`GDIInfantryV`）、`C4GDI_ARMADILLO`（`GDIVehicleM`）、`C4GDI_CAPTAIN`（`GDIInfantryW`）、`C4GDI_RHINO`（`GDIVehicleAG`）、`C4GDI_JUGGERNAUT`（`GDIVehicleG`）
     - 防御系建筑（7）：`C4GDI_BUNKER`（`GDIStructureB`）、`C4GDI_TUNNEL`（`GDIStructureE`）、`C4GDI_FALCON`（`GDIStructureF`）、`C4GDI_FOCUS`（`GDIStructureG`）、`C4GDI_SKYSTRIKE`（`GDIStructureH`）、`C4GDI_CRYSTAL_SHIELD`（`GDIStructureI`）、`C4GDI_ION_CANNON`（`GDIStructureJ`）
     - 支援系单位与战舰（10）：`C4GDI_SHEPPARD`（`GDIVehicleAH`）、`C4GDI_HURRICANE`（`GDIAircraftC`）、`C4GDI_SPANNER`（`GDIAircraftO`）、`C4GDI_PALADIN`（`GDIAircraftP`）、`C4GDI_HAMMERHEAD`（`GDIAircraftQ`）、`C4GDI_FIREHAWK`（`GDIAircraftH`）、`C4GDI_CONDUCTOR`（`GDIVehicleAJ`）、`C4GDI_THUNDERHEAD`（`GDIVehicleAK`）、`C4GDI_ARCHANGEL`（`GDIAircraftD`）、`C4GDI_KODIAK`（`GDIAircraftF`）
  2. **全部 15 项 GDI 指挥官支援技能（`SpecialPower_GDI_*`）+ 轨道离子炮超武（`SpecialPower_GDI_IonCannon`）**：独立能量池（支援爬行者在场时加速回复）、单技能冷却、指挥官授权门槛、HUD `Cnc4PowersBar`（15+1 官方原版 `GDI_SP_*.png` 图标与倒计时）、2D/3D 战场选点与右键/Esc 取消、AI 自动施放（遵守 `AutoW.benchmark_suppressed()`）、JSON 存读档安全持久化与 16 组原版 WAV 音效。
  3. **四项核心非数值单位机制**：
     - 乳齿象四足机甲（`C4GDI_MASTODON`）：主炮移动 4 发扫射队列（`GDIVehicleLSweepWeapon`）+ 独立双发防空/反地导弹舱（`GDIVehicleLRocketWeapon`）。
     - 猛犸坦克 Mk.IV（`C4GDI_MAMMOTH`）：周期与主动嘲讽激光（`GDIVehicleDTauntTargetWeapon`）强制敌军改锁猛犸本体。
     - 后备系统残骸与斯巴达自动炮塔：`C4GDI_MAMMOTH` / `C4GDI_MASTODON` / `C4GDI_RHINO` 阵亡掉落可被工程师接管复活的残骸；`C4GDI_SPARTAN` 阵亡原地展开自动激光炮塔残骸。
     - 原生攀崖/跳崖机制：带 `cnc4_cliff_climb` 的单位在 `PathService.find_path(..., cliff_climber=true)` 中直接跨越原版悬崖高差接缝（普通单位路径缓存隔离，零污染）。
- **明确不改动项**：用户明确排除剩余 18/39 项局内单位研发升级，不涉及该体系。

## 二、核心工具、资产与代码改动入口
- 提取与数据管线：
  - `tools/cnc4/extract_gdi_roster_ext.mjs`：从正版 C&C4 提取全部 28 个对象的 3D 骨骼网格（`skin.json`）、骨骼动画（`animations.json`）、PBR/`*_DMG` 贴图、图标及语音/武器 WAV，另提取 16 组指挥官支援技能与离子炮原版 WAV 至 `iron_tide/assets/cnc4/gdi/powers/`；4 声道 `AudioFile_GPower_SonicArtilleryWeaponFireb_quad.wav` 已下混为 Godot 兼容 2 声道 16-bit PCM；全部 150 张新增 3D 贴图已启用 `mipmaps/generate=true`。
  - `tools/cnc4/merge_gdi_roster_ext.mjs`：合并写入 `iron_tide/data/cnc4_gdi.json`（现含 38 单位 + 12 建筑 = 50 项）、`iron_tide/data/cnc4_commander.json`（46/46 GDI 单位建筑授权映射）、`iron_tide/data/cross_economy.json`（跨作经济登记 225 项 0 错）。
- 运行时核心模块：
  - `iron_tide/scripts/rules/cnc4_player_powers.gd`（新增）：15 项支援技能 + 离子炮超武、EMP 雷区、后备系统残骸、斯巴达自动炮塔、AI 自动施放、`_v2()` 存读档安全坐标解析、战争迷雾揭露（`battle.fog._reveal` / `reveal_superweapon_impact`）及 2D 叠加层绘制。
  - `iron_tide/scripts/ui/cnc4_powers_bar.gd`（新增）：GDI 指挥官支援能量条与 5 列紧凑技能面板（内置折叠、冷却倒计时、离子炮建成后自动显露），挂载于 `scripts/ui/hud.gd`。
  - `iron_tide/scripts/units/cnc4_gdi_abilities.gd`、`scripts/rules/cnc4_native_commands.gd`：新增 9 项单位主动/被动技能、治疗光束自动奶（大天使 3 束）、帕拉丁点防御反导（已修复 `Projectile.owner_side` 引用）、谢泼德闪避光环、火鹰返航补弹、乳齿象 4 发扫射与独立双发导弹舱、猛犸嘲讽、攀崖判定 `can_climb_cliffs()`。
  - `iron_tide/scripts/rules/cnc4_progression.gd`、`scripts/units/unit.gd`、`scripts/units/cnc4_gdi_fx.gd`、`scripts/world/path_service.gd`、`scripts/world/battle.gd`、`scripts/world/ra3_world_3d_stage.gd`、`scripts/world/house_ai.gd`、`scripts/rules/cnc4_commander_catalog.gd`：串联每帧驱动、2D/3D 选点取消、治疗单位不自动普攻敌军、AI 防御塔与三系造兵池、以及指挥官养成界面 15/15 支援技能标记为已实装。
- 回归测试：
  - `iron_tide/tests/cnc4_gdi_full_roster_regression.tscn` / `.gd`（新增）。

## 三、验证方法与实测结果
1. **跨作经济静态校验**：`node tools/check-cross-economy.mjs` → `{"mapped": 225, "excluded": 6, "errors": []}`。
2. **资源导入**：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` → `EXIT=0, ERR_COUNT=0`（271 张贴图检查、150 张新增 3D 贴图开启 Mipmap，613 个 WAV 全过）。
3. **无头隔离回归套件**：
   - `tests/cnc4_gdi_full_roster_regression.tscn`：**186/186 PASS, 0 FAIL, 0 SCRIPT ERROR**（覆盖 46/46 单位建筑授权、15/15 支援技能授权与 16 项原版图标存在性、全部 28 个新增对象模型/图标/实机生成、15 项支援技能与离子炮施放效果、JSON 存读档回环、乳齿象 4 发扫射与独立防空/反地导弹、猛犸嘲讽强制改锁、猛犸残骸工程师复活、斯巴达自动炮塔开火、原生零售地图悬崖接缝攀崖对照、战争迷雾开启）。
   - `tests/cnc4_gdi_skirmish_regression.tscn`：**757/757 PASS, 0 FAIL, 0 SCRIPT ERROR**。
   - `tests/cnc4_commander_screen_regression.tscn`：**30/30 PASS, 0 FAIL, 0 SCRIPT ERROR**（`仅看已实装` 精确统计 89 项）。
   - `tests/cross_economy_regression.tscn`（隔离 runner）：**1049/1049 PASS, 0 FAIL, 0 SCRIPT ERROR**。
4. **私有隔离桌面真实 GPU 单张关键帧目检**（`tools/windows_isolated_desktop.py`，1600×900，0 脚本/着色器/贴图错误、0 警告）：
   - 目检确认 `Cnc4PowersBar` 全部 15+1 原版图标锐利清晰、冷却数字可读且零 HUD 重叠；
   - 目检确认新增 7 座防御建筑（离子炮、水晶护盾塔、聚焦激光、天击、猎鹰、堡垒、地下通道）、防御系地面单位与支援系空军（含科迪亚克、大天使、火鹰、雷头）PBR 材质、阴影、阵营涂装与能量护盾罩均准确渲染。

## 四、已知近似与待验证范围
- 本轮不涉及剩余 18/39 项局内单位研发升级（按用户范围排除）。
- 地下通道（`C4GDI_TUNNEL`）当前已实装 3D 建筑、生命与阵营建造归属，跨通道瞬移进出乘员交互为简化占位，后续若需与红警驻军/隧道网深度打通可另行专项扩展。
- 28 个新增单位在长局 3×3 多系混战中的实战节奏与有头操作手感待实机试玩确认。
