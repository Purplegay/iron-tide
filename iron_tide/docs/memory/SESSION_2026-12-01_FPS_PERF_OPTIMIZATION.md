# 2026-12-01 · 英雄列传 FPS/TPS 模式 GPU 与 CPU 热点性能优化交接

## 1. 问题现象与实测根因定位

用户试玩「英雄列传」FPS/TPS 3D 模式后反馈**“很卡，能优化不”**。项目使用 `gl_compatibility`（OpenGL 3）渲染后端（`iron_tide/project.godot` L69），使用无头同口径探针对第三幕（`blacksite_base`）与第四幕（`vladivostok_harbor`）完成逐层剖析，定位到 4 大核心卡顿源：

1. **GPU 杀手 #1：海量活跃 `OmniLight3D` 击穿 OpenGL Compatibility 单 Pass 8 光源红线**
   - 优化前第三幕常驻活跃 `OmniLight3D = 32`（18 座敌方建筑每座 1 盏 `beacon_light` + 8 根灯柱 + 8 盏起义探照灯 + 篝火/电台/汤箱/遗物/英雄宝石/未隐藏枪口光），第四幕 `11`，团战开火爆炸时 `fx_pool.spawn_flash_light` 无上限叠加可达 15~25 盏。
   - 在 OpenGL Compatibility 下单物体单 Pass 最多接收 8 盏点光源；超限时单块超大 `UprisingTerrainMesh` 被迫重复 Multi-Pass 着色（第三幕高达 4~5 Pass × 12~20 次纹理采样 ≈ 80~100 次采样/像素）。
2. **GPU 杀手 #2：实时级联阴影投射三角面爆炸**
   - 优化前第三幕 `shadow_caster_tris = 579,110`（其中 VXL 真 3D 载具占 `313,692`，单辆坦克 `16k~35k` 面全部开启 `SHADOW_CASTING_SETTING_ON`；`UprisingTerrainMesh` 地形自身占 `34,848` 面且开了阴影投射），第四幕 `220,603`。
   - 主方向光 `MoonLight` 使用默认 4 级级联阴影（`SHADOW_PARALLEL_4_SPLITS`）且未限制有效距离，每帧阴影 Pass 渲染成本极高。
3. **GPU 杀手 #3：`uprising_terrain.gdshader` 逐像素无条件 4 格采样**
   - 每像素无条件对 2×2 四邻格各做 1 次 `splat_map` + 2~4 次 4K 图集 `textureGrad`（合计 12~20 次纹理采样/像素），即便绝大多数平坦基地/道路/雪地像素的 4 邻格材质完全相同。
4. **CPU 杀手 #4：`_update_hud_state` + `hud.update_hud` 每帧占模拟 CPU 50%~58%**
   - 优化前第三幕 `hud_state = 3.757 ms/frame`（占 `step_sim 7.552 ms` 的 50%），第四幕 `2.314 ms/frame`（占 `3.977 ms` 的 58%）。
   - 主要开销来自每帧对 `bar_ammo_reload` 新建 2 个 `StyleBoxFlat.new()`、右侧 9 张建造卡每帧全量 36 次 `add_theme_color_override` + 9 次 `pip_ctrl.queue_redraw()`、每帧无条件覆写全部静态 Label 文本触发 Control 重排、每帧调用两次 `_compute_enemy_hud_layout()` 重复做 3D→2D 投影。

---

## 2. 实际修改入口

- [uprising_terrain.gdshader](../../shaders/uprising_terrain.gdshader)：预采样 2×2 四角 `splat_map`，增加同质平坦块像素级等价快路径（四角材质一致时仅 1 次 `albedo_atlas` + 1 次 `normal_atlas` 采样）及过渡带相邻同槽角复用。
- [vxl_3d_mesh.gd](../../scripts/chronicles_tps/vxl_3d_mesh.gd)：关闭高面数 `VxlHullMesh` / `VxlTurretMesh` 阴影投射，在 `hull_pivot` 下挂接贴合车体包围盒的 12 三角面低模阴影代理 `VxlShadowProxy`（`SHADOW_CASTING_SETTING_SHADOWS_ONLY`）；`update_pose()` 增加 `_hit_flash_nonzero` 门控避免静止每帧写入 `hit_flash = 0.0`。
- [uprising_map_loader.gd](../../scripts/chronicles_tps/uprising_map_loader.gd)：关闭 `UprisingTerrainMesh`、`UprisingWaterPlane`、`UprisingRoads` 以及小尺寸（`<2.6m`）或镂空（`TRANSPARENCY_ALPHA_SCISSOR`）`MultiMeshInstance3D` 的自投阴影；`max_worklights` 默认降为 `0`。
- [level_builder.gd](../../scripts/chronicles_tps/level_builder.gd)：主方向光 `MoonLight` 改为 `SHADOW_PARALLEL_2_SPLITS`（`directional_shadow_max_distance = 72.0`、`split_1 = 0.24`、`fade_start = 0.82`）；四幕 `max_worklights` 设为 `0`；灯柱提高灯泡自发光倍率并去除冗余 `OmniLight3D`；去除电台/热汤箱/遗物/撤离光柱/路障的小点光并关闭光环/光柱阴影投射（保留核心 `campfire_light`）。
- [enemy_structure.gd](../../scripts/chronicles_tps/enemy_structure.gd)：仅 `is_conyard`（主基地建造厂）保留 1 盏 `beacon_light`，其余建筑由自身 3D 自发光窗与光棱球表现。
- [fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)：`spawn_flash_light()` 新增 `MAX_ACTIVE_FLASH_LIGHTS = 2` 循环复用上限（释放前立即置 `visible = false` 与 `light_energy = 0.0` 防同帧残留）；`_spawn_molotov_fire_zone()` 限制最多同时 1 个火池持点光；`spawn_ring()` 关闭阴影投射；保留燃烧瓶飞行期单盏 `BottleFlameLight`（兼顾雪夜视觉与专项回归）。
- [player_controller.gd](../../scripts/chronicles_tps/player_controller.gd)：`muzzle_light` 非开火时设 `visible = false`，开火置 `true`、衰减归零即刻隐藏。
- [stage.gd](../../scripts/chronicles_tps/stage.gd)：`spawn_medkit()` 移除每箱额外挂载的 `OmniLight3D`。
- [hud.gd](../../scripts/chronicles_tps/hud.gd)：缓存 `bar_ammo_reload` 四态样式键消除每帧 `StyleBoxFlat.new()`；为 9 张建造卡增加 `_last_sig` 脏检测；为顶部/弹药/姿态/分数/补给/电力标签补齐变更缓存；缓存当帧 `_cached_enemy_hud_layout` 供 `_draw_player_world_hud` 直接复用；`radar_ctrl` / `enemy_seek_card_ctrl` / `skill_bar_ctrl` 启用 30Hz 节流重绘（准星与 3D 头顶血条保持 60Hz）。

