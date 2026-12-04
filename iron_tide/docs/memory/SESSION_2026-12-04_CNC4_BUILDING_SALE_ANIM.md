# C&C4 建筑出售收起动画修复与双地图分流记录（2026-12-04）

## 现象与根因

1. **原状与根因**：
   - 玩家或 AI 出售建筑时，`Building.retire_sold()` 调用 `scripts/buildings/building_sale_fx.gd:play(self)`。
   - `building_sale_fx.gd` 此前仅在 `building.data.has("ra3_angle") and building._cnc4_model != null` 时分流至 `ra3_sale_fx.gd`，否则回退到 RA2 2D 建造精灵序列 `_buildup_art`。
   - C&C4 建筑使用 3D 骨骼模型（`cnc4_model`）且不含 `ra3_angle` 和 `_buildup_art`，导致 `building_sale_fx.play()` 直接返回 `null`，建筑被 `hide()` + `queue_free()` 原地瞬间消失，没有任何出售动画。
2. **附带发现的模型离体空引用缺陷**：
   - `Cnc4BuildingModel` 在 `_ready()` 与 `NOTIFICATION_RESET_PHYSICS_INTERPOLATION` 中会延迟调度 `call_deferred(&"sync_pose", true)`。
   - 当建筑刚落地或 `reparent` 到出售视觉节点并置 `m.actor = null` 后，若延迟的 `sync_pose(true)` 触发，会访问 `actor._col` 报 `Invalid access to property or key '_col' on a base object of type 'Nil'`。

## EA 原版核对与全部 13 座 C&C4 建筑部署剪辑普查

核对 `../refs/ea-modding-support/Tiberian Twilight/Xml/` 下 `BaseStructure.xml`、`BaseCrawlerObject.xml` 与 `GDI/Structures/GDIStructureA..J.xml` 及全量项目资产（含 `.json.bin` ITGZ）：

| 建筑 ID | EA XML / 定位 | `has_build_layer` (`build.json`) | 部署剪辑 | 帧数 @ FPS | 出售倒放时长 | 特殊处理 |
| --- | --- | --- | --- | --- | --- | --- |
| `C4GDI_GUARDIAN` | `GDIStructureC` 守护者加农炮 | false | `BLDA` | 31f@30 | 1.50s | 倒放 `BLDA` + `ground_clip_y=-0.5` |
| `C4GDI_MISSILE` | `GDIStructureD` 导弹塔 | false | `BLDA` | 31f@30 | 1.00s | 倒放 `BLDA` + `ground_clip_y=-0.5` |
| `C4GDI_BUNKER` | `GDIStructureB` 装甲地堡 | **true** | `BLDA` | 75f@30 | 1.50s | **切显示 `BUILD.` 施工层并隐藏主网格** |
| `C4GDI_TUNNEL` | `GDIStructureE` 隧道网络 | **true** | `BLDA` | 46f@30 | 1.50s | **切显示 `BUILD.` 施工层并隐藏主网格** |
| `C4GDI_FALCON` | `GDIStructureF` 猎鹰火箭塔 | false | `BLDA` | 31f@30 | 1.00s | 倒放 `BLDA` + `ground_clip_y=-0.5` |
| `C4GDI_FOCUS` | `GDIStructureG` 聚焦光束塔 | false | `BLDA` | 35f@30 | 1.50s | 倒放 `BLDA` + `ground_clip_y=-0.5` |
| `C4GDI_SKYSTRIKE` | `GDIStructureH` 天袭火炮 | **true** | `BLDA` | 41f@30 | 1.50s | **切显示 `BUILD.` 施工层并隐藏主网格** |
| `C4GDI_CRYSTAL_SHIELD` | `GDIStructureI` 水晶护盾 | false | `BLDA` | 45f@30 | 1.50s | 倒放嵌套伸缩/花瓣折叠 + 隐藏护盾罩 |
| `C4GDI_ION_CANNON` | `GDIStructureJ` 离子炮上行站 | false | `BLDA` | 68f@30 | 1.50s | 倒放 `BLDA` + `ground_clip_y=-0.5` |
| `C4GDI_MINING_STATION` | 泰伯利亚采矿站 | false | `CPTR` | 202f@30 | 1.25s | **压缩时长至 1.25s + 根骨沿 `-Y` 沉地（与 `ground_clip_y` 双地图一致裁切）** |
| `C4GDI_CRAWLER` / `_DEF` / `_SUP` | 爬行者基地（`is_hq`，玩家不可直接出售） | false | `UT1`/`UT2`/`UT3` | 40f/40f/30f@30 | 1.45s / 1.15s | 脚本/系统调用 `retire_sold()` 时亦正常倒放收起并隐藏护盾罩 |

## 实际修改入口

