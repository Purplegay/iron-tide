# RA3 铁锤坦克 Q 吸取光效与全系 RA3 特效全面巡检记录（2026-12-03）

## 1. 背景与原版依据

- 用户反馈：RA3 铁锤坦克（`R3S_HAMMER`）按 Q 切换吸取光束模式后，炮塔右侧吸取光束发射口缺少常亮光效，并要求全面巡检全部 RA3 单位、建筑、技能与协议特效。
- 原版零售 SDK 依据（`../refs/ra3-sdk/installed/SAGEXML/Soviet/Units/SovietAntiVehicleVehicleTech1.xml`）：
  - **L813–L833 (`ModuleTag_Beam_FX`)**：切换吸取光束模式（`USER_1`）时，在 `FX_BEAM` 骨骼挂常亮翠绿光效 `Sov_Leech_Glow`（含脉冲柔光与发光环）。
  - **L255–L371 (`LaserDraw`)**：三层叠加翠绿吸取光束（`FXHarpoonBeam` + `FXCloud01`，`ColorEmissive(1.4, 4.0, 1.4)`）。
  - **L1312 (`LaserEndParticleSystem`)**：目标端命中光晕 `Sov_Leech_Glow02`。
  - 对应原版贴图 `FXJapanLaserMuzzle.png`、`FXLenzFlare01.png`、`FXHarpoonBeam.png`、`FXCloud01.png`、`FXLightningHitMJ01.png`、`FXFireBurstGlow01.png` 均位于 `assets/ra3/soviet/tank_fx/`。

## 2. 实际修改内容与排查清单

### 2.1 铁锤坦克（`R3S_HAMMER`）换 Q 光效、持续吸取光束与偷取副武器
1. **换 Q 常亮 3D 待机光效 + 实时点光源**（`scripts/units/ra3_expansion_model.gd`）：
   - 新增 `_ra3_mode_fx`、`_attach_ra3_mode_3d_fx()`、`_update_ra3_mode_3d_fx()`，在 `_build()` 预挂载至 `hull`（由 `Ra3World3DStage._sync_cnc4_geometry` 自动镜像至 3D 舞台，且 `BLEND_MODE_ADD` 自动排除选中描边），于 `_sample()` 后按骨骼实时对齐并在 `sample_cnc4_death()` 时隐藏。
   - `R3S_HAMMER` 在 `t1_mode == true` 时于 `FX_BEAM` 骨骼显示三层翠绿脉冲光核（外层柔光 `FXLenzFlare01.png` 尺寸 `19.0`、中层发射器光罩 `FXJapanLaserMuzzle.png` 尺寸 `13.0`、内层白绿高亮核 `8.0`）+ 实时 3D 翠绿点光源（待机 `1.45` / 开火 `2.0`），照亮车体装甲与地表。
2. **无缝持续吸取光束 + 目标端光晕 + 回流能量珠**（`shaders/ra3_harpoon.gdshader`、`scripts/units/ra3_tank_beam.gd`、`scripts/units/ra3_soviet_weapon_fx.gd`、`scripts/world/ra3_stage_ra3_fx.gd`、`scripts/units/ra3_soviet_tech.gd`）：
   - `ra3_harpoon.gdshader` 乘入 `COLOR.a` 支持自定义激光平滑淡出。
   - `ra3_soviet_weapon_fx.gd` 将铁锤 Q 模式 `laser_duration` 调为 `2.1s`（匹配 `2.0s` 冷却无缝持续），标记 `leech_beam: true`，同目标重发时复用节点并刷新 `age=0.0` 防叠加过曝，切回普通模式（`apply_mode(u, false)`）或目标/本体死亡时立即销毁。
   - 2D 与 3D 舞台（`_draw_tank_beam`）同步绘制目标端 `Sov_Leech_Glow02` 翠绿光晕、发射口强化闪晕与 3 颗目标→铁锤的无硬边柔光回流能量珠（`FXLenzFlare01.png`）。
