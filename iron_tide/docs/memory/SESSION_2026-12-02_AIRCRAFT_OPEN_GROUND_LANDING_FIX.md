# 2026-12-02 机场战机野外落地与战役返航修复记录

## 现象与存档3 根因查证

玩家提供苏军第 02 关《似曾相识》（`yr_deja_vu`）截图与手动存档 3（`%APPDATA%\Godot\app_userdata\Iron Tide RTS\battles\slot3.itsave`），画面右下角雪地马路上停着一架敌方盟军入侵者战机（`ORCA`）。

只读解码 `slot3.itsave` 查实：
- 场上共有 2 架敌方 `ORCA`（`U#294`、`U#295`，`BadGuy1 House`，来源为 `sov02_script.json` 的 `BG1 Early Attk Air TF = 2,ORCA`），均停在 `(6975.658, 7863.748)`：
  - `air_state = "flying"`，`air_lift = 0.0`，`ammo = 1/1`，`home = null`，`dock_slot = -1`
  - `has_move_order = false`，`attack_ordered = false`，`attack_target = null`
- 同阵营有一座完好的空指部 `B#58`（`GAAIRC`，`hp = 600`，`BadGuy1 House`）。

查实由三处叠加机制缺陷导致：
1. **野外着陆范围过宽（`scripts/units/unit_flight.gd`）**：`setup()` 按字面读取 YR `rules.ini` 的 `Landable=yes` 设 `landable = true`，未区分原版 `AirportBound=yes`（`ORCA`/`BEAG` 只能降落机场停机坪）与 `Spawned=yes`（`HORNET`/`ASW` 只能降落母舰甲板），且 `data/yr_yuri.json` 的 `DISK` 源表未抄写 `BalloonHover=yes`。导致上述单位只要在 `air_state == "flying"` 下 `not has_move_order` 且无攻击目标，就被 `unit_logistics.gd:257-260` 强制压低 `air_lift` 至 `0.0` 直接降落在野外马路上（对玩家和 AI 均会触发）。
2. **战役 AI 机场战机被排除自动返航（`scripts/units/unit_logistics.gd`）**：`_ai_airfield_plane()` 写死了 `and world.skirmish`，导致战役中敌方 AI 机场战机在脚本移动/攻击结束后不会调用 `request_return()` 飞回空指部；同时 `tick_return()` 无可用机场分支仅在 `_ai_airfield_plane()` 为真时才调 `altitude(1.0, delta)`，未覆盖玩家与战役 AI。
3. **《似曾相识》脚本刷机与指令细节（`scripts/world/deja_vu_ai.gd`）**：`create_team` 刷出 `ORCA` 未关联同房空指部，`_order_hunt_player`/`_order_target_player_building` 仅设 `order_move(..., true)` 和 `attack_target` 而未设 `attack_ordered = true`。

## 实际修改入口

- `iron_tide/scripts/units/unit_flight.gd`：
  - `setup()` 中令 `balloon = GameData._ra2_flag(raw.get("balloonhover", false)) or unit.unit_id == "DISK"`（不改动 JSON 规则表，确保旧存档 `content_hash()` 100% 兼容）。
  - 令 `landable = GameData._ra2_flag(raw.get("landable", not balloon)) and not balloon and not airport_bound and not carrier_spawned`，仅保留夜鹰直升机 `SHAD` 等非绑定垂直起降单位的野外着陆能力；机场停机坪与母舰甲板降落仍由 `tick_return()` 直接控制，武装直升机 `SCHP` 仍由 `SiegeChopper.tick()` 独立控制。
- `iron_tide/scripts/units/unit_logistics.gd`：
  - 新增 `_campaign_ai_airfield_plane()`，在 `tick()` 中当战役 AI 机场战机 `not unit.has_move_order and not valid_target(unit.attack_target)` 时自动调用 `request_return()`（不打断正在移动或交战中的战役脚本战机）。
  - 在 `tick_return()` 无有效 `home` 分支中统一调用 `unit.flight.altitude(1.0, delta)`，确保无机场/机场满位或旧存档落地机都会拉升并保持空中巡航高度，战役 AI 战机同样可围绕 `_waiting_airfield` 盘旋等待。
- `iron_tide/scripts/world/deja_vu_ai.gd`：
  - `create_team` 刷出 `AirportBound` 战机且本房存在空指部时调用 `u.logistics.choose_home(fac)`。
  - `_order_target_player_building` 与 `_order_hunt_player` 对有明确目标的 `AirportBound` 战机补齐 `unit.attack_ordered = true`。
- `iron_tide/tests/flight_motion_regression.gd`、`iron_tide/tests/peregrine_command_regression.gd`：
  - 更新旧测试中“普通 `ORCA`/`BEAG` 飞到空地会落地”的错误断言，改为断言机场/舰载飞行器在开阔地面保持空中 `air_lift > 0.95`、`not can_land()`。

## 验证范围与结果（均在 Godot 4.7.2 无头 + 隔离用户目录执行）

- **玩家存档 3（`slot3.itsave`）只读拷贝读档实测**：`PREPARE_LOAD ok=true` 零报错加载；读档后原本趴在 `(6975.658, 7863.748)` 马路上的两架敌方 `ORCA` 立即认领敌方空指部 `slot=0 / slot=1`，在 tick 37 完成垂直拉升（`lift=1.0`）并于 tick 347 精准降落停靠于空指部停机坪（`state=parked, dist_to_pad=0.0`）。
- **飞行器着陆与返航全矩阵无头验证（14 / 14 PASS）**：验证 `ORCA`/`BEAG`/`HORNET`/`ASW`/`DISK` 在平地待机均保持 `lift=1.0`；`SHAD` 仍正常平地降落；`ORCA`/`BEAG` 正常返航停机坪；失机场且低空时自动拉升回 `lift>0.95`；战役 AI `ORCA` 移动中不被打断、到空点后自动返航停靠空指部。
- **官方空军与关卡无头回归**：
  - `tests/logistics_regression.tscn`：**206 / 206**（0 失败）
  - `tests/airport_loss_regression.tscn`：**28 / 28**（0 失败）
  - `tests/airfield_order_regression.tscn`：**50 / 50**（0 失败）
  - `tests/aircraft_ammo_regression.tscn`：**94 / 94**（0 失败）
  - `tests/deja_vu.tscn -- --ai-matrix --campaign-test-no-autosave`：**7 / 7**（81 / 81 规则全通，0 失败）
  - `tests/peregrine_command_regression.tscn`：`aircraft_movement` 全部断言通过（168 / 169 通过；唯一失败 `expedition deploys actual high-rank magazine and command abilities` 为无关的远征既有项）。
- **未验证范围**：`tests/flight_motion_regression.tscn` 与 `tests/airport_docking_regression.tscn` 含无条件 `await RenderingServer.frame_post_draw`，无头模式下会等待渲染帧（已触发 180s 超时保护中止），未弹出有头窗口；实机有头画面中两架敌机从存档 3 升空返航的视觉观感待玩家有头试玩确认。
