# 会话记录：单机 SLG《铁潮：战区指挥》固定建造出生点与手动设定（2026-12-02）

## 现象与原因查实

- 玩家反馈：「slg 建造出生点应该设定，而不是跟随部队」。
- 根因定位：
  - [scripts/warzone/grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd) 中 `_deploy_completed_relay_unit()`（范围直造完工投放）与 `hot_resume()`（大世界空降 MCV / 调入增援注入）均调用 `_primary_origin("ally")`。
  - 原 `_primary_origin("ally")` 在非老家战区（本地无己方建筑）时，优先取场上第 1 个存活我方单位的实时坐标 `u.global_position`，导致前线部队冲到哪，范围直造的新单位就跟着刷在冲锋部队脸上。

## 实际修改入口

1. [scripts/warzone/grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)
   - **固定建造出生点 `relay_spawn_origin()`**：优先返回玩家手动设定的 `_custom_spawn_pos`，否则返回战区入场前从原版地图采得的固定登陆锚点 `_spawn_anchor`（绝不再读取移动中的 `world.units` 坐标）。范围直造完工投放 `_deploy_completed_relay_unit()`、空降 MCV、冷读与热驻留待注入增援部队全部统一改走 `relay_spawn_origin()`；无建筑初始镜头聚焦拆分至 `_initial_ally_focus_pos()`。
   - **手动设定出生点与安全校验**：
     - 在「范围直造」条新增紧凑按钮 `GrandRelaySpawnBtn`（`设出生点` / `已设出生点` / `点地设点...`）：**左键**进入/退出选点模式，左键点击战场已探明安全陆地即可设定出生点（消费输入不误操作部队），**右键/Esc** 取消选点；**右键点击按钮**一键拉镜并闪烁雷达定位当前出生点。
     - `validate_relay_spawn_pos()` 校验：必须在地图可通行陆地边界内（`[90, map_size - 90]`，非水域/非寻路障碍）、已探索区域（禁止设在战争黑幕中）且距任意存活敌方建筑或单位 `≥ 240 px`（禁止贴敌脸偷刷）。
     - 顺手修复 `_rebuild_relay_bar()` 重建时未先 `remove_child(ch)` 导致同帧按钮被 Godot 自动改名的问题。
   - **地面全息信标可视化 `SpawnBeacon`**：挂在 `world` 下的 `GrandRelaySpawnBeacon`（`z_index = 45`），使用 `Iso.ground_circle` 与 `Iso.eff_angle()` 在出生点地面绘制呼吸双圆环、十字准心、直立信标杆与正向水平标牌（默认青色「建造出生点」/ 自定义金色「已设出生点」）；选点模式下实时在鼠标处绘出绿/红合法性预览圈与原因标签。
   - **热驻留与快照持久化**：`capture_snapshot()` 导出 `"relay_spawn_pos"` 与 `"spawn_anchor"`，`setup()` 与 `hot_resume()` 自动还原；弹窗打开、热挂起与退出战区时自动取消选点模式。
2. [scripts/warzone/grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)
   - `apply_sector_exit_snapshot()` 与 `sync_sector_live_snapshot()` 同步持久化 `sec["relay_spawn_pos"]` 与 `sec["spawn_anchor"]`（向后兼容旧存档）。
3. [tests/warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd)
   - 在非老家新战区 `s_0_5` 范围直造测试段中，新增断言验证：部队远移 `520 px` 后默认出生点零漂移（`0.0 px`）、贴敌建筑设点被拦截、安全陆地手动设定出生点成功、完工灰熊精准落于设定出生点旁（实测 `58 px`）且远离前线移动部队（实测 `636 px`）、按钮与地面信标就位且退出后持久保存误差 `0.0 px`。

## 验证范围

- **无头回归实测**：Godot 4.7.2 无头模式 + 独立隔离 `APPDATA`（`C:\Users\admin\IronTide\tmp_test_appdata\warzone_spawn_point_check4`），运行 `res://tests/warzone_grand_world_regression.tscn`：
  - 结果：**103 / 103 全绿（0 FAIL，0 SCRIPT ERROR）**。
- **待确认范围**：有头实机下地面全息信标的亮度/字号、选点模式鼠标跟随预览圈手感及窄屏范围直造条按钮宽度待试玩确认。