3. **22 种偷取副武器接入原版特效**（`scripts/units/ra3_soviet_weapon_fx.gd`、`scripts/units/ra3_soviet_tech.gd`）：
   - 新增 `Ra3SovietWeaponFx.on_fire_leeched()`，在 `tick_mount` 中按 `FX_Weapon_06` / `FX_Weapon_03` 骨骼发射并匹配原版开火火光、3D 弹体/电弧/曳光与命中爆炸，消除此前副武器退化为默认小黄球的问题。

### 2.2 全系 RA3 特效巡检发现与修复
1. **其余 5 种 RA3 苏联单位 Q/加速常亮 3D 光效 + 点光源**（`scripts/units/ra3_expansion_model.gd`、`scripts/units/ra3_soviet_tech.gd`）：
   - `R3S_TROOP`（磁暴步兵）：`t1_mode` 下在 `FXBONE_01`/`FXBONE_02` 双臂挂蓝白电弧光球与蓝光点光源，并在短路放电 `tick` 中向受扰敌方载具释放 `FX_TeslaTrooperFire` 闪电弧（无目标时周期性短脉冲放电）。
   - `R3S_GRIND`（粉碎者）：开启氮气加速（`special.has("nitrous")`）时在 `FXBONE01`/`FXBONE02` 挂蓝白氮气尾焰与蓝光点光源。
   - `R3S_KIROV`（基洛夫空艇）：开启过载加速（`t1_mode`）时在 `FX_FIRE_02`/`FX_FIRE_03` 挂橙红加力喷火与橙红点光源。
   - `R3S_DREAD`（无畏战舰）：开启过载献祭（`t1_mode`）时在 `FX_SECONDARY_01`/`FX_SECONDARY_02` 挂过载红焰与橙红点光源。
   - `R3S_MINER`（采矿车）：开启反应装甲（`t1_mode`）时于车顶挂暖橙装甲指示光晕与暖橙点光源。
2. **磁暴坦克（`R3TESLA`）Q 技能动态 3D 闪电环在 3D 舞台隐形**（`scripts/world/ra3_world_3d_stage.gd`）：
   - `_copy_model_parts` 新增 `OmniLight3D` 拷贝支持；`_sync_vehicle` 增加 `hull.get_child_count()` 增量监听，动态同步新增/移除的 3D `MeshInstance3D` 与 `OmniLight3D` 子节点，彻底修复 `R3TESLA` 开 Q 动态生成的 `exlightningring` 3D 闪电扩散环在 3D 舞台不可见的问题（同步修复 `R3FUTURE` / `R3HARBINGER` 动态开火与受损点光源）。
3. **6 种 RA3 单位残骸（`Ra3Wreck`）在 3D 舞台完全隐形**（`scripts/world/ra3_stage_ra3_fx.gd`）：
   - `Ra3Wreck` 挂载在 `world` 而非 `world.effects_root`，`draw()` 补入遍历 `ra3_wrecks` 组，恢复 `R3MIRAGE`/`R3FUTURE`/`R3HARBINGER`/`R3TESLA`/`R3APOC`/`R3REAPER` 死亡 3D 碎片的 3D 舞台绘制。
4. **未来坦克 / 先锋炮艇重伤烟火、收割者热能标记与火花拖尾修复**（`scripts/world/ra3_stage_ra3_fx.gd`）：
   - 补齐 `R3FUTURE`/`R3HARBINGER` 的 `damage_state` 3D 舞台绘制；
   - `draw_effect_node` 接入 `ReaperHeat`（`ra3_reaper_heat.gd`）；
   - `_draw_crash_particles` 修复 `ra3_tank_fx.gd` 拖尾粒子（`row.has("trail")` 且精灵隐藏）被错误画成圆点的问题，改为投影绘制加色拉长火花条带。
