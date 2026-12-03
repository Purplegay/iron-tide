# v0.38 · 2026-12-03 · C&C4 与 RA3 战场模型尺寸校准及资产体积全面瘦身

## 1. 任务目标与两项维度

围绕用户提出的两个需求同步推进并闭环验收：
1. **战场模型尺寸与分体系碰撞体积校准**：将 C&C4（GDI）与 RA3（T1 苏联、T3 苏联与起义扩展单位/建筑）的 3D 视觉比例对齐 RA2 实体基准、消除建筑溢格穿模（按 `BUILD_GRID = 40px`），同时为 C&C4 超重单位（猛犸/乳齿象）与移动/部署爬行者保留约 +10%~15% 压迫感；**纯同体系对局（C&C4 内战 / RA3 内战）保留各自原版碰撞半径，跨体系混战自动切换对齐 RA2 的 `cross_radius`**。
2. **C&C4 与 RA3 资产磁盘/打包体积全面瘦身（P1 + P2 + P3）**：在不牺牲画质与听感的前提下，系统性消除跨目录重复拷贝、明文浮点 JSON 膨胀、48 kHz 未压缩 PCM 音频与巨型地形/漫反射 PNG。

---

## 2. 实际改动清单

### 2.1 战场模型尺寸与分体系碰撞
- **新增 [scripts/rules/cross_scale.gd](../../scripts/rules/cross_scale.gd)**（`class_name CrossScale`）：
  - `era_of_data()` / `era_of_country()` / `era_of_faction()` 统一识别 `cnc4` / `ra3` / `ra2` 体系；
  - `effective_radius(data, battle, fallback)`：当对局所有参战方均为同体系时返回原 `radius`（保留原碰撞与既有单体系手感）；当对局存在跨体系参战方时返回对齐 RA2 基准的 `cross_radius`。
- **接入入口**：
  - [scripts/world/battle.gd](../../scripts/world/battle.gd)：`spawn_unit()` 中将 `u._combat_world = self` 提前至 `u.setup()` 前，使单位初始化物理碰撞体时即可读取当前战局阵营构成；
  - [scripts/units/unit.gd](../../scripts/units/unit.gd) 与 [scripts/buildings/building.gd](../../scripts/buildings/building.gd)：`radius` 改由 `CrossScale.effective_radius(...)` 计算（建筑底层 `CollisionPolygon2D` 仍严格保持原版 `foundation` 占格）。
- **校准 42 个单位与建筑配置**（保留原 `radius` 不动，校准 `cnc4_scale` / `cnc4_frame_size` 并补充 `cross_radius`）：
  - [data/cnc4_gdi.json](../../data/cnc4_gdi.json)（17 单位 + 5 建筑）：步兵缩放 `0.62/0.58`（`cross_radius=8/9`）、猎手/冲击波/沙暴 `0.66`（`cross_radius=15`）、泰坦 `0.74`（`17`）、奥卡 `0.66`（`14`）、猛犸/乳齿象 `0.58/0.56`（`20/22`，保留 +15% 压迫感）、三系爬行者 `0.70–0.72`（`4x3` 贴合不溢格，`cross_radius=40`）、守护者/导弹塔 `0.84/1.06`（`2x2` 贴合，`cross_radius=22`）。
  - [data/ra3_soviet.json](../../data/ra3_soviet.json)（`R3APOC` `0.82/cross_radius=19`、`R3TESLA`/`R3REAPER` `cross_radius=16`）、[data/ra3_expansion.json](../../data/ra3_expansion.json)（`R3FUTURE` `0.90/19`、`R3HARBINGER` `0.84/22`）。
  - [data/ra3_soviet_t1.json](../../data/ra3_soviet_t1.json)（4 单位 + 12 建筑）：校准 `R3S_MCV`/`R3S_RAY`/`R3S_FROG`/`R3S_MINER` 及全部 12 座 T1 苏联建筑（`R3S_FACT` `0.66`、`R3S_REF` `0.68`、`R3S_BARR` `0.68`、`R3S_POWER`/`R3S_CRANE` `0.70`、`R3S_WALL` `0.64`、`R3S_SENTRY`/`R3S_AA` `0.72`，消除 `4x4`/`4x3`/`3x3`/`1x1` 溢格穿插）。

### 2.2 资产瘦身管线（`AssetIO` + P1/P2/P3）
- **新增 [scripts/core/asset_io.gd](../../scripts/core/asset_io.gd)**（`class_name AssetIO`）：
  - `load_json()` / `has_json()`：透明支持 `ITGZ` 魔数（`4B magic + 4B uint32 raw_len + GZIP payload`）压缩容器 `*.json.bin`（后缀 `.bin` 原生命中 `package_windows.py` 的 `include_filter="*.json,*.csv,*.txt,*.v3d,*.bin"`），并向后兼容明文 `.json`；
  - `resolve_texture_path()`：透明支持 `.png → .webp` 与 `_shared/textures/` 共享贴图回退。
