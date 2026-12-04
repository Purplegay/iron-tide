# RA3 苏联超级反应堆摧毁核爆修复（2026-12-04）

## 零售版依据（《红色警戒 3：起义时刻》1.1 Steam）

经核对本机 `C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data\{StaticStream,GlobalStream,EnglishAudio}.big`（清单 SHA256 与 `refs/ra3-soviet-tech/extraction.json` 一致）及 `refs/ra3-sdk` / `refs/ea-modding-support/Uprising/Xml`：

- **归属对象**：仅 `GameObject:SovietPowerPlantAdvanced`（`R3S_REACTOR` 超级反应堆）挂有 `ModuleTag_ExplosionDeathWeapon`（`FireWeaponWhenDead`）；普通 `SovietPowerPlant`（`R3S_POWER` 反应堆）无此核爆武器。
- **触发门禁（`DieMuxData`）**：`DeathTypes="ALL"`、`ExemptStatus="UNPACKING"`、`DeathTypesForbidden="PRODUCTION_CANCELLED SUICIDED"`。即：施工中/落地展开中摧毁、取消建造、出售、阵营淘汰或超时空抹除均不触发核爆。
- **武器参数（`WeaponTemplate:SovietPowerPlantAdvancedDeathWeapon`，已核对 `StaticStream.big` 二进制浮点）**：
  - `Damage = 1500.0`，`DamageTaperOff = 300.0`，`Radius = 250.0`（按工程 RA3 1.5× 尺度换算为 `375.0 px`），`DelayTimeSeconds = 0.5s`。
  - `DamageType = EXPLOSIVE`（对应 RA3 `Armor.xml`：普通建筑/超级反应堆 `125%`、普通防御/围墙 `150%`、高级防御 `200%`、空军 `75%`、恐怖机器人 `75%`、侦察兽/突击英雄 `50%`、常规步兵/载具/水面舰船 `100%`）。
  - `RadiusDamageAffects = SELF ALLIES ENEMIES NEUTRALS`（全阵营波及）。
  - `RequiredAntiMask = ANTI_WATER ANTI_GROUND ANTI_STRUCTURE ANTI_AIRBORNE_VEHICLE ANTI_AIRBORNE_INFANTRY`（波及地面、水面、建筑与空中单位，不波及潜航潜艇与乘员）。
  - **无持续辐射区**（`WeaponTemplate` 仅含单个 `DamageNugget`，区别于 RA2 `NANRCT`）。
- **视觉与音效（`FireFX = FX_SovPPXP`）**：
  - `FX_SovPPXP` 引用 `AudioEvent:SOV_SuperReactor_DieFireballExplosion`（`Delay 400~500ms`，14 条 `WIExplo_*Larg1*` 音频）、`FXParticleSystemTemplate:Sov_PP_Flash`（`FXFireGrid` + `FXDistortionFractal01`，`GpuParticleDistort.fx` 叠加，`Cylinder IsHollow=true Length=50 Radius=10 RadiusRate=6 Offset.z=25`，`Velocity.z=8..10`）与 `FXParticleSystemTemplate:Sov_PP_Smoke`（`FXFire04` + `FXDistortionFractal01`，`Shader=ALPHA`）。
  - 另配 `AudioEvent:SOV_SuperReactor_Die`（`SBSupReact_diea`）作为反应堆失守瞬间的坍塌音效。

## 实际改动

1. **原版素材直提**：
   - `tools/ra3_mirage/import_soviet_weapon_fx.py`：`EXTRA_FX` 增加 `FX_SovPPXP`，重新编译 `iron_tide/assets/ra3/soviet/weapon_fx/source.json`（所需 `FXFireGrid.png` / `FXFire04.png` / `FXDistortionFractal01.png` 均已在目录内）。
   - `tools/ra3_mirage/import_soviet_extra_audio.py`：增加 `reactor_die`（`SOV_SuperReactor_Die`）与 `reactor_blast`（`SOV_SuperReactor_DieFireballExplosion`），提取 15 个原版 WAV 至 `iron_tide/assets/ra3/t1_soviet/extra_audio/` 并更新 `iron_tide/data/ra3_t1_extra_audio.json`。
