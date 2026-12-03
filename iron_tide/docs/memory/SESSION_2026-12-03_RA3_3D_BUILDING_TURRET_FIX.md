# 2026-12-03 · 修复 3D 战场（RA3 地图）哨戒炮等独立旋转炮塔建筑炮塔消失与半血底座错帧

## 现象与根因

玩家在 RA3 3D 雪地遭遇战地图（`Ra3World3DStage`）中反馈哨戒炮（`NALASR`）“没了”，截图仅能看到受损后的六爪金属底座而缺失整个机枪炮塔。

经排查 `iron_tide/scripts/world/ra3_world_3d_stage.gd`，查实两处根因：

1. **建筑代理未渲染 `BuildingTurretArt` 独立炮塔图层**：
   - `_spawn_building_proxy()` 仅创建了主体 `quad`/`mat`，未创建 `tur_quad`/`tur_mat`。
   - `_update_building_proxy()` 未同步 `b._turret_art`，导致全部 7 座带独立 VXL 旋转炮塔的 RA2/YR 建筑（`NALASR` 哨戒炮、`NAFLAK` 防空炮、`NASAM` 爱国者飞弹、`GTGCAN` 法国巨炮、`YAGGUN` 尤里盖特机炮、`CAOUTP` 科技前哨站、`YAREFN` 尤里矿石精炼厂）在 3D 舞台上均不显示炮塔。
   - `_sprite_hits_screen_point()` 亦仅对 `Unit` 检测 `tur_quad` 像素命中，未覆盖带独立炮塔的 `Building`。
2. **建筑受损帧下标越界至阴影帧**：
   - `_update_building_proxy()` 原逻辑为 `if b.hp < b.max_hp * 0.5 and int(art.get("dmg", 0)) > 0: frame_idx = int(art.get("dmg", 0))`。
   - 对 `dmg: 3` 的 RA2 建筑（如 `NALASR`，图集共 6 帧：0=完好、1=中伤、2=重伤、3..5=阴影），血量低于 50% 时会直接跳到 `frame_idx = 3`（阴影帧），导致连建筑底座主体一并消失或错显示为阴影点。

## 实际改动

- `iron_tide/scripts/world/ra3_world_3d_stage.gd`：
  - `_spawn_building_proxy()`：为建筑代理新增 `tur_quad` 与 `tur_mat`（复用 `BILLBOARD_SHADER`，默认隐藏；同时已被 `_sync_status()` 自动纳入超时空/心灵等状态着色目标）。
  - `_update_building_proxy()`：
    - 建筑主体帧改用 `b._body_damage_frame()`（与 2D `Building` 完全同源，按 0/1/2 及双帧/碉堡规则取帧，杜绝越界至阴影帧）；同步兼容 `under_construction` / `_buildup_play >= 0.0` 期间播放 `b._buildup_art` 并隐藏独立炮塔。
    - 完整同步 `b._turret_art`（`BuildingTurretArt`）：按 `_projected_facing(..., tur.angle, ...) + tur.facing_offset` 计算随 3D 相机偏航自适应的炮塔朝向帧，叠加 `tur.spin_pose * tfac`（盖特旋转）与 `tur.recoil_pose()`（法国巨炮后坐力贴图 `recoil_art` 及 `_pose_origins()`），严格复用 2D 像素公式 `base_px + fsz * 0.5 + tur.offset - origin_px` 计算 `anchor_x/anchor_y`，并以 `cam_z_bias = 0.28` 置于底座前方，同步阵营色、选框描边及迷雾/轨道空降隐藏清理。
  - `_sprite_hits_screen_point()`：扩展支持 `Building` 的 `tur_quad` 像素命中检测与 `rec.body_art` 建造图集命中。
- `iron_tide/tests/ra3_stage_building_turret_regression.gd` / `.tscn`：新增无头回归测试，覆盖全部 7 座带炮塔建筑及无炮塔对照建筑 `TESLA`。