1. 新增 [`scripts/buildings/cnc4_sale_fx.gd`](../../scripts/buildings/cnc4_sale_fx.gd)：
   - 在 `retire_sold()` 保持原逻辑立即退场与返还资金的前提下，接管 `Cnc4BuildingModel` 所有权（`m.set_process(false)`、`m._detached = true`、`m.reparent(fx)`、`m.actor = null`、`b._cnc4_model = null`），加入 `"cnc4_sale_visuals"` 组。
   - 对 `has_build_layer` 建筑（地堡/隧道/天袭火炮）切换显示 `BUILD.` 网格层、隐藏常态主网格；对所有建筑启用 `ground_clip_y = -0.5` 并隐藏 `fire_light` / `dmg_light` / `build_light` / `shield_mesh_node`。
   - 对正在展开中（`_buildup_left > 0` 或 `_cnc4_unpack_left > 0`）就被出售的建筑，从当前展开进度无缝倒放回 `0.0`，不跳回 `1.0`。
   - 对 `C4GDI_MINING_STATION`（`CPTR` 剪辑主塔身高度 `167.6` 不下沉），对根骨骼（`parent < 0`）施加随 `(1.0 - progress)^1.25` 递增的 `-Y` 位移，确保在 RA2 等距 `SubViewport` 与 RA3 三维舞台的 `cnc4_object_gdi.gdshader`（`VERTEX.y * map_model_scale`）中均被 `ground_clip_y = -0.5` 整齐裁切入地。
   - **双地图独立渲染分流**：
     - RA2 等距地图：`_render_sale_ra2_map()` 跟随 `Iso.eff_angle()` 同步 `hull.rotation.y` 与 `world_to_map`，按 `SubViewport.UPDATE_ONCE` 刷新并绘制随 `progress` 渐隐的地面阴影椭圆；处于战争迷雾时隐藏并停用 `SubViewport`。
     - RA3 三维舞台：`_render_sale_ra3_map()` 挂接独立 `proxy.root` 到 `world.stage_3d._root_3d`，调用 `_sync_native_geometry()` 驱动主场景 3D 渲染，关闭离屏 `SubViewport`，并同步战争迷雾可见性；动画结束 `_exit_tree()` 时销毁 `proxy.root`。
   - 倒放期间按可见性节流生成底座扬尘粒子，暂停/结算期间严格冻结进度。
2. [`scripts/buildings/building_sale_fx.gd`](../../scripts/buildings/building_sale_fx.gd)：
   - 当 `building._cnc4_model != null and building.is_inside_tree()` 时，按 `ra3_angle` 分流至 `ra3_sale_fx.gd`（RA3 建筑）或 `cnc4_sale_fx.gd`（C&C4 建筑），RA2 2D 建筑路径不变。
3. [`scripts/buildings/cnc4_building_model.gd`](../../scripts/buildings/cnc4_building_model.gd)：
   - `sync_pose()` 增加 `if hull == null or _detached or not is_instance_valid(actor): return`，修复离体延迟调用访问 `actor._col` 报错。
4. 测试与版本文档：
   - 新增 [`tests/cnc4_sale_regression.gd`](../../tests/cnc4_sale_regression.gd) / [`tests/cnc4_sale_regression.tscn`](../../tests/cnc4_sale_regression.tscn)。
   - 在 [`tests/map_render_split_regression.gd`](../../tests/map_render_split_regression.gd) 补充 `_check_cnc4_sale_split()`。
   - 递增版本号至 `1.00.15.04`（`project.godot`、`../docs/CHANGELOG.md`、`../README.md`）。

## 验证方法、证据与未验证范围

- **引擎与环境**：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头模式，独立 `%TEMP%` 隔离 `APPDATA` 存档。
- **已通过的无头实测**：
  1. `res://tests/cnc4_sale_regression.tscn`：`CNC4_SALE_REGRESSION checks=420 failed=0`，退出码 `0`，**0 ERROR / 0 WARNING**。逐项验证全部 13 座 C&C4 建筑在 RA2 地图与 RA3 3D 舞台双路径下的出售动画生成、单次精确退款、模型所有权交接、`ground_clip_y = -0.5`、护盾/灯光隐藏、`BUILD.` 施工层切换（地堡/隧道/天袭火炮）、骨骼真实倒放位移、采矿站根骨下沉、暂停冻结、半途展开出售无缝接续、战争迷雾显隐（2D 停用 `SubViewport` / 3D 隐藏代理）及自然销毁清理。
  2. `res://tests/map_render_split_regression.tscn`：`MAP_RENDER_SPLIT checks=205 failed=0`，退出码 `0`，**0 ERROR / 0 WARNING**（含新增 C&C4 出售双地图分流断言）。
  3. `res://tests/cnc4_gdi_skirmish_regression.tscn`：`CNC4_GDI_DONE errors=0`，退出码 `0`。
- **待验证范围**：
  - 有头 GPU 实机画面目检（RA2 等距地图与 RA3 3D 舞台下各 C&C4 防御塔、地堡/隧道/天袭火炮及采矿站收地裁切观感）尚未执行（遵从规则，未在无用户许可下打开有头窗口）。
