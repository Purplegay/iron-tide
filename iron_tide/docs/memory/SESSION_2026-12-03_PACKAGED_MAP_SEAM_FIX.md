# v1.00.00.01 打包版 3D 地图地形拼接裂缝修复记录（2026-12-03）

## 问题现象
- 玩家反馈 Windows 打包版（`IronTide.exe` + `IronTide.pck`）世界/战场地图拼接存在裂缝，而在编辑器/源码直接运行时不明显。

## 查实根因（仅打包版 PCK 触发）
1. **50/50 张 RA3 3D 地图在打包版彻底丢失第 3 层地形混合（`terrain_splat_extra.png`）**
   - `scripts/world/ra3_world_3d_stage.gd:687` 与 `scripts/world/ra3_skirmish_backdrop_3d.gd:321` 使用 `FileAccess.file_exists(base_dir + "terrain_splat_extra.png")` 判断是否存在。
   - 核查已打成品 `IronTide.pck`：`raw terrain_splat_extra.png = 0`，`terrain_splat_extra.png.import = 50`（打包后原 PNG 转为 `.ctex`，`FileAccess.file_exists` 恒为 `false`），导致 `use_extra_splat` 恒为 `false`，全部三层过渡格丢失方向混合而出现硬方格裂缝。
2. **50/50 张 RA3 3D 地图 `terrain_albedo_atlas.webp` 在打包版被 `process/fix_alpha_border=true` 跨格污染**
   - RA3 地表图集的 Alpha 通道存放 `specularIntensity`（草地/泥地等哑光表面仅 `0–5/255`），并非透明度。
   - Godot 导入器 `fix_alpha_border=true` 将所有 `alpha < 20` 像素视为透明并向四周扩散邻格 RGB。
   - 源码运行时 `_load_atlas_as_array()` 先走 `Image.load_from_file(abs_p)` 绕开了 `.ctex`，打包版回退到 `load()` 读取 `.ctex` 才暴露：实测 `ra3_infinity_isle/terrain_albedo_atlas.webp` 原图与 `.ctex` 存在 **190,247 像素差异**（其中 **102,204 像素 RGB 偏差 > 10，最大偏差 164/255**），导致瓦片图集循环边界产生明显串色与拼接缝线。
3. **打包版 `_load_tex(..., force_mipmaps=true)` 跳过崖壁边缘修复与 mipmap 补生成**
   - `scripts/world/ra3_world_3d_stage.gd:4557` 在 `FileAccess.file_exists(abs_p)` 为 `false` 回退 `ResourceLoader.load()` 时，跳过了 `cliffwall01`/`il_cliffwall02` 的 `img.fix_alpha_edges()` 及 `img.generate_mipmaps()`。

## 实际修改入口
- [ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：`terrain_splat_extra.png` 改用 `ResourceLoader.exists() or FileAccess.file_exists()`；`_load_tex()` 的 `ResourceLoader` 回退路径补齐 `fix_alpha_edges()` 与 `generate_mipmaps()`。
- [ra3_skirmish_backdrop_3d.gd](../../scripts/world/ra3_skirmish_backdrop_3d.gd)：`terrain_splat_extra.png` 改用 `ResourceLoader.exists() or FileAccess.file_exists()`。
- `assets/ra3/skirmish_3d/*/{terrain_*.import,water_depth*.import}`（350 个）与 `assets/ra3/uprising_maps/*/{terrain_*.import,water_depth*.import}`（12 个）：统一将 `process/fix_alpha_border=true` 改为 `process/fix_alpha_border=false`。
- [package_smoke.gd](../../../tools/package_smoke.gd)：新增 `terrain_splat_extra.png` 打包加载与 `Ra3World3DStage._load_tex(..., true)` mipmap 断言。
- 版本号按四段式规则递增至 `1.00.00.01`（同步更新 `project.godot`、`docs/CHANGELOG.md`、`README.md`）。

## 验证方法与证据
- Godot 4.7.2 无头隔离目录 `--import --quit`：362 项地形贴图全部重导完成，`EXIT=0, ERRORS=0`。
- 隔离无头验证脚本（`verify_packaged_terrain.gd`）：**60/60** 通过、`EXIT=0`：
  - `ra3_infinity_isle` 的 `terrain_albedo_atlas.webp`、`terrain_normal_atlas.png`、`terrain_splat.png`、`terrain_splat_extra.png`、`terrain_height.png` 导入后的 `.ctex` 与原图全部 `eq=true`（偏差像素从 190,247 归零为 0）。
  - 全部 50/50 张 RA3 3D 地图的 `terrain_splat_extra.png` 均可通过 `ResourceLoader.exists()` 正常加载。
  - `Ra3World3DStage._load_tex(..., true)` 在 `octave3_nrm.png` 与 `ei_cliffwall01.webp` 均 `has_mip=true`。

## 后续扩充：v1.00.04.01 打包版 vs 启动游戏全仓一致性审计与修复（2026-12-04）
- **审计范围**：全仓 `scripts/` 全部 `FileAccess.file_exists` / `DirAccess` / `globalize_path` / `load_from_file` / `OS.has_feature`、全仓 `6,263` 张图片 `.import` 参数、`launch_game.ps1` vs `package_windows.py` 以及真实 `IronTide.pck`（30,969 条目）全量核对。
- **额外查实并修复 2 类不一致**：
  1. `ra3_world_3d_stage.gd`（`_load_heightmap`、`_load_scorch_alpha_tex`、`_load_atlas_as_array`、`_load_lossless_tex`、`_load_tex`）与 `ra3_skirmish_backdrop_3d.gd`（`setup` 高度图）原本为「磁盘 `Image.load_from_file()` 优先、打包才走 `ResourceLoader`」，导致 `启动游戏.bat` 绕开 `.ctex` 而测不出导入差异；现已全部改为 **`ResourceLoader.exists()` 优先、磁盘直读兜底**，双端加载链路 100% 一致。
  2. 105 个非透明数据通道贴图（C&C4/RA3 `_SPM`/`_NRM`/`_Metal`、`fx_depth_lut.png`、`peregrine_polar_32_mask.png`、`octave3_nrm.png` 及 RA3 步兵阵营色 Alpha 漫反射贴图）统一关闭 `process/fix_alpha_border=false`，`octave3_nrm.png` 开启 `mipmaps/generate=true`。
- **核实正常的架构差异（保留不改）**：存档目录隔离（`Iron Tide RTS` vs `IronTideFriends`）、`runtime_cpu.gd` 在 `IronTideRuntime.exe` 双端行为一致（仅编辑器 F5 跳过）、`package_windows.py` 刻意排除 `tests/*` / `*.md` / 原始音频与 `.gitignore` 未引用的 3 首音乐摘录；全仓 6,263 张图片均为 `compress/mode=0` 无损，PCK 无运行时扩展名遗漏。
- **复测证据**：无头隔离验证 `verify_packaged_terrain.gd` **70/70** 通过（`EXIT=0`），14 类代表性地形/高光/法线/阵营色贴图 `.ctex` base 层与原图 100% 字节级一致（`eq=true`），50/50 地图 `terrain_splat_extra.png` 可经 `ResourceLoader` 加载，版本号递增至 `v1.00.04.01`。

## 未验证范围
- 需重新打出 `v1.00.00.01` Windows x64 Release 包并在有头实机画面中复核多张 3D 地图拼接观感；若玩家指的裂缝另位于「战区指挥」大世界或特定 2D 地图，需凭地图名/位置再补充排查。