2. **延时核爆逻辑**：
   - 新增 `iron_tide/scripts/buildings/ra3_reactor_blast.gd`：负责 `R3S_REACTOR` 死亡门禁、`t=0` 坍塌音与 `FX_SovPPXP` 起爆、`allied_state["ra3_reactor_blasts"]` 0.5 秒原生时钟倒计时（支持连锁殉爆与战局状态序列化）、全阵营多域范围衰减伤害、桥段伤害、焦痕、视野揭露、镜头震动与冲击波事件派发。
   - `iron_tide/scripts/buildings/building.gd`：`_die()` 中在非 `temporal_erasure` 路径调用 `ra3_reactor_blast.gd::on_destroyed()`，已触发核爆时跳过通用小型 `spawn_death_explosion`。
   - `iron_tide/scripts/world/battle.gd`：主循环紧邻 `yr_death_combat.tick(self)` 调用 `ra3_reactor_blast.gd::tick(self, delta)`。
   - `iron_tide/scripts/rules/ra3_soviet_protocols.gd`：`_tick_events()` 支持 `"reactor_nuke_blast"` 冲击波计时销毁。
   - `iron_tide/scripts/ui/entity_description.gd` & `iron_tide/data/ra3_soviet_tech.json`：补充 `R3S_REACTOR` 核爆机制说明。
3. **原生粒子与双地图渲染分流**：
   - `iron_tide/scripts/units/ra3_tank_fx.gd`：仅对含 `Update/RenderObject` 的 `TWO_QUADS`/`TWO_CONCENTRIC_QUADS` 走炮口闪光节点，使 `Update/Default` 型核爆火球/烟云进入 GPU 粒子管线并自动按 `burst_stride` 控制单次精灵峰值（≤96/发射器），自动兼容 RA2 2D 与 RA3 3D 舞台投影。
   - `iron_tide/scripts/units/ra3_reaper_particles.gd`：为 `Volume/Cylinder` 补齐 `RadiusRate`、`IsHollow` 与 `Length` 解析。
   - `iron_tide/scripts/units/ra3_protocol_fx.gd`（RA2 2D 等距）与 `iron_tide/scripts/world/ra3_stage_ra3_fx.gd`（RA3 3D 舞台）分别实现 `"reactor_nuke_blast"` 核爆冲击波与升腾火球绘制。

## 验证范围与结果

- **工具与资源导入**：
  - `import_soviet_weapon_fx.py`、`import_soviet_extra_audio.py --extract` 退出码 0；Godot 4.7.2 无头隔离 `--import` 完成新 WAV 导入（本改动涉及脚本 0 错）。
  - `node tools/check-cross-economy.mjs`：`mapped=225, excluded=6, errors=[]`。
- **隔离无头回归**（`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`，独立 `%TEMP%` 隔离 `APPDATA`/`LOCALAPPDATA`）：
  - 新增 `tests/ra3_reactor_blast_regression.tscn`：**37/37 通过**（`REACTOR_EC=0`），覆盖原版 `FX_SovPPXP` 与音效读回、0.5 秒延时、敌我中立全伤、中心到边缘线性衰减、对空 75% 护甲、潜航潜艇与铁幕免疫、双反应堆 0.5s→1.0s 连锁殉爆、施工/展开/出售/抹除/普通反应堆豁免，以及 RA2 2D / RA3 3D 双地图渲染分流。
  - `tests/map_render_split_regression.tscn`：**205/205 通过**（`SPLIT_EC=0`）。
  - 备注：工作区中未触碰的既有未跟踪脚本 `scripts/units/ra3_protocol_native_fx.gd`（742/746 行）与 `scripts/world/skirmish_operations.gd`（442/443 行）当前存在既有类型推断解析错误，导致 `ra3_soviet_tech.tscn` / `ra3_soviet_protocols.tscn` 报非本任务引入的错误；本轮仅将 `tests/ra3_soviet_tech.gd` 的 `ra3_t1_extra_audio.json` 规格数断言从 14 同步为 16。
- **待验证范围**：有头 GPU 实机观感（`Sov_PP_Flash`/`Sov_PP_Smoke` 在 RA2 2D 等距与 RA3 3D 透视地图上的火球烟云尺度、色温与爆炸音画同步）待玩家有头试玩确认。
