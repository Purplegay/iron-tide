# 开启 Auto W 主干性能优化交接快照（断点：第二十批 O111 完成，待开第二十一批 O112+）

> 日期：2026-12-01  
> 任务口径：尤复速度 4 基准节奏，开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`）主干热点滚动性能优化  
> 最终验收目标：同档全画质 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms，主压力档）**；保留 15 Hz 物理目标、每渲染帧最多 1 物理步与插值，不降画质/不降频/不缩规模。

---

## 1. 当前精确状态与代码同步位置

- **已完成至第二十批（O17–O111 + AW1–AW3）**：所有达标候选均已同步合入**隔离源码**（`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source\`）与**生产仓库**（`c:\Users\admin\IronTide\iron_tide\`），无任何半成品改动或残留临时脚本。
  - 第十八批（O93 + O95–O98）：[SESSION_2026-12-01_PERF_BATCH_O93_O98.md](SESSION_2026-12-01_PERF_BATCH_O93_O98.md)
  - 第十九批（O99–O104-clean）：[SESSION_2026-12-01_PERF_BATCH_O99_O104.md](SESSION_2026-12-01_PERF_BATCH_O99_O104.md)
  - 第二十批（O105–O111）：[SESSION_2026-12-01_PERF_BATCH_O105_O111.md](SESSION_2026-12-01_PERF_BATCH_O105_O111.md)
  - 总索引已更新：[PERFORMANCE.md](PERFORMANCE.md)
- **并行会话边界（严禁触碰）**：生产仓库存在外部会话并行改动（`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*` 等），严禁触碰；合入生产共享文件（`unit.gd`/`building.gd`/`battle.gd`/`fog_of_war.gd`/`allied_abilities.gd`/`game_data.gd` 等）前必先 `read_file` 核对精确上下文并完整保留生产独有逻辑（如生产版 `allied_abilities.gd` `expedition_mission_unit` 心控拦截、`unit.gd` `EXP1_UNITS`/`known_world`/`draw_readout(..., shield.protected)`、`building.gd` `draw_readout(..., shield.protected)`、`battle.gd` `production_exit_stage == "ramp"` 及三厂屋顶排序）。
- **清洁度确认**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj\` 下无 `_tmp_*` 遗留脚本；8 套官方无头回归全绿（`reg-o111`，共 `4,022/4,022` 断言 0 失败）；生产仓库带 Autoload 无头加载 `res://scenes/battle.tscn` `EXIT=0`。

---

## 2. 核心实测进度（开启 Auto W，6 房湖岛满编 343 活单位 / 300 活建筑 / 5 AI）

### 2.1 Release 无头 Frame-Only 双档轨迹（0 报错，`auto_w_disabled=false`）
| 版本 | 1.5× FPS / P50 / P95 / 慢帧(>33.33ms) / 物理步 / `otherCPU` | 1.0× FPS / P50 / P95 / 慢帧(>16.67ms) / 物理步 / `otherCPU` |
| --- | --- | --- |
| O88 *(低载参考)* | `21.13` / `50.36` / `78.54` / `72.6%` / `444 步` / `18.2%` | `26.28` / `41.67` / `67.37` / `77.7%` / `447 步` / `18.2%` |
| O92-clean *(低载参考)* | `20.23` / `52.49` / `82.41` / `76.0%` / `447 步` / `19.9%` | `26.13` / `42.06` / `66.13` / `79.5%` / `448 步` / `20.1%` |
| O98 *(高载窗口)* | `13.19` / `72.54` / `122.57` / `95.2%` / `375 步` / `44.6%` | `14.80` / `65.94` / `98.97` / `99.5%` / `426 步` / `42.6%` |
| O104-clean *(高载窗口)* | `14.26` / `68.51` / `108.64` / `94.2%` / `400 步` / `39.0%` | `18.04` / `57.28` / `85.06` / `94.1%` / `443 步` / `40.0%` |
| **O111** *(更高载窗口)* | **`14.28`** / **`61.16`** / `131.66` / **`85.6%`** / `362 步` / `43.7%` | **`18.37`** / **`55.16`** / `97.82` / **`91.1%`** / `427 步` / `44.1%` |

