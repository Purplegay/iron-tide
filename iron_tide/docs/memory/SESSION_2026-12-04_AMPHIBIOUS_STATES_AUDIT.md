# RA3 恐怖机器人游泳修复与全单位陆海状态全量审计（2026-12-04）

## 背景与对照来源

- **触发问题**：玩家反馈 RA3 恐怖机器人（`R3S_DRONE`）水中游泳表现不对，要求全量核查所有 unit 的陆地↔海军（水面）state。
- **第一对照来源**：《命令与征服：红色警戒 3：起义时刻》官方 XML（`refs/ea-modding-support/Uprising/Xml/`，含 `EP1/Soviet/Units/SovietGrinderVehicle.xml`）及本机起义时刻 1.1 Steam 零售版提取转换资产（`refs/ra3-t1-soviet/converted/`、`refs/ra3-soviet-tech/`）。
- **验证方法**：除 XML 状态机比对外，使用脚本逐单位数学比对导出骨骼动画首尾帧位姿欧氏距离与根骨高度轨迹，避免凭印象误判过渡方向或姿态匹配。

## 逐单位审计与实际改动

### 1. RA3 恐怖机器人（`R3S_DRONE` / `SovietScoutVehicle`）
- **原版实证**：
  - `SWMA`（17f）：根骨 Z 从 `+2.93` 跃起至 `+30.09` 再扎入水中 `-11.71`，实为**入水/出水跳跃过渡动画**（`TRANS_ToWater` / `TRANS_FromWater`）。
  - `SWMB`（24f）：根骨 Z 稳定在 `-16.69`，实为**水中游泳移动循环**（`MOVING OVER_WATER`）。
  - `WAIDA`（76f）：水面待机（`-11.71`）；`WATKA`（31f）：水中攻击步兵；`ATKB`（46f）：静滞射线（`USER_4`）；`WDTA`（44f）：水中沉底死亡（沉至 `-62.40`）。
- **原缺陷**：`ra3_soviet_t1.gd` 水中移动误返 `SWMA`（导致水上鬼畜连续跳水）、`SHORE_CLIPS` 漏登 `R3S_DRONE`、`native_fx.gd` 非步兵水中死亡漏选 `WDTA`。
- **修复**：
  - `scripts/units/ra3_soviet_t1.gd`：水中移动改为 `SWMB`；非静滞模式下攻击返回 `WATKA`，静滞模式不误闪 `WATKA`。
  - `scripts/units/ra3_expansion_model.gd`：`SHORE_CLIPS` 补入 `"R3S_DRONE": ["SWMA", "SWMA"]`（下水正播 f0→f16、上岸反播 f16→f0，首尾与 `WAIDA`/`RUNA` 误差 0.00/0.13）；开火或静滞射线可打断过渡。
  - `scripts/render/native_fx.gd`：非步兵水中死亡优先选取 `WDTA`。

### 2. 黄貂鱼（`R3S_RAY` / `SovietAntiNavyShipTech1`）
- **原版实证**：`OVER_WATER` / `MOVING OVER_WATER` 均播放 `WIDLA`，优先级高于 `FIRING_OR_PREATTACK_A`；骨骼比对证实 `ATKA` 为陆地六足站立姿态（与 `WIDLA` 相差 `pos=91.38`）。
- **修复**：
  - `scripts/units/ra3_soviet_t1.gd`：水上恒返回 `WIDLA`，消除水上开火突然弹出陆地腿的问题。
  - `scripts/world/ra3_world_3d_stage.gd`：`_sync_vehicle` 与 `_sync_stage_unit_geometry` 的 `follows_slope` 改为 `(not u.is_naval or u.is_amphibious)`（水上已由 `_place_world_model` 自动关坡度），使黄貂鱼及两栖运输艇（`LCRF`/`SAPC`/`YHVR`）上陆爬坡时正确贴地。

### 3. 勘探车（`R3S_SPUT` / `SovietSurveyor`）
- **原版实证**：原版含独立水陆浮筒绘制模块 `SUSurveyor_Pontoons_SKN` + `SUSurveyor_Pontoons_TRANS`（56f，左右浮筒展开 `±16.76`）+ `SUSurveyor_Pontoons_IDLA`（11f，水上航行）。此前仓库仅导出车体、`animations.json` 为空。
- **修复**：
  - 从 `refs/ra3-t1-soviet/converted/` 转换并合并 `SUSURVEYOR_PONTOONS` 骨骼（`PONTOON_*`）、网格（`PONTOON_NEWSKIN`，包围盒误差 `0.000003`）、贴图（`SUHarvester*.png`，已完成 `--import`）与动画（`PONTOON_TRANS` / `PONTOON_IDLA`）至 `assets/ra3/t1_soviet/R3S_SPUT/`。
  - 接入 `SHORE_CLIPS["R3S_SPUT"] = ["PONTOON_TRANS", "PONTOON_TRANS"]`：陆地收起、下水正播展开、水上静止定格末帧 f55、水上移动播 `PONTOON_IDLA`、上岸反播收回。