- **升级 17 个运行时与测试加载器**：覆盖 `cnc4_building_model.gd`、`ra3_expansion_model.gd`、`ra3_bone_animation.gd`、`ra3_hero_infantry_model.gd`、`ra3_map_structure_3d.gd`、`ra3_world_3d_stage.gd`、`ra3_skirmish_backdrop_3d.gd`、`ra3_build_preview.gd`、`cnc4_droppod_3d.gd`、`cnc4_projectile_3d.gd`、`ground.gd`、`grand_world_host.gd`、`uprising_map_loader.gd`、`fx_pool.gd`、`ra2_structures_3d.gd`、`ra3_prop_library.gd` 及对应回归脚本。
- **P1（零损去重与清理，共省 215.76 MB）**：
  - C&C4 GDI 未引用孤儿 `.wav` 清理（313 个 / 51.00 MB）+ 重复 `.wav` 归池 `assets/cnc4/gdi/_shared/audio/`（1.63 MB）；
  - RA3 `skirmish_3d/` 早期 6 张地图重复子目录迁回 `_shared/`（删除 878 份重复 / 117.88 MB，迁移 137 份唯一文件，保留 11 份本地差异）；
  - RA3 `_shared/structures/` 重复通用贴图（如 186 份 `CBBuilding_Holes.png`）归池 `_shared/textures/`（303 份 / 24.50 MB）；
  - 清理 0 引用的 `assets/ra3/ui/red_alert/native_audio/` 离线 manifest 索引（12 文件 / 20.75 MB）。
- **P2（JSON 压缩 + 音频重采样，共省 408.64 MB）**：
  - 1,482 个 `skin.json` / `animations.json` / `extras.json` / `heightmap.json` / `props/*.json` 浮点 4 位小数规整 + GZIP-9 压为 `*.json.bin`：`322.85 MB → 34.28 MB`（**-89.4%**，省 **288.57 MB**）；
  - 1,418 个 48/44.1 kHz 未压缩 WAV 抗混叠重采样为 22.05 kHz 单声道 16-bit PCM（保留 `.wav` 文件名与 Godot QOA `compress/mode=2`）：`218.41 MB → 98.34 MB`（**-55.0%**，省 **120.07 MB**）。
- **P3（大型漫反射与地形 PNG → WebP q88，共省 594.18 MB）**：
  - 使用 Godot 4.7.2 内置 `Image.save_webp(..., true, 0.88)` 转换 472 张大型纯色彩地形与漫反射图（`assets/maps/yr/ra3_*_terrain.png`、`skirmish_3d/*/terrain_albedo_atlas.png`、`uprising_maps/` 与 `_shared/` >=120KB 非法线/非数据漫反射图），**严格跳过所有 `*_nrm`/`*_spm`/`*_splat*`/`*_depth*`/`*_ao*`/`*_mask*`/`*_dmg*` 与 UI 图标**：`700.58 MB → 106.40 MB`（**-84.8%**，省 **594.18 MB**）。

---

## 3. 实测体积总账（不含 `.git` / `.godot`）

| 资产范围 | 优化前 | 优化后 | 净节省 | 降幅 |
|---|---:|---:|---:|---:|
| `assets/cnc4/` | `146.01 MB` | **`49.73 MB`** | `-96.28 MB` | **-65.9%** |
| `assets/ra3/` | `1,538.43 MB` | **`715.58 MB`** | `-822.85 MB` | **-53.5%** |
| `assets/maps/yr/ra3_*.{png,webp}` | `334.29 MB` | **`41.28 MB`** | `-293.01 MB` | **-87.7%** |
| **全仓 `assets/` 合计** | `3,080.56 MB` | **`1,871.22 MB`** | **`-1,209.34 MB`** | **-39.3%** |

---

## 4. 验证范围与待验证项

- **已实测通过（Godot 4.7.2 隔离 `APPDATA` 无头验收）**：
  - 全量 `--headless --import`：`IMPORT_EXIT=0, IMPORT_ERRS=0`；全仓 `assets/` 孤儿 `.import` 数为 `0`。
  - `node ../tools/check-cross-economy.mjs`：`mapped=179, excluded=6, errors=[]`。
  - 新增 `tests/cross_scale_regression.tscn`：**24/24 PASS**（覆盖纯 C&C4/纯 RA3 保留原碰撞、跨作混战切换 `cross_radius`、建筑/单位视觉缩放与 `Unit.setup()` 实际物理半径）。
  - `tests/cnc4_gdi_skirmish_regression.tscn`：**`CNC4_GDI_DONE errors=0`**（全员 `*.json.bin` + 共享音频池 + 22kHz WAV 通过）。
  - `tests/ra3_soviet_t1.tscn`：**`checks=388 failed=0`**。
  - `tests/ra3_infinity_isle_regression.tscn`：**`passed=77 failed=0`**（含 `terrain_albedo_atlas.webp`、`heightmap.json.bin`、`_shared` 3D 道具与多作 3D 模型加载绑定）。
- **待有头试玩目检确认**：
  - 三作（RA2 + RA3 + C&C4）同屏混战下的实际 3D 视觉比例观感、密集造楼贴格表现与 WebP 地形/漫反射贴图近景细节；
  - 其余 49 张 RA3 3D 地图与英雄列传 TPS 场景的实机抽检与完整 Windows 打包 `.pck` 成品体积实测。
