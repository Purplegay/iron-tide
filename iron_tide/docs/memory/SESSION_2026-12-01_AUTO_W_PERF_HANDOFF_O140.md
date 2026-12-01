# 开启 Auto W 主干性能优化交接快照（O140 后）

- **交接时间**：2026-12-01
- **当前最新冻结节点**：`O140`（第二十五批 `O135–O140` 全部 6 项通过满编 ABBA 0 差异验证并已双向同步至隔离源码与生产仓库，17 套官方无头回归 `70,851/70,851` 全绿，`PROD_LOAD_ISO_EXIT=0 ERR_COUNT=0`）
- **历史低载最佳参考（O134）**：`otherCPU 16.7%–16.9%` 下 Release 无头 1.5× `26.21 FPS`（P95 `67.70 ms`，`448` 步）、1.0× `36.38 FPS`（P95 `55.95 ms`，`449` 步）；本轮 O140 三场压测恰逢宿主机高背景负载（原生 `26.9%`、Release `42.3%–49.3%`），原生 1.5× 目标函数族总自耗逆风实降 **`3.4480 → 2.4288 ms/f`（−29.6%；等 CPU 归一化 −39.2%）**，其中 `Ra2Sfx._cached_stream` 从 `1.1892 → 0.1782 ms/f`（−85.0%）、`YrVehicleDebris._draw` 从 `0.4398 → 0.0481 ms/f`（−89.1%）。

## 关键环境与路径

- 隔离源码：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source\`
- 隔离测试工程：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj\`（`scripts` 为 `source\scripts` Junction；已确认 `TMP_REMAINING=0`）
- 生产仓库：`c:\Users\admin\IronTide\iron_tide\`（版本 `v0.36`，勿升版）
- 最新 O140 压测产物：
  - 原生 1.5×：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\auto-w-after-o140-native-1.5x`
  - Release 1.5×：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\auto-w-after-o140-rel-1.5x`
  - Release 1.0×：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\auto-w-after-o140-rel-1.0x`
- 满编基准存档：`c:\Users\admin\IronTide\.validation\yuri4-two-speed-20261130-114119\prepare\end.itsave`
- 冻结 Meta：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\native-clean-1.5x\profile\CodexIronTideValidation\3v3\iron_tide_meta.json`

## 下一批（第二十六批 `O141–O146`）高收益优先候选清单

1. **O141（头号无损白捡大矿：`battle_call_counters.gd` 全工程热路径门控）**：
   - O140 原生采样实证：`battle_call_counters.gd::enter`（`2,611/f`，`1.234 ms/f`）+ `iterations`（`740/f`，`0.195 ms/f`）在正常游玩（`owner == 0`）下白白消耗 **~1.43 ms/f**！
   - 覆盖 `unit.gd`（12 处）、`building.gd`、`battle.gd`、`fog_of_war.gd`、`projectile.gd`、`ra2_fx.gd`、`local_traffic.gd`、`auto_w.gd`、`repair_dock.gd`、`open_topped.gd`、`unit_logistics.gd`、`hud.gd`、`minimap.gd`，统一用 `const _COUNTERS` + `if _COUNTERS.owner != 0:` 门控，零行为变化。
2. **O142（`Unit._slide_across_bridge_layers` `0.759 ms/f` & `Unit._traffic_collision_exceptions` `0.480 ms/f`）**：
   - 无立交桥 / 非高桥区域快速早退、减少 `near_deck` 重复空间判定与碰撞例外差量维护。
3. **O143（`UnitSelectionOutline.capture` `0.590 ms/f`, `156.9/f` & `ShpDetail.draw` `0.469 ms/f`, `184.1/f`）**：
   - 减少每帧未变化精灵描边的重复参数构建与 shader 传参。
4. **O144（`Battle.actor_visible_to` `1.319 ms/f`, `555.2/f` & `Battle.actor_alive` `0.519 ms/f`, `1,252.4/f`）**：
   - 追查剩余 1,252/f `actor_alive` 调用来源（外层强类型内联）及 `actor_visible_to` 同帧/同格快路。
5. **O145（`FogOfWar` 体系 `rebuild`/`_publish_combat_sight`/`HeldSightLeases.expire`/`_apply_live_masks` 合计 ~3.5 ms/f）**：
   - 探索零回归的结构级减负（注意避开已判退的 O102a/O102b/O121a/O121b 禁区）。
6. **O146（`Unit._physics_process` `3.99 ms/f` & `Unit._sync_special_flags` `0.784 ms/f`）**：
   - 继续剥离常规 AI 单位每物理步无谓分支与 `special` 键集未变动时的同步频次。

## 已判退禁区（严禁重做）
- `z_index != new_z`（O67 `+1.0%`）
- `MiniMap._draw` 标量展开（O116 `+4.79%`）
- `Unit._refresh_target` 循环体拆标量（O117 `+2.57%`）
- `SightBatch.rasterize` 字典改 4 元 untyped Array（O121a `+31.37%`）
- `FogOfWar._apply_live_masks` 复用 `Image.set_data`（O121b `+0.47%`）
- `Battle._draw_hp_overlay` 用 `if radius <= 32.0` 分支替代 `maxf(...) * zoom`（O133-cull_loop `+13.01%`）
