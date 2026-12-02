# 超时空军团兵抹除目标特效与音效修复（2026-12-02）

## 问题现象与根因

- 玩家反馈：超时空步兵（`CLEG`）击败建筑或载具后，目标直接凭空消失，没有任何抹除特效。
- 根因定位：
  1. `scripts/units/allied_abilities.gd:channel()` 在 `temporal_work >= target.max_hp` 触发 `target._die(unit, true)` 时，仅对装有 `time_fracture` 武器皮肤的单位生成 `chrono_seam` 钟印；`unit.gd` 与 `building.gd` 在 `temporal_erasure == true` 时正确跳过了常规爆炸、弹坑与死亡动画，导致普通超时空抹除没有任何视觉与听觉收尾反馈。
  2. 仓库缺少原版 `WARPAWAY` 动画素材（`assets/ra2/fx/WARPAWAY.png` / `.json`），且虽然 `assets/ra2/sfx/ichrkill.wav` 已存在，但 `data/ra2/sound_specs.json` 与 `data/ra2/sfx_index.json` 中漏登了 `ChronoLegionKill` 与 `ichrkill`。

## 原版零售依据

- 来源目录：`C:\Program Files (x86)\Steam\steamapps\common\Command & Conquer Red Alert II`
- `rulesmd.ini` `[General]`：`WarpAway=WARPAWAY`
- `artmd.ini` `[WARPAWAY]`：
  - `Translucent=yes`、`Layer=ground`、`Rate=300`、`TranslucencyDetailLevel=1`、`Flat=true`、`Report=ChronoLegionKill`
- `soundmd.ini` `[ChronoLegionKill]`：
  - `Sounds=ichrkill`、`Range=15`、`Priority=high`、`Volume=90`
- 动画实体：`ra2.mix > conquer.mix > 0x64dd19e4`（`warpaway.shp`），使用 `ANIM.PAL` 调色板，尺寸 `124×90`，共 `23` 帧。
- 音频实体：`assets/ra2/sfx/ichrkill.wav`（`22050 Hz`、16-bit mono、`49009` frames、`durMs = 2223` ms、`98062` bytes）。
- 移植节奏适配：按项目尤复速度 4（`2×` 基础 15 Hz）节奏，`Rate=300` 对应 `10 fps`（`23 / 10 = 2.30s`），与 `ichrkill.wav`（`2.223s`）时长自然对齐；原始 `rate: 300` 保留于元数据中。
- 尺寸适配（Iron Tide 表现增强）：步兵及 1×1~2×2 建筑/普通载具维持 `1.0×`（`124×90`）；重型载具按 `clampf(radius / 22.0, 1.0, 1.35)`、大型建筑按 `clampf(max(bounds.size.x, bounds.size.y) / 110.0, 1.0, 1.6)` 适度缩放以贴合地基体量；层级置于 `DepthLayers.FX + 1`、`alpha = 0.85` 防相邻实体遮挡。

## 实际修改入口

- 资产与数据：
  - 新增 `assets/ra2/fx/WARPAWAY.png`、`assets/ra2/fx/WARPAWAY.json`、`assets/ra2/fx/WARPAWAY.png.import`
  - 更新 `data/ra2/sound_specs.json`（补齐 `ChronoLegionKill`）与 `data/ra2/sfx_index.json`（补齐 `ichrkill`）
- 运行时脚本：
  - `scripts/world/chrono_miner_fx.gd`：新增 `finish_on_end` 与 `spawn_warp_away(battle, pos, px_scale, lift)`，支持迷雾可见性过滤（迷雾外隐藏且不播音效）、暂停停帧、终局最后一击继续播完及飞行高度偏移 `draw_offset`。
  - `scripts/units/allied_abilities.gd`：`channel()` 抹除目标确认 `target._dead` 后调用 `ChronoFx.spawn_warp_away()`，并新增 `_temporal_erase_scale(target)` 适配建筑与载具尺寸；保留 `time_fracture` 皮肤 `chrono_seam` 共存。
  - `scripts/world/combat_media_warmup.gd`：对 `Temporal=yes` 武器预热 `WARPAWAY` 动画与 `ChronoLegionKill` 音效。
  - 顺带单行类型标注修复工作区阻塞编译项：`scripts/buildings/cnc4_building_model.gd:188`（`var desired: float = ...`）。
- 回归测试：
  - 新增 `tests/temporal_warpaway_fx_regression.gd` 与 `tests/temporal_warpaway_fx_regression.tscn`。

## 测试方法与证据

- 引擎：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头模式，隐藏控制台，独立隔离项目目录与独立 `APPDATA`（证据目录：`../.validation/temporal-warpaway-20261202/`）。
- `--headless --import`：成功生成 `assets/ra2/fx/WARPAWAY.png.import`。
- `tests/temporal_warpaway_fx_regression.tscn`：**62 / 62 PASS（0 失败、0 报错）**
  - 覆盖 `ra2` 与 `iron_tide` 双模式：元数据与音效登记、普通战车（`HTNK`）与重坦（`APOC`）抹除、小型电厂（`NAPOWR`）与大型建造厂（`GACNST`）抹除、步兵（`E2`）抹除、超时空 IFV（`FV`+`CLEG`）抹除、引导中途取消不误播、迷雾外隐藏且不播音、暂停停帧与终局最后一击播完、`time_fracture` 武器皮肤共存、卖建筑与脚本清理不误播，且全程不产生常规爆炸或弹坑。
- `tests/building_destruction_fx_regression.tscn`：**27 / 27 PASS（0 失败、0 报错）**。
- `tests/chrono_bookmark_regression.tscn`：**114 / 114 PASS（0 失败、0 报错）**。
- `tests/economy_chain_regression.tscn`：260 / 262（仅 2 项既有矿车 HUD 状态栏标签差异，全部 `WARPOUT` 与经济断言通过）。

## 未验证范围

- 尚未进行有头窗口实机目视检查与声卡实听（电弧在草地/雪地/城市等不同剧场地形上的亮度观感与 `ichrkill.wav` 实听音量平衡待玩家试玩确认）。