### 4. 战斗工程师（`R3S_ENG` / `SovietEngineer`）
- **修复**：
  - `scripts/units/ra3_soviet_t1.gd`：补齐水中晕眩 `BOAT_CWRA`、水中浮空/击飞 `BOAT_WFLYA`、水中选中/取消选中过渡 `BOAT_BATA` / `BOAT_ABTA`。
  - `scripts/render/ra3_infantry_death.gd`：补齐 `in_water` 优先返回 `BOAT_DIEA`（89f，自带沉水至 `-53.15`）。
  - `scripts/render/native_fx.gd` & `scripts/units/ra3_expansion_model.gd`：`self_sinking` 纳入 `BOAT_DIEA`；覆写 `sample_cnc4_death`（使用缓存 `_actor_uid` 避免释放后报错），在 RA2 2D 视口与 RA3 3D 舞台死亡镜像双路径同步 `BOAT_` 子网格显隐。

### 5. 娜塔莎（`R3S_NAT`）、战熊（`R3S_BEAR`）、粉碎者（`R3S_GRIND`）
- **`R3S_NAT`**：补齐水中引导空袭 `WPNTA`（含打断岸线过渡）、水中晕眩 `WCWRA`；`ra3_soviet_audio.gd` 补齐下水溅水音 `drone_splash`（原版 `SOV_Commando_WaterSplash`）。
- **`R3S_BEAR`**：补齐水中晕眩 `WCWRA` 与陆地晕眩 `CWRA`（含打断岸线过渡）。
- **`R3S_GRIND`**：`ra3_soviet_t1.gd` 的 `speed_scale` 补入 `R3S_GRIND`，按原版 `ra3_speeds: [90, 75]` 在水中减速（加速技能按倍率叠加）；`ra3_soviet_audio.gd` 补齐 `WATER`/`LAND`/`SPLASH`/`TREADS` 音效。
- **`R3S_MINER` / `R3S_FROG` / `R3S_MCV`**：逐项对照 Uprising XML 及骨骼首尾位姿欧氏距离核验，均已符合原版（采矿车 `WTRA` 正/反、牛蛙 `TRANS` 反/正且水上定格 f0、基地车 `WTR` 正/`WTR2` 反）。

### 6. 通用骨骼状态机与非 RA3 苏联单位
- **`scripts/render/native_unit_model.gd`**：
  - 修复 `_advance_transition()` 中 `_cnc4_transition_clip` 被 `T1.pose()` 别名重映射（如 `ATKA`→`WATKA`/`BOAT_ATKB`/`MATKA`/`MATKB`/`SATKA`/`ATKB1`/`WIDLA`、`BATA`→`BOAT_BATA`、`ABTA`→`BOAT_ABTA`）后 `clip_name != _cnc4_transition_clip` 导致站立水上开火无限复读卡死的缺陷。
  - 将水上攻击/过渡剪辑纳入 ONCE 钳位列表，并补全 `_cnc4_blend_duration` 过渡时长。
- **`scripts/units/yuriko_model.gd`**：`actor_state()` 补齐水上死亡分支（`DYING OVER_WATER`、`DYING OVER_WATER DYING_WASMOVING`、`DYING SPLATTED OVER_WATER`）。
- **RA2/YR 两栖单位**（`TANY`、`GHOST`、`LCRF`、`SAPC`、`YHVR` 及 `ps_swimming` 训练单位）：SHP 游泳/踩水/水上开火/水上死亡（`Swim`/`Tread`/`WetAttack`/`WetDie*`）核对完整；气垫两栖艇随 `ra3_world_3d_stage.gd` 修复获得陆地斜坡贴地。

## 验证范围与结果

- **Godot 资源导入**：隔离 `APPDATA` 执行 `Godot_v4.7.2-stable_win64.exe --headless --path . --import` 退出码 `0`，零报错完成 `R3S_SPUT/SUHarvester*.png` 导入。
- **隔离无头回归（全 0 错）**：
  - `tests/ra3_t1_shore.tscn`（扩充覆盖全 10 个 RA3 两栖单位实际过岸/返岸、速度、3D 模型陆海全态与死亡 + 百合子水上死亡）：`CROSS true 10` / `CROSS false 10`，**141/141** 通过。
  - `tests/ra3_infantry_death_regression.tscn`（新增 `R3S_ENG` 水上 `BOAT_DIEA` 断言）：**0 错**通过。
  - `tests/ra3_t1_audio.tscn`：**224/224** 通过。
  - `tests/map_render_split_regression.tscn`（RA2 2D / RA3 3D 双渲染路径分流核对）：**223/223** 通过。
  - `tests/ra3_soviet_tech.tscn`：**965/965** 通过。
- **未验证范围**：尚未在有头 GPU 窗口实机目检各两栖单位过岸/游泳动画、勘探车浮筒展开/收回与工程师水艇死亡观感（按无头默认验证规范待玩家试玩或授权后目检）。
