# 斜坡、地形重烘与地表焦痕指南

## 1. 六大零售剧场 TMP / PAL 批量提取

Steam 安装路径通常为 `C:\Program Files (x86)\Steam\steamapps\common\Command & Conquer Red Alert II`，容器涵盖：
- `TEMPERATE`：`temperatmd.ini` / `*.tem` / `isotem.pal`（`isotemp.mix` + `isotemmd.mix`）
- `SNOW`：`snowmd.ini` / `*.sno` / `isosno.pal`（`isosnow.mix` + `isosnomd.mix`）
- `URBAN`：`urbanmd.ini` / `*.urb` / `isourb.pal`（`isourb.mix` + `isourbmd.mix`）
- `NEWURBAN`：`urbannmd.ini` / `*.ubn` / `isoubn.pal`（`isoubn.mix` + `isoubnmd.mix`）
- `DESERT`：`desertmd.ini` / `*.des` / `isodes.pal`（`isodes.mix` + `isodesmd.mix`）
- `LUNAR`：`lunarmd.ini` / `*.lun` / `isolun.pal`（`isolun.mix` + `isolunmd.mix`）

提取目录放在 `%TEMP%`（如 `%TEMP%\it-all-theaters`），生成 `manifest.json` 供 `tools/bake_native_slopes.py` 复用；收尾后清理 `%TEMP%` 临时源，**绝不修改 Steam 安装目录，也不把零售 TMP 原始文件提交进仓库**。

> 注意：Windows 环境若 `python` 别名指向 Microsoft Store 占位符，请使用明确路径如 `C:\Users\admin\AppData\Local\Programs\Python\Python312\python.exe`。

## 2. `tools/bake_native_slopes.py` 原理与两大关键防坑

### 坑 1：单扫描线竖向拉伸奇异带（`c - a ≈ 2.0`）
- 屏幕等距投影里，`bake_native_slopes.py` 按 `sy + 15 * (x + y - rise)` 采样合成表面。
- 当某崖壁格的竖向对角高差 `c - a` 落入 `2.0 ± 0.45` 时，沿屏幕竖直方向 `(x + y - rise)` 的导数趋近于 0，整列像素反复采样同一条扫描线，形成肉眼可见的竖向拉丝（2026-11-30 在 `yr_all02umd` 11 组/48 格、`yr_sov07` 11 组/54 格、`yr_all07smd` 1 组/2 格全部证实为此数学根因）。
- **解法**：仅对落入奇异带（`abs(2.0 - (c - a)) <= 0.45`）且非南桥头保护区的崖壁格，按 `radius = 2, 3, 4` 逐级拓宽平滑高度采样核 `smooth_vertex(u, v, radius)`，跳出奇异带即停。对健康崖壁和已保护区域（如好莱坞南桥头）零干扰。

### 坑 2：`cliff_edges` 5×5 重采样在普通遭遇战图上的亚阈值拉丝与岩壁压扁
- `tools/check_native_terrain.py` 的告警阈值是单格 80% 像素沿 45° 竖向完全相等；当 `c - a ≈ 1.4 ~ 1.55` 时，采样仍会被拉长 3–4 倍，虽低于 80% 告警门槛（工具报 0 review），但有头实机肉眼一看就是明显的草地/岩壁竖条和悬崖压扁（已在 `yr_shrapnel`、`yr_hills` 实测复现）。
- **铁律**：
  - `use_cliff_edges` 仅限已逐组同机位肉眼验收的战役图白名单（`yr_all01umd`、`yr_all02umd`、`yr_all07smd`、`yr_sov07`）；
  - 其余全部零售地图（含全部 31 张含坡遭遇战/远征图）**只重烘真实斜坡 `ramp > 0` 与城市道路斜坡邻接平地 `road_edges`**，彻底修复斜坡路面与红砖人行道错位，同时 100% 保留原本锐利的垂直悬崖岩壁。

### 坑 3：带桥地图不能直接对 `_terrain.png` 裸跑重烘
- 高桥图（如 `yr_amazon`、`yr_bayopigs`、`yr_grinder`、`yr_hills`、`yr_pacific`、`yr_potomac`、`yr_seaofiso`、`yr_unrepent`）桥头往往紧贴斜坡/崖壁，直接把重烘覆盖到 `_terrain.png` 会擦除原桥头 SHP。
- **标准保桥流程**：
  1. 先对纯净底图 `*_bridge_ground.png` 跑 `bake_native_slopes.py` 生成新版 `*_bridge_ground.png`；
  2. 用旧图的逐像素差分（`old_terrain[x, y] != old_bridge_ground[x, y]`）提取精确桥面像素，原样叠回新版 `*_bridge_ground.png` 生成新版 `*_terrain.png`；
  3. 对新 `_bridge_ground.png` 和新 `_terrain.png` **分别**跑 `tools/check_native_terrain.py`，确认两者均 `review []`、`regression []`。

### 坑 4：光照烘焙防叠加
- `yr_all01umd` 等内置 `[Lighting]` 曲线的地图在 `bake_native_slopes.py` 末尾会对整图套用关卡光照，**只能以未照亮原始底图作为输入**，绝不可把已照亮的正式 `_terrain.png` 再次喂入导致二次变暗。

## 3. 原图地表焦痕 `[Smudge]`

- 零售地图 `[Smudge]` 节包含弹坑与焦黑印记（如 SOV01 36 处、SOV07 59 处、ALL07 4 处）。
- 使用 `tools/export_campaign_smudges.mjs` 导出 `assets/maps/yr/<id>_smudges.png`，在关卡挂载逻辑中叠挂到 `Ground` 上，并加上节点存在性判重以支持存读档无重复叠加。

## 4. 运行时普通斜坡立体机制（全仓自动生效）

注册进 `NativeMaps` 后，以下 3 项机制对所有零售图自动生效：
1. **斜坡高差与坡向通行边**：`NativeMaps.RAMP_CORNERS`（21 型四角高度，与 `ts-ra2` `rampHeights.ts` 21/21 对齐）+ `NativeMaps.slope_edge_passable(row, a, b)`，接入 `PathService` 的 `line_walkable`、`_smooth_path`、`_bounded_grid_path` 与 `AStarGrid2D` 路径峭壁缝守卫（`bridge_cell_mask` 自动放行桥格与桥头）。
2. **载具爬坡视觉俯仰**：`NativeMaps.slope_gradient()` + `Unit.slope_pose()`（平地与桥面零开销，普通斜坡按坡向法向自然抬仰并保持贴地阴影）。
3. **2 级高差峭壁直射通视阻断**：`NativeMaps.cliff_blocks_los()` + `Unit._cliff_blocks_weapon()`（当连线穿过的非桥实体格高出双方最高格 ≥2 层时阻断直射武器；空军、防空、高抛、导弹、心灵武器豁免）。

## 5. 验证清单

- 静态零告警：对全部改动图的 `_terrain.png` / `_bridge_ground.png` 跑 `tools/check_native_terrain.py`，均须 `review []`、`regression []`。
- 重导入 + 50 图审计：`Godot --headless --path . --import --quit-after 60` 退出码 0，`tests/all_map_slope_audit.tscn` 报 `failures=0`。
- 有头肉眼抽检（获准后）：至少对改动剧场的代表斜坡/悬崖做修前（`git show HEAD:...`）vs 修后同机位对比，重点盯悬崖背面的草地/雪地有没有低于 80% 阈值的竖向拉丝。