## 后续追加修复：磁暴线圈半血蓝色剪影复验与 3D 弹坑米黄方形贴片（同日）

用户随后补充两张实机截图：
1. **红血磁暴线圈（`TESLA`）变成纯蓝色棒槌剪影**：核对 `assets/ra2/shp/TESLA.png` 确认为帧 3（阴影帧），正是上述 `frame_idx = int(art.get("dmg", 0)) = 3` 越界缺陷导致（旧进程尚未重启）；已在回归中追加 `TESLA` 45% / 20% 血量 `body_frame == 1 / 2` 断言确证根除。
2. **建筑毁坏后地面弹坑呈米黄色不透明方形贴片**：
   - 根因：`assets/ra3/skirmish_3d/_shared/ea_decals/soviet_heavy_scorch.png` 是 EA 原版白底、全像素 `alpha == 255`（65,536/65,536 全不透明）的正片叠底焦痕贴图，而 `_load_uprising_decals()` 直接以 `TRANSPARENCY_ALPHA` + `DIFFUSE_LAMBERT_WRAP` + `Color(0.90, 0.88, 0.86, 0.90)` 绘制，导致白底在雪地上变成成片旋转的米黄色正方形纸片；同时 `ex_scorch01.webp` 4×4 图集中索引 `4, 5, 10` 三格含鲜绿草皮边缘，在雪地/城市地图色差明显。
   - 修复（`iron_tide/scripts/world/ra3_world_3d_stage.gd`）：
     - 新增 `_load_scorch_alpha_tex()`，对不透明白底焦痕图在内存执行精确白底去底（Color-to-Alpha）+ 4px 边界淡出并生成 Mipmap 缓存，四角严格 `alpha = 0`、中心焦炭与烟熏自然保留。
     - `_load_uprising_decals()` 的目录存在性检测改经 `AssetIO.resolve_texture_path` 兼容 `.webp`，并将两套弹坑材质 `albedo_color` 调整为中性 `Color(0.95, 0.95, 0.95, 0.92)`。
     - `_sync_craters()` 启用 `SCORCH_NEUTRAL_CELLS = [0, 1, 2, 3, 6, 7, 8, 9, 11, 12, 13, 14, 15]` 跳过绿草边子图 `4, 5, 10`。

## 验证范围与结果

- **已验证（无头隔离回归）**：
  - 使用 Godot 4.7.2 控制台版（`Godot_v4.7.2-stable_win64_console.exe`）与独立 `APPDATA` 隐藏控制台无头执行 `tests/ra3_stage_building_turret_regression.tscn`：
    - **`RESULT checks=72 failed=0`**，STDERR 0 报错。
    - 实测项：7 座独立炮塔建筑全部显示 `tur_quad` 且绑定贴图/前置深度；`TESLA` 无炮塔且 45%/20% 血量分别稳定取 `body_frame = 1 / 2`（不跳阴影帧 3）；`NALASR` 在 100%/45%/20% 血量下保持 `body_frame = 0 / 1 / 2` 且炮塔始终可见；默认偏航下 3D 投影朝向与 2D `BuildingTurretArt.facing()` 对齐；炮塔随 `angle` 旋转切帧；点击炮塔屏幕投影中心命中 `NALASR`；建造动画期切至 `_buildup_art` 并隐藏炮塔、完工恢复；`GTGCAN` 后坐力切换 `recoil_art`；`YAGGUN` `spin_pose = 1` 切入旋转帧段不越界；`soviet_heavy_scorch` 转换后四角 `alpha <= 0.005` 且中心焦炭核心 `max_a >= 0.85, dark_r <= 0.25`；`SCORCH_NEUTRAL_CELLS` 排除绿草子图 `4/5/10`。
- **未验证范围**：
  - 尚未在有头 GPU 窗口中实机目检雪地图重启后磁暴线圈受损态与建筑炸毁后地面焦坑实景（待玩家试玩确认）。