5. **真空内爆弹 6 张纯黑底贴图黑框修复与 3D 舞台协议特效补齐**（`scripts/units/ra3_protocol_fx.gd`、`scripts/world/ra3_stage_ra3_fx.gd`）：
   - 经 Godot `Image.load_from_file` 实测确认：`FXLightRays01.png`、`FXStreak.png`、`FXFireGrid.png`、`FXLenzFlare01.png`、`FXRing01.png`、`Target_Soviet_VacuumImploder.png` 均无透明通道（`min_a = 1.0` 纯黑底），拆出 `vacuum_art_layers(alpha_item, glow_item, ...)` 将 6 张黑底贴图统一路由至加色层 `glow_item`，保留带真透明通道的 `FXFire04`/`FXWaterFall`/`FXFactorySmoke01` 走普通透明层，并在 2D 节点自建 `_glow_item` 消除 2D/3D 黑框。
   - 补全 3D 舞台缺失的磁力卫星上升螺旋光环、磁力奇点向心漩涡与 6 条电磁触手、轨道坠落陨石尾迹、化学空袭轰炸机阴影、目标头顶赏金 `$` 图标与上升辐射毒泡。

## 3. 验证方法与实测结果

所有验证均在隔离 `APPDATA`/`LOCALAPPDATA` 环境下执行（证据位于 `../.validation/ra3-fx-audit-1203/`）：

- **无头资源导入**：`--headless --import` → `IMPORT_EXIT=0`, `IMPORT_ERRORS=0`。
- **无头隔离回归**：
  - `res://tests/ra3_stage_2d_fx_regression.tscn`：**11/11 通过，0 错**。
  - `res://tests/ra3_soviet_t1.tscn`：**431/431 通过，0 错**。
  - `res://tests/ra3_soviet_protocols.tscn`：**160/160 通过，0 错**。
- **私有隔离桌面真机 GPU 验收**（`res://tests/ra3_fx_audit_gpu.tscn`，`gpu7`，1280×720，0 ERROR / 0 WARNING）：
  - **14/14 全部通过**：
    - 铁锤换 Q 静止待机 `FX_BEAM` 翠绿光效实机差分：`hammer_q_idle_green_px=12305`；
    - 铁锤吸取光束 + 目标端光晕 + 无硬边柔光回流能量珠：`hammer_leech_beam_green_px=18083`；
    - 铁锤偷取副武器 `tick_mount` 接入 `Ra3SovietWeaponFx`（带 `ra3_sov_fx` 标记，非默认小黄球）；
    - `R3S_TROOP`/`R3S_GRIND`/`R3S_KIROV`/`R3S_DREAD`/`R3S_MINER` 5 种单位 Q/加速 3D 光效全部实机可见；
    - `R3TESLA` 开 Q 动态 3D 闪电环已同步至 3D 舞台代理（`vehicle_parts: 9 -> 11`）；
    - 3D 舞台 `ra3_fx_visuals=83`（单位残骸 `Ra3Wreck` + `R3FUTURE` 重伤烟火 + `ReaperHeat` 标记均正常绘制）；
    - 真空内爆弹 3D 舞台冻结对照：`vacuum_dark_px=0`（零黑底黑框），`bright_px=97303`（加色光效显著增亮）；
  - 2×2 合图（`gpu7/ra3_fx_audit_2x2.png`）目检确认四项实机画面自然无黑框、无硬圈毛刺。

## 4. 近似与未验证范围

- 铁锤偷取的 22 种敌方副武器已在无头与 GPU 回归中校验 `HTNK` 偷取链路接线，其余 21 种目标实局逐一偷取开火观感待实战进一步体验。
- 磁暴步兵 Q 短路放电、粉碎者/基洛夫/无畏/矿车 Q 3D 光效已通过实机节点与可见性断言，但合图未逐一另拍特写，完整多人遭遇战有头长局观感与 2D 经典地图长局表现待试玩确认。
- 同步新增回归场景 `tests/ra3_fx_audit_gpu.tscn` 与 `tests/ra3_fx_audit_gpu.gd`，可供后续 RA3 特效回归复测。
