# v0.38 RA3 全系苏联武器特效原版迁移与 3D 弹体管线（2026-12-03）

## 问题根因

此前仓库仅对早期独立精做的 6 个 RA3 单位（`R3MIRAGE` 幻影、`R3TESLA` 磁暴坦克、`R3APOC` 天启、`R3REAPER` 收割者、`R3FUTURE` 未来坦克、`R3HARBINGER` 先锋炮艇）接入了原版 FX 管线；而后续批量接入的全部 **23 个 RA3 苏联阵营战斗单位与防御建筑（`R3S_*`，10 个 T1 + 13 个科技线）** 的武器特效均非 RA3 原版：

1. **苏联 T1 全系（`data/ra3_soviet_t1.json`）直接借用 RA2/YR 武器特效**：战熊、动员兵、防空步兵、采矿车、恐怖机器人、镰刀机甲（甚至借用 RA2 犀牛 120mm 炮弹）、牛蛙、黄貂鱼（甚至借用 RA2 防空履带车炮弹）、哨戒炮、防空炮全部触发 RA2 `YR_SOV_*` 炮口焰与弹体/爆点；副武器燃烧瓶与磁力地雷在 3D 舞台借用 C&C4 `FXGDICannon` 球体，磁力地雷爆炸、恐怖机器人静滞射线、黄貂鱼特斯拉爆发与战熊咆哮为手绘几何线条/圆圈。
2. **苏联科技线全系（`data/ra3_soviet_tech.json`）无原版 FX/3D 弹体**：磁暴步兵、娜塔莎、铁锤坦克（主炮 + 吸取光束）、V4 普通火箭、阿库拉潜艇（鱼雷 + 超级鱼雷）、无畏舰、双刃直升机（8 发火箭 + 6 发机枪）、米格战机、基洛夫空艇、化学部队（毒液喷流 + 毒液抛射）、粉碎者、迫击炮摩托（燃烧瓶 + 迫击炮）均走无贴图裸 `Projectile`（3D 舞台全部沦为 `_mount_fallback_bolt` 单色小圆球，2D 舞台走通用几何点/线）；磁暴线圈（`R3S_COIL`）在 `building.gd` 中硬编码为 RA2 `yr_bolt` 折线电弧。
3. **3D 舞台两处既有 RA3 特效降级**：`ra3_stage_ra3_fx.gd` 中 `_draw_tank_beam` 闪电层未使用原版 `ra3_tesla_streak.tres` 材质，`_draw_apoc_grind` 使用手绘 6 条 `draw_line`。

## 原版来源与批量提取

新建 [import_soviet_weapon_fx.py](../../../tools/ra3_mirage/import_soviet_weapon_fx.py)，从 EA 官方 `refs/ea-modding-support/Uprising/Xml` 与正版 Steam《红色警戒3：起义时刻》（`StaticStream.big` / `GlobalStream.big`）批量提取并编译全部原版苏联武器资产至 `iron_tide/assets/ra3/soviet/weapon_fx/`（中间清单归档于 `refs/ra3-soviet-weapon-fx/`）：

- **75 个原版 `FXList`**（主/副/老兵武器 `FireFX`/`FireVeteranFX`、弹体爆点 `Event FX`、`DamageFX` 与技能 FX）
- **138 个原版 `FXParticleSystemTemplate`**（含 `Lightning`、`TWO_QUADS`/`TWO_CONCENTRIC_QUADS`、`DRAWABLE`、`GpuParticleDistort`、`TRAIL`、`STREAK`、`LightSource`）
- **83 张原版 FX/光束/弹体贴图（PNG）**
- **7 个原版 Drawable 3D 爆炸/闪光网格**（`fximpactfireburstglow`、`fximpactsplash02`、`fxsovietmuzzle`、`fxsovietmuzzle_vet`、`fxsovietring`、`fxsovietring_vet`、`fxtankhitsparks01`）
- **10 个原版 3D 弹体 W3D 模型**（`SUMOLOTOV`、`SUAntiVehicleInfantry_Mine`、`SUAntiStructureVehicle_Missle`、`SUMirvRocket_Missle`、`SP_Torpedo`、`FX_Bomb`、`FX_RPG`、`SUKirovBomb`、`FXDesolatorBlatProjectile`、`EXSovMortar`）
- **3 组原版 `LaserDraw`**（`R3S_HAMMER` 三层翠绿吸取光束、`R3S_DRONE` 电蓝静滞光束、`R3S_NAT` 红色激光标定）与 **1 组原版 `StreamDraw`**（`R3S_DESOL` 化学部队 `FXCorrupterStream` 毒液喷流）

## 实际修改入口

