# 2026-12-03 战争迷雾（黑幕）中 3D 建筑退化为红色方块修复记录

## 现象与根因
- **现象**：开启战争迷雾时，敌方 C&C4 建筑（如三系爬行者基地、守护者火炮塔、导弹防御塔）在被侦察后重新落入已探索黑幕中，画面上显示为一个纯红色等距长方体方块。
- **根因**：
  - `scripts/world/fog_building_memory.gd` 的 `Silhouette._draw()` 仅依赖 `building.fog_pose()` 提供的 2D SHP 贴图层数组；当 `pose.is_empty()` 时，回退执行 `Iso.box(self, base, radius * 1.5, radius * 1.5, radius * 0.85, tint.darkened(0.35), tint.lightened(0.2))` 绘制纯色等距方块。
  - `scripts/buildings/building.gd` 的 `_build_fog_pose()` 只检查 `_ra2`（2D RA2/YR 精灵图集）。C&C4 3D 建筑（`_cnc4_model`）与 RA3 3D 地图建筑（`_ra3_map_model`）均为实时 3D `SubViewport` 模型，`_ra2` 为空，因此 `fog_pose()` 返回空数组并落入红方块回退。

## 实际改动
1. **`scripts/buildings/building.gd`**：
   - 新增 `fog_model_3d() -> Dictionary`，为 C&C4 3D 建筑（`kind="cnc4"`）和 RA3 3D 地图建筑（`kind="ra3_map"`）输出纯标量/字符串快照（记录目录、建筑 ID、朝向、量化炮塔角、T1~T3 科技等级、受损状态、施工进度、空降态、画框尺寸、缩放与地面高差 `lift`）。普通 RA2 2D 建筑返回 `{}`，不改变既有数据结构与快路。
2. **`scripts/buildings/cnc4_building_model.gd`**：
   - 抽离静态骨骼采样 helper `_sample_channels_into()`。
   - 新增静态 `build_fog_snapshot(parent, spec, house_col, radius)` 与 `sync_fog_snapshot_view(snap)`：复用 `resources[folder]` 既有 `ArrayMesh` 与 `_mip_textures`，按需创建 `384×384` `MSAA_4X`、`UPDATE_ONCE` 独立 3D `SubViewport`，精确还原科技阶显隐、受损贴图、地面裁切、展开/建造骨骼帧、炮塔朝向、三点光自阴影与 `Iso.eff_angle()` 视角同步。
3. **`scripts/buildings/ra3_map_structure_3d.gd`**：
   - 新增静态 `build_fog_snapshot(parent, snap_spec, house_col)`、`sync_fog_snapshot_view(snap)` 与 `_sync_static_camera()`：复用 `_load_pack` 与 `SPECS`，以非动画 `UPDATE_ONCE` 模式单帧渲染 3D 地图建筑残影，匹配中立/阵营色与受损比例。
4. **`scripts/world/fog_building_memory.gd`**：
   - `observe()` 捕获并缓存比对 `model_3d`（普通 2D 建筑不写该键，保持旧档与既有测试兼容）。
   - `Silhouette` 支持 `model_3d`、`lift`（`Iso.begin_lifted`）、按需 `setup_3d()`、2 帧预热后自动 `set_process(false)` 零常驻消耗、视角旋转 `sync_3d_view()`，并在显示 3D 快照时设 `material = null` 跳过 2D RA2 调色板替换着色器。
   - `valid()` 新增 `valid_model_3d()` 严格校验白名单路径（`res://assets/cnc4/` 与安全 `map_id`/`struct_id`）、阻断 `..`/`\` 路径穿越并校验全部数值与布尔字段，保证存读档安全还原。
5. **`tests/fog_building_memory_regression.gd`**：
   - 在 `EXTENDED` 模式追加 C&C4 进攻爬行者（`C4GDI_CRAWLER`）迷雾观测、受损更新、隐藏后 `Silhouette.model_3d` 与 `material == null` 校验、快速存读档校验及非法路径穿越拒绝校验。

## 验证范围与结果
- **引擎校验**：Godot 4.7.2 无头隔离 `APPDATA` 执行 `--import --quit`，`EXIT_CODE=0`，`ZERO ERRORS`。
- **无头回归（隔离存档）**：
  - `tests/fog_building_memory_regression.tscn`：`EXIT=0`，`failed=0`（含新增 C&C4 3D 迷雾与存读档白名单断言）。
  - `tests/fog_engineer_capture_regression.tscn`：`EXIT=0`，`failed=0`。
- **真机 GPU 视觉验收（未激活私有隔离桌面 RTX 5060 Ti）**：
  - 通过 `tools/windows_isolated_desktop.py` 同屏放置视野内活体 `C4GDI_CRAWLER` 与黑幕中 `C4GDI_CRAWLER`、`C4GDI_CRAWLER_DEF`、`C4GDI_GUARDIAN`、`GAPOWR`；实测 3 座 C&C4 黑幕建筑均 `live_visible=false`、`shown=true`、`has_snap_3d=true`、`ghost_material_null=true`、`ghost_processing=false`，0 脚本/Shader 报错，关键帧目检确认黑幕中呈现完整 3D PBR 模型、红队阵营色、接地阴影与正确遮挡，彻底消除红方块。
- **待玩家试玩确认范围**：
  - RA3 3D 地图建筑（`RA3_TIKIHUT`/`RA3_OBSPOST`/`CAOILD`）在真机黑幕下的观感，以及有头对局中视角旋转、T2/T3 升阶后进入黑幕及存读档复原观感。