> **口径提醒**：绝不跨 `otherCPU` 档位拿绝对 FPS 硬比；`O111` 在比 `O104-clean` 更高负载（`otherCPU +4.1～+4.7pp`、`1.0×` 测量窗 `+8.0pp`）下，1.5× 与 1.0× 均实现 FPS/均帧/P50/慢帧率四项逆风改善，且原生重采样确证 `UnitMotionPose.capture` 调用 −99.8%、`unit_blocks_land_targeting` −99.6%、`Unit.ignores_warhead` −95.1%、`FogOfWar.is_visible_at` −67.2%、`BattleRequest.friendly` −45.4%、`Building.hp_bar_rect` −20.8%、`Unit._sync_special_flags` 调用 −0.5%（零成本转移）。**尚未做干净宿主全画质有头双档（1× 60 FPS / 1.5× 30 FPS）正式验收（进入有头验收前须先征求用户同意）。**

---

## 3. 第二十批新增判退清单（严禁原样重做）

除既有判退清单（O2–O102b）外，本批新增判退：
- **O106-sk / O106-aa**：`Unit._physics_process` 外层重复判定跳过 `_tick_skills`（因 52.1% 单位有 Q 技能未跳过致双倍判断反慢 `+20.8%`）与 `AlliedAbilities.tick_actor` 门控提前调 `get_instance_id()`（反慢 `+27.6%`）。
- **O108**：`UnitSelectionOutline` 帧级宽度缓存与静态字段拆分（对称 4-call ABBA：v1 `+3.1%`、v2 `+1.3%`，无净收益）。
- **O109-depth-sf**：`Battle._update_depth_order` 加 `s_sync`/`_special_keys_snap.size()` 校验反慢 `+1.8%`。

---

## 4. 下一会话（第二十一批 O112+）优先切入点

按 `auto-w-after-o111-native-1.5x` 剩余大头排序：
1. **`Unit._refresh_target`（`4.145 inc / 0.689 self`）+ `Unit._weapon_domain_valid`（`1.812 inc`）+ `Battle.actor_visible_to`（`1.821 inc / 1.351 self`）**：
   - 在 `Unit._refresh_target` 的 `share_weapon` 循环内对共享武器预解析一次 `wh_sf` / `blocks_ground` / `can_hit_air` / `damage < 0`，减少循环内重复查询；
   - 核查 `Battle.actor_visible_to` 剩余 471.8/f 调用来源分布（哪些来自 `HouseAI` / `SkirmishTactics` / `_draw_hp_overlay` / `_weapon_domain_valid` / `MiniMap`），按来源做外层调用削减（例如在已知友军/已有 `ally_cells` 的调用方外层短路，继续砍 `actor_visible_to` 与 `Battle.actor_alive` 1,419/f！）。
2. **`Battle._draw_hp_overlay`（`4.737 inc / 1.577 self`）**：
   - 剖析子调用大头（`UnitStatus.draw_world`、`Unit.draw_hp_bar`、`Building.draw_hp_bar`、`AttackCooldownIndicator`、`VeterancyIndicator`、`HpBar.draw_bar`），核查离屏/满血无护盾实体在 `Battle._draw_hp_overlay` 中能否进一步外层早退（跳过 `Iso.dir(presentation_position())` 与无状态 `UnitStatus.draw_world` 调用！）。
3. **`Unit._draw_ra2_sprite_uncached`（`3.096 inc / 0.503 self`）+ `ShpDetail.draw`（`1.907 inc / 0.609 self`）**：
   - 核查 `Unit._draw_ra2_sprite_uncached` 中 `_seq`/`rects`/`facings` 重复字典查询与 `ShpDetail.draw`（186.2/f）的 `META_TEX` 查询，能否在 `Unit` / `Building` 上缓存 `detail_refs` 字典引用避免每帧 370+ 次 C++ `has_meta`/`get_meta`。
4. **`Unit._physics_process`（`4.554 self`）+ `LocalTraffic`（`2.4+ inc`）**：
   - 剖析 `Unit._physics_process` 顶部和尾部对 343 活单位每步的标量/字典检查（如 `VehicleTracks.sample`、`has_meta(_VET_PROMOTION_META)`/`has_meta(_HEAL_PULSE_META)` 改由 `Unit` 布尔字段追踪，消灭 690 次/帧 C++ `has_meta()`！）。
5. **`AiUnitDispatch._begin`（`0.883 inc / 0.621 self`）+ `MiniMap._draw`（`1.234 inc / 0.691 self`）**：
   - 核查 `AiUnitDispatch._begin` 队列遍历中的动态属性访问与 `BattleRequest.is_ai_house` 重复检查；核查 `MiniMap._draw` 中单位/建筑点批量绘制与颜色缓存。