---

## 3. 优化前后同口径实测数据对比（Godot 4.7.2 无头隔离实测）

| 指标 | 第三幕优化前 | 第三幕优化后 | 变化 | 第四幕优化前 | 第四幕优化后 | 变化 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 常驻活跃 `OmniLight3D` | 32 | **4** | **-87.5%** | 11 | **3** | **-72.7%** |
| 团战峰值活跃 `OmniLight3D`（12 枚大爆+开火） | >40 | **6**（≤8 红线） | 消除 Multi-Pass | >20 | **5**（≤8 红线） | 消除 Multi-Pass |
| 主方向光级联阴影 | 4 级 / 无距离上限 | **2 级 / 72m** | 阴影 Pass 减半 | 4 级 / 无距离上限 | **2 级 / 72m** | 阴影 Pass 减半 |
| 阴影投射三角面 `shadow_caster_tris` | 579,110 | **176,777** | **-69.5%** | 220,603 | **41,565** | **-81.2%** |
| 地表平坦像素 4K 图集采样 | 8~16 次/像素 | **2 次/像素** | **-75% ~ -87%** | 8~16 次/像素 | **2 次/像素** | **-75% ~ -87%** |
| `hud_state` CPU 耗时（ms/frame） | 3.757 ms | **0.808 ms** | **-78.5%** | 2.314 ms | **0.325 ms** | **-86.0%** |
| `step_simulation` CPU 总耗时（ms/frame） | 7.552 ms | **5.749 ms** | **-23.9%** | 3.977 ms | **1.150 ms** | **-71.1%** |

> 说明：以上为无头模式下的场景几何/光源计数与 CPU 模拟耗时实测（不宣称已实测有头显卡具体 FPS 数值）；有头实机显卡帧率体感、光影层次与阴影观感待玩家试玩确认。

---

## 4. 无头隔离回归验证范围（全绿 354 / 354，0 失败）

使用 `Godot_v4.7.2-stable_win64_console.exe --headless` 配合 `%TEMP%\CodexIronTideValidation\` 独立隔离存档目录实测：
- `tests/chronicles_tps_regression.tscn`：**255 / 255 通过（0 失败）**
- `tests/uprising_map_regression.tscn`：**40 / 40 通过（0 失败）**
- `tests/chronicles_fps_ra3_building_fx_regression.tscn`：**14 / 14 通过（0 失败）**
- `tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过（0 失败）**
- `tests/chronicles_molotov_regression.tscn`：**13 / 13 通过（0 失败）**
- `tests/chronicles_fps_enemy_seek_regression.tscn`：**10 / 10 通过（0 失败）**
- `tests/chronicles_fps_power_limit_regression.tscn`：**9 / 9 通过（0 失败）**

## 5. 待验证与后续可继续深挖空间

- **待有头实机确认**：第三/四幕在真实显卡（OpenGL Compatibility）下的实际帧率流畅度、2 级级联 72m 阴影过渡、VXL 12 面车影代理观感及去冗余点光后的夜景氛围亮度。
- **若后续仍需进一步压低 CPU/GPU**：
  - `enemy_actor.gd` 的 `step_ai`（第三幕 23 敌占 ~1.74ms）可进一步对远距非交战单位做轻量寻敌节流或降频更新；
  - `uprising_map_loader.gd` 若在低配核显上仍感重，可为 `UprisingProps` 增加远距可见剔除范围（`visibility_range_end`）。