- [ra3_soviet_weapon_fx.gd](../../scripts/units/ra3_soviet_weapon_fx.gd)（新建）：统一 RA3 苏联原版武器特效调度与 3D 弹体/曳光/毒液喷流（`Ra3SovietStreamFx`）渲染器，覆盖全部 23 个 `R3S_*` 单位与防御建筑（不改游戏伤害/射程/冷却/经济数值）。
- [ra3_tank_beam.gd](../../scripts/units/ra3_tank_beam.gd)：新增 `spawn_custom()` 支持任意 `bank`/`folder` 的原版多频正弦闪电（黄貂鱼/磁暴步兵/磁暴线圈）与多层双贴图卷动 `LaserDraw`（铁锤吸取光束/恐怖机器人静滞射线）。
- [ra3_tank_fx.gd](../../scripts/units/ra3_tank_fx.gd) & [ra3_tank_muzzle.gd](../../scripts/units/ra3_tank_muzzle.gd) & [ra3_crash_fx.gd](../../scripts/units/ra3_crash_fx.gd)：新增 `event_from()`/`emit_entries_from()`，补齐 `TWO_CONCENTRIC_QUADS` 炮口焰、`STREAK` 亮条、`Velocity/Spherical`/`Outward`、`Volume/Sphere` 及 3D 舞台炮口骨骼锚定。
- [unit.gd](../../scripts/units/unit.gd) & [building.gd](../../scripts/buildings/building.gd) & [projectile.gd](../../scripts/units/projectile.gd)：为全部 `R3S_*` 单位及 `R3S_COIL`/`R3S_SENTRY`/`R3S_AA` 接管开火、瞬发命中、弹体飞行拖尾、2D 绘制与弹着爆炸，剥离旧 RA2 炮口焰/SHP/折线回退（含移除 `R3S_COIL` 硬编码 `yr_bolt`）。
- [ra3_soviet_t1.gd](../../scripts/units/ra3_soviet_t1.gd)、[ra3_soviet_modes.gd](../../scripts/units/ra3_soviet_modes.gd)、[ra3_soviet_tech.gd](../../scripts/units/ra3_soviet_tech.gd)、[ra3_soviet_feedback.gd](../../scripts/units/ra3_soviet_feedback.gd)：接入战熊咆哮 `FX_DogStun`、镰刀跳跃落地 `FX_SovietSickleLand`、黄貂鱼特斯拉爆发原版闪电、恐怖机器人 `R3S_DRONE` 原版静滞激光、磁力地雷 `FX_SOV_FlakTrooper_MagneticMineExplosion`、燃烧瓶 `FX_Soviet_MolCocktailHit`、娜塔莎狙击驾驶员与轰炸爆炸、双刃独立机枪、V4 MIRV 分裂 `FX_SOV_V4MissileLauncher_MIRVmissileSplit`、阿库拉超级鱼雷水花与爆炸。
- [ra3_stage_projectiles.gd](../../scripts/world/ra3_stage_projectiles.gd) & [ra3_stage_ra3_fx.gd](../../scripts/world/ra3_stage_ra3_fx.gd) & [ra3_stage_feedback.gd](../../scripts/world/ra3_stage_feedback.gd)：3D 舞台直挂全部 10 个原版 3D 弹体网格（含燃烧瓶/地雷自转、V4/无畏/迫击炮视觉抛物弧线、阿库拉超级鱼雷 `SP_Torpedo`）与原版 RA3 3D 曳光；投影 `Ra3SovietStreamFx` 毒液喷流与娜塔莎原版 `FXObeliskLaser` 激光标定；还原 `TankBeam` 原版闪电材质与 `ApocGrind` `FXStreak` 火星。
- [ra3_soviet_weapon_fx_gpu.gd](../../tests/ra3_soviet_weapon_fx_gpu.gd) & [ra3_soviet_weapon_fx_gpu.tscn](../../tests/ra3_soviet_weapon_fx_gpu.tscn)（新建）：全系 RA3 苏联原版武器特效 3D 舞台 GPU 回归与单帧目检场景。

## 验证方法、实测结果与未验证范围

- **无头资源导入（Godot 4.7.2，隔离 `APPDATA`）**：`--headless --import --quit` 退出码 `0`，0 报错。
- **既有无头回归（隔离 `APPDATA`）**：
  - `res://tests/ra3_soviet_t1.tscn`：**`RA3_T1 checks=388 failed=0`**；
  - `res://tests/ra3_soviet_tech.tscn`：**`TECH checks=829 failed=0`**。
- **未激活私有隔离桌面真机 GPU 回归（RTX 5060 Ti，`1280×720`）**：
  - `res://tests/ra3_soviet_weapon_fx_gpu.tscn`：**`RA3_SOVIET_WEAPON_FX_GPU checks=24 failed=0`**，0 ERROR / 0 WARNING，`legacy_spheres=0`、`fallback=0`、`beams=6`、`streams=1`、`ra3_fx_visuals=212`，9 类原版 3D 弹体/曳光同屏验证；
  - `res://tests/ra3_3d_stage_fx_regression.tscn`：**`RA3_3D_FX_REGRESSION checks=18 failed=0`**，0 ERROR / 0 WARNING，`legacy_spheres=0`、`ra3_fx_visuals=212`；
  - 目检单帧截图确认：磁暴线圈/磁暴步兵/黄貂鱼原版多股正弦闪电、铁锤三层翠绿吸取光束、恐怖机器人电蓝静滞光束、化学部队翠绿弧形毒液喷流、V4 白色 3D 导弹与尾焰、无畏/双刃/迫击炮 3D 弹体、V4 与磁力地雷原版爆炸火球黑烟与蓝白电花均清晰自然、零黑框、零默认黄球。
- **未验证范围**：铁锤吸取 22 种敌方载具副武器逐一实射的视觉对照、2D 经典地图下全部 23 个单位逐一实机有头长局体验、以及苏联机密协议（轨道撞击/磁力卫星/化学空袭）的进一步原版粒子升级待后续确认。
