# 性能：尤复速度 4，全画质 1× 60 FPS／1.5× 30 FPS

> 注：2026-11-30 已按用户反馈将默认 1× 从尤复速度 3 档（20 规则刻/秒）切回尤复速度 4 档（30 规则刻/秒，见 [交接记录](SESSION_2026-11-30_YURI_SPEED_4_RESTORE.md)）。以下部分 v0.35/v0.36 样本测于尤复速度 3 档时期，后续全画质双档基线需按速度 4 重测。

[开启 Auto W 主干优化第二十六批（O141–O146，6 项合入 / 0 项判退）](SESSION_2026-12-01_PERF_BATCH_O141_O146.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下直攻全仓大热点，完成 O141 全工程 28 脚本（零 leftover）`battle_call_counters.gd` `owner != 0` 门控（开启采样冒烟 `69` 点 `8,162` 调用完整保留，正常与 `--frame-only` 零开销跳过 ~3,338 次/f，ABBA −54.80%）、O142 `FogOfWar` `VacatedScratch` + `_empty_bytes` 原地写入消除 `_hold_vacated_scouts` 每移动单位 50KB `PackedByteArray`/`PackedInt32Array` CoW 深拷贝（622 侦察单位 ABBA −3.75%，0 差异）、O143 `Unit._physics_process` 大热点减负（`AlliedAbilities.tick_actor`/`AutoW.tick` 返回变更标记按需调 `_sync_special_flags`，`VeterancyIndicator`/`HealingIndicator` 静态 `_active_ids` 取代每帧 2 次 `has_meta`，6 项 finish FX setter 维护 `_has_finish_fx`，8 个稀有单位预判 `_has_special_uid_tick`，`_ready()` 缓存 `_cached_instance_id` 并复用 `phys_frame`/`self_id`，341 单位 ABBA −56.52%，0 差异）、O144 `Battle.actor_visible_to` 与 `FogOfWar._publish_combat_sight` 成长单位可见性解放（查实满编几乎全员含 `progression_v1` 误触发 `check_dive_cloak`，新增 `AlliedAbilities._dive_cloak_ids` 仅追踪黑鹰 `dive_cloak` + 复用强类型 `u: Unit` + 动态 `vis_mask`，345×6 核对 + 合成 `dive_cloak` 0 差异，1,035 敌对对 ABBA **−77.75%**）、O145 `UnitSelectionOutline.capture` `last_dest` 稳态早退（ABBA −35.02%，0 差异）+ `Unit._traffic_collision_exceptions` 外提标量距离平方与内联敌我判定（345 单位 538 例外 ABBA −28.49%，0 差异；生产保留 `known_world = null`）、O146 `Battle._update_depth_order` 单次 `SF_DEPTH` 门控/拆分非空军快路/条件清零 `occluded_by_bridge`（345 单位 ABBA −11.59%，0 差异；不加已判退 `z_index != z`；生产保留 `production_exit_stage == "ramp"`/`overpass == null`/`_war_factories`）+ `Battle._draw_hp_overlay` 外提 `HealingIndicator._active_ids` 门控（ABBA −90.18%，0 差异）。16 套官方无头回归共 `70,357/70,357` 全绿（0 失败，零新增脚本报错）；生产仓库已双向同步（因并行会话正编辑 `scripts/warzone/` 与 `allied_retail_script.gd`，生产整场景加载待并行会话收尾后复验，日志确认本批同步文件 0 报错）。30s 开启 Auto W 原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；虽宿主机 `otherCPU(meas)` 从 `26.9%` 进一步升至 `34.9%` 使未改参考 Top6 偏慢 `+1.13%`）仍逆势录得整帧提速 **`10.80 → 11.30 FPS`**（P95 **`137.88 → 131.24 ms`**、P99 **`183.63 → 155.93 ms`**、物理步 `320 → 338` / 模拟 `64.00s → 67.67s`）、全脚本总自耗直降 **`115.934 → 104.855 ms/f`（−9.56%，单帧省 `11.08 ms/f`）**、玩法自耗 **`61.662 → 59.452 ms/f`（−3.58%，等 CPU −4.66%）**：`Unit._physics_process` 含子 **`37.955 → 36.391 ms/f`（−1.564 ms/f / −4.12%）**、`Unit._sync_special_flags` 调用 **`477.1 → 421.4/f`（−11.7%）**、`Battle.actor_visible_to` 调用 **`555.2 → 501.9/f`（−9.6%）** / 含子 **−13.0%**、`FogOfWar._publish_combat_sight` 含子 **−10.4%**、`Unit._ordinary_weapon_visibility` 含子 **−45.0%**、`Battle._update_depth_order` 自耗 **−7.6%**、`Unit._traffic_collision_exceptions` 含子 **−6.91%**（`friendly_unit_pair` 含子 **−50.3%**）、`FogOfWar._hold_vacated_scouts` 含子 **−3.26%**、`UnitSelectionOutline.capture` 单次 **−5.8%**、`Battle._draw_hp_overlay` 自耗 **−2.9%**，零成本转移。Release 无头 Frame-Only 双档恰逢重度抢核窗（1.5× `otherCPU 58.9%/59.9%` 录得 `12.40 FPS` / P95 `167.53 ms` / `350` 步；1.0× `otherCPU 40.4%` 录得 `19.93 FPS` / P95 `86.99 ms` / `431` 步，均 0 报错，严禁与 O134 低载窗跨载硬比）；交接见 [O146 交接快照](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O146.md)，干净低载同档 A/B 与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续收口后执行。

[开启 Auto W 主干优化第二十五批（O135–O140，6 项合入 / 0 项判退）](SESSION_2026-12-01_PERF_BATCH_O135_O140.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O135 `YrVehicleDebris` 预解析 `_meta_cache`/`_gravity_accel` + 空 `states` 早退免子步与每帧重绘 + `advance` 原地索引零 `duplicate()` + `_draw` 外提 `draw_set_transform`（40 残骸 ABBA −21.01%，0 差异）、O136 `Unit._process_harvester` 去每帧 4 处临时数组分配与 `_pick_reachable_ore` 第一遍零分配选优（37 矿车×1,006 矿格 ABBA −16.62%，0 差异）、O137 `BattleNeighborhood` 顶层 `_COUNTERS.owner != 0` 门控 + 全查询标量 `floori(... * INV_CELL)` + `traffic_region` 原地写 `stamp` 去 5 键字典 `merge` + `traffic_contact_buckets` 全标量化 + 修复 L96 `relocate_team` `String == int` 类型警告（345 单位 5 接口 ABBA −19.92%，0 差异）、O138 `YrMovement.factor_at` 16 元 `Array[float]` 静态表合并 `land_at`/`terrain_factor` + `Unit._tick_path_stuck` `_COUNTERS` 门控与内联路点（345 单位 ABBA `terrain` −10.87%、`stuck` −46.30%，0 差异）、O139 `Battle.owned_building_ids` `_COUNTERS` 门控/内联活体/强类型 `building_id`（ABBA −54.95%）+ `AiBaseAccess.sellable` 静态 `_unsellable_cache` 与内联活体（ABBA −18.39%）+ `SkirmishTactics` 顶层常量/`air_defense_order` 敌对桶/`additional_factory` 去全图闭包（ABBA −3.01%，全 0 差异；生产保留城墙排除与尤里/`SMIN`）、O140 `Ra2Sfx` 扩容 `CACHE_ENTRIES=1024`（严守 16 MB 上限）与未近水位命中直返免删插 + `_spec_cache` 合并 4 次 `GameData` 查表 + `_pool_unit_voice` 平行布尔数组免 `set_meta/get_meta` + `_take_player_index` 去取模（60 音效热路径 ABBA −60.96%，0 差异；生产保留 `campaign_voice_active`）。17 套有效官方无头回归共 `70,851/70,851` 全绿（含 `garrison_indicator` 44/44 彻底清零 L96 报错、`yr_movement` 284/284、`building_membership` 1,202/1,202、`passage_index` 65,732/65,732 等，0 失败，新增 0 错误），隔离 `APPDATA` 生产仓库带 Autoload 加载 `scenes/battle.tscn` `EXIT=0`（0 错误）。30s 开启 Auto W 原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；窗口宿主机 `otherCPU(meas)` 升至 `26.9%` 使 5 个未改动基准函数被动拉长 `+15.8%`）仍确证目标函数族总自耗逆风实降 **`3.4480 → 2.4288 ms/f`（−29.6%；等 CPU 归一化 −39.2%）**：`Ra2Sfx._cached_stream` 自耗 **`1.1892 → 0.1782 ms/f`（−85.0%，从 Top 3 热点蒸发）**、`_play_sound` 含子 −66.3%、`unit_voice_active` 含子 −84.8%、`YrVehicleDebris._draw` 含子 −83.2%、`Battle.owned_building_ids` 含子 −30.1%、`SkirmishTactics.committed` 含子 −11.1%、`Unit._pick_reachable_ore` 自耗 −10.9%、`Unit._tick_path_stuck` 与 `AiBaseAccess.sellable` 逆风含子均原生下降（等 CPU 归一化 −15.4%/−15.5%），零成本转移；并定位下轮头号白捡金矿 `battle_call_counters.gd` 全工程无门控调用（~3,350/f，~1.43 ms/f）。Release 无头 Frame-Only 双档恰逢高背景负载窗（`otherCPU 42.3%–49.3%`，严禁与 O134 低载窗跨载硬比）录得 1.5× `15.06 FPS`（P50 `64.68 ms`、P95 `108.52 ms`、`414` 步 / 模拟 `82.75s`）、1.0× `20.38 FPS`（P50 `51.83 ms`、P95 `84.64 ms`、`437` 步 / 模拟 `58.32s`），均 0 报错；交接见 [O140 交接快照](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O140.md)，干净低载 A/B 与有头全画质验收待后续收口后执行。

[开启 Auto W 主干优化第二十四批（O129–O134，6 项合入 / 1 项子分支判退）](SESSION_2026-12-01_PERF_BATCH_O129_O134.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O129 `BuildRangePreview` 阵营建筑桶筛选 + 标准数据静态规则缓存（300 建筑×6 阵营 ABBA −74.48%，集合 0 差异）、O130 `SupportSystems` 情报建筑缓存 `Battle._intel_buildings` + 零分配共享充能常量表（300 建筑 ABBA −99.87%，0 差异；生产保留 `"PsychicReveal"`）、O131 `OpenTopped` 全热路径 + `Unit._is_omni_crusher` 静态门控跳过 ~98% 载具 `crush_contact` 与 `tick` 位掩码/冻结空表门控（345 单位 ABBA −39.26%，0 差异）、O132 `CivilianOrders` 顶层常量/规则缓存 + `tick_building` 零闭包零分配检查 + `tick` 敌对空间网格 `nearby_opponents` 与 `distance_squared` 剪枝（ABBA −82.33%，0 差异；生产保留 `bunkerable`/`_sync_garrison_room`/`bio_reactor`）、O133 `Battle._draw_hp_overlay` 常量化与外提 `now_ms` + `Unit`/`Building.draw_hp_bar` 无护盾满血早退（ABBA −18.13%）+ `UnitStatus.world_icons` 零状态快路（ABBA −12.64%，全 0 差异；顺手修复 `Unit._tick_skills` `bonuses.get` 安全查表；`O133-cull_loop` 半径分支 +13.01% 严格判退还原；生产保留 `draw_world` 仅显超时空倒计时与 `draw_readout` 签名）、O134 `VehiclePassages.clear` 零 `Rect2`/零空数组/单格直扫 + 多格 `_visit_marks` 原地代号去重与边 AABB 拒绝 + `PathService` 常量化与 `floori`（450 实机探测线段 ABBA −38.76%，0 差异；生产保留斜坡崖壁步进）。16 套官方无头回归共 `72,706/72,706` 全绿（8 套核心 4,304 + 8 套专项 68,402，含 `passage_index` 65,732，0 失败），隔离 `APPDATA` 生产仓库带 Autoload 加载 `scenes/battle.tscn` `EXIT=0`（0 错误）。30s 开启 Auto W 原生 1.5× 重采样（0 报错，`auto_w_disabled=false`，`otherCPU(meas)=15.5%`）确证玩法自耗 `gp_self` 降至 **`56.101 ms/f`**（较同档 O122 `68.903 ms/f` 两批累计直砍 **−12.80 ms/f / −18.6%**）：`BuildRangePreview.usable_source` 调用 −100.0%（`placement_zones` 单次 −76.5%）、`SupportSystems.satellite`/`gap_radius` 调用 −100.0%（`apply_intelligence` 单次 −99.5%）、`OpenTopped.crush_contact` 调用 −98.1%（含子 −95.3%、`command_range` 单次 −35.5%、`tick` 单次 −28.7%）、`CivilianOrders.visible_enemy` 调用 −100.0%（`tick` 单次 −61.4%、`tick_building` 单次 −45.0%）、`VehiclePassages.clear` 自耗 −82.9%（单次 −31.6%、`route` 单次 −33.0%）、`PathService.line_walkable` 单次 −23.1%、`Battle._draw_hp_overlay` 含子 −17.4%、`Battle.actor_alive` 调用再降 −15.1%，`Unit._sync_special_flags` 调用 +0.5% / 单次 −15.1% 零成本转移。Release 无头 Frame-Only 双档在低背景负载窗（`otherCPU 16.7%–16.9%`，与 O122 `14.5%–15.9%` 同档略逆风 +1.0～+2.2pp，不与 O128 高载窗跨载硬比）全面刷新开启 Auto W 全程历史新高：**1.5× 主压力档首破 26 FPS 至 `26.21 FPS`**（P50 `40.74 ms`、P95 首破 70 ms 至 **`67.70 ms`**、P99 `95.10 ms`、慢帧 `459/788 = 58.2%`、`448` 步 / 模拟 `89.63s`），**1.0× 档首破 36 FPS 至 `36.38 FPS`**（P50 暴降至 **`21.48 ms`**、P95 首破 60 ms 至 **`55.95 ms`**、P99 **`74.85 ms`**、慢帧 `627/1092 = 57.4%`、`449` 步 / 模拟 `60.06s`）；交接见 [O134 交接快照](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O134.md)，未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第二十三批（O123–O128，6 项合入 / 0 项判退）](SESSION_2026-12-01_PERF_BATCH_O123_O128.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O123 `BattleFramePacing._process` 转向扫描强类型 + 内联 `previous_hull`/`previous_turret` 跳过 ~92% 未转向单位（343 单位 ABBA −14.45%，0 差异）、O124 `AttackTargetOutlines.refresh` 原地代号 `_gen` + `_sweep_stale` 消除每 0.1s 273 键大字典重建与 `_sync_marks` 双遍查表 + 建筑 `attack_target == null` 前置（273 友军 ABBA −35.31%，0 差异）、O125 `Battle._update_power` 缓存有电建筑 `_power_buildings`（217/300 跳过 83 栋零电建筑）+ 满血短路 + `ally` `continue` + 单次 `grids.get`（ABBA −22.35%，0 差异；生产保留 `track_s07_wings`/`wing_grids`）、O126 `Unit._visual_lift` 位掩码 `_SF_VISUAL_LIFT`/`_is_missile_unit` 门控（340 单位 ABBA −58.22%）+ `UnitFlight.visual_lift` 预计算与同物理步标量缓存（53 架空军 ABBA −43.28%，全 0 差异）、O127 `VoxelRenderer.draw` 懒缓存炮塔阴影 `shadow_art` + 去 `["TTNK", "SREF"]` 临时数组 + 非隐身直返 `alpha=1.0` + 零桥偏免 `Iso.dir`（131 VXL 载具 ABBA −35.33%，0 差异；生产保留 `has_slope_pose()`）、O128 `Building._draw_ra2_anim` 预存 `layer._offset` + 复用预计算层表 + 非雪地 `est._art_cache` 懒缓存贴图字典（160 动画建筑 ABBA −20.66%，0 差异；生产保留 `skip_kind`/`canvas`/`target_canvas`）。16 套官方无头回归共 `6,719/6,719` 全绿（8 套核心 4,304 + 8 套专项 2,415，0 失败，0 脚本错误），隔离 `APPDATA` 生产仓库带 Autoload 加载 `scenes/battle.tscn` `EXIT=0`（0 错误）。30s 开启 Auto W 原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；虽宿主机 `otherCPU(meas)` 较 O122 升高 +9.7pp 至 `26.3%`，未改标尺 `FogOfWar.rebuild` 单次 −3.0%）仍录得玩法总自耗 `gp_self` `68.903 → 66.474 ms/f`（−2.43 ms/f，−3.5%）、帧均耗 `102.07 → 100.06 ms`、P95 `145.79 → 141.75 ms`、实际物理步 `294 → 300` 步，全部核心目标显著实降：`AttackTargetOutlines._sync_marks` 调用 −100.0%（含子 −100.0%）、`Building._structure_anim_art` 调用 −80.9%（含子 −78.0%）、`UnitMotionPose.turning` 调用 −72.1%（含子 −88.4%）、`Battle._update_power` 含子 −30.0%（自耗 −33.4%、单次 −31.4%）、`AttackTargetOutlines.refresh` 含子 −29.1%（单次 −20.6%）、`BattleFramePacing._process` 含子 −26.6%、`UnitFlight.visual_lift` 含子 −13.7%（单次 −14.0%）、`Unit._visual_lift` 含子 −12.1%（单次 −12.5%）、`CloakVisual.opacity` 调用 −5.3%（含子 −9.6%）、`Building._draw_ra2_anim` 含子 −6.2%（单次 −6.7%）、`VoxelRenderer.draw` 自耗 −2.9%（单次 −2.4%），`Unit._sync_special_flags` 单次 −5.9% 零成本转移。Release 无头 Frame-Only 双档实测（0 报错；因窗口内外部背景负载飙升至 `otherCPU(meas) 31.9%–34.2%`，较 O122 高出 +16.0～+19.7pp，严禁跨负载档硬比绝对 FPS）：1.5× `19.00 FPS`（P50 `55.44 ms`、P95 `86.56 ms`、P99 `133.00 ms`、慢帧 `446/571 = 78.1%`、`436` 步 / 模拟 `87.07s`）、1.0× `24.64 FPS`（P50 `44.57 ms`、P95 `69.94 ms`、P99 `89.89 ms`、慢帧 `597/740 = 80.7%`、物理步跑满 `450` 步 / 模拟 `60.07s`）；交接见 [O128 交接快照](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O128.md)，未做干净低负载同档 A/B 与全画质有头验收。

[开启 Auto W 主干优化第二十二批（O118–O122，5 项合入 / 2 项判退）](SESSION_2026-12-01_PERF_BATCH_O118_O122.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O118 `Building` 热路径优化（`setup`/`_ra2_anim` 预计算建筑静态标志、`_anim_layer_base_vis` 与共享层 `_kind_mode`/`_n`/`_spf`、`is_operational` 廉价标量与 `_frozen_candidates` 门控 ABBA −22.55%、`anim_key` `_animation_draw_needed`/`_layer_visible`/`_anim_frame_for`/`_dmg_index` 极速路径 ABBA −50.06%、`_process` `_recoil_elapsed >= 0.0` 外层门控与满血稳态 ABBA −5.08%，全 0 差异；生产保留 `YAGRND`/`disk_drain_left`/`_actor_power_low()`）、O119 `TankHero.tick_world` `_HERO_WATCH_MASK` 单遍过滤 + 大军 `neighborhood.nearby` 空间查询 + `Battle._reaper_turrets_list()`（345 单位 / 300 建筑 ABBA −48.46%，0 差异）、O120 `Unit._tick_skills` 强类型 `Ability` 跳过零冷却/非激活 `ab.tick` 与位掩码提前短路（ABBA −23.25%）+ `InfantryIdle.tick` 透传 `sf` 合并位掩码与高频条件前置（ABBA −25.49%）+ `AlliedAbilities.frozen` 外层 `_frozen_candidates` 门控（ABBA −21.39%，全 0 差异）、O121 `HeldSightLeases` 去 `get_or_add` 临时数组与过期循环单次 `source.get`（4,588 租约 ABBA −3.23%，0 差异；生产保留 `expired_out` 签名）+ `FogOfWar.rebuild` `foundations` 去 `get_or_add`、O122 `Battle._update_depth_order` `_SF_AIR_LIFT`/`_SF_TRAFFIC` 位掩码门控消除 ~1,020/f 字典查表 + 重工缓存（345 单位 ABBA −8.59%，0 差异；生产保留 `production_exit_stage == "ramp"`/`overpass == null`/三阵营重工）；O121a `SightBatch.rasterize` 字典改 untyped Array（+31.37%）与 O121b `_apply_live_masks` 复用 `Image.set_data`（+0.47%）均严格判退还原。14 套官方无头回归共 `6,505/6,505` 全绿（8 套核心 4,304 + 6 套本轮专项 2,201，0 失败），生产仓库带 Autoload 加载 `scenes/battle.tscn` `EXIT=0`。30s 开启 Auto W 原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；虽单核波动使未改标尺 `FogOfWar.rebuild` 单次偏慢 +8.5%，全部核心目标仍大幅实降）：`BuildingTurretArt.advance_recoil` 调用 −100.0%（含子 −100.0%）、`Ability.tick` 调用 −99.8%（含子 −99.3%）、`AlliedAbilities.frozen` 调用 −77.3%（含子 −70.6%）、`Building._anim_frame_for` 单次 −57.4%（含子 −57.3%）、`TankHero.tick_world` 含子 −42.2%、`Building._layer_visible` 调用 −35.3%（含子 −13.6%）、`Building._animation_draw_needed` 含子 −29.8%、`Building._dmg_index` 含子 −27.6%、`Building.is_operational` 单次 −10.9%（跑赢标尺 ~19.4pp）、`Unit._tick_skills` 含子 −1.1%（跑赢标尺 ~9.2pp），`Unit._sync_special_flags` 调用 −0.7% 零成本转移。Release 无头 Frame-Only 双档实测（0 报错，`otherCPU(meas) 14.5%–15.9%` 低于 O115 `23.3%`，不跨负载硬比）：1.5× 首破 23 FPS 至 `23.19 FPS`（P50 `45.20 ms`、P95 `77.73 ms`、P99 `93.55 ms`、慢帧 `470/696 = 67.5%`、物理步跑满 `450` 步 / 模拟 `90.05s`）、1.0× 达 `29.07 FPS`（P50 `35.82 ms`、P95 `67.55 ms`、P99 `92.07 ms`、慢帧 `601/873 = 68.8%`、`445` 步 / 模拟 `59.43s`）；交接见 [O122 交接快照](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O122.md)，未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第二十一批（O112–O115，4 项合入 / 3 项判退）](SESSION_2026-12-01_PERF_BATCH_O112_O115.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O112 2× 细节页与精灵渲染热路径优化（`ShpDetail.manifest` 预存 `page_file` + `draw` 透传 `known_detail` 与单次 `get_meta(..., false)` 哨兵查表 ABBA −10.48%、`RA2Art.begin_detail_draw` `StringName` 常量化 ABBA −2.45%、`sprite_grade` 字典缓存 + `span_anchor`/`visible_sprite_rect` 去临时堆分配 ABBA −14.00%、`Unit._draw_ra2_sprite_uncached` 静态常量表去 7 处临时 Array/`sp_has`/`_is_underwater_type`/`CloakVisual._active_ids` 短路并透传 `known_missile_pitch`，全 0 差异；生产保留 `has_slope_pose()`）、O113 `VehicleTracks.sample` 静止无余量早退 + `TRACKED_SET` + `StringName` 键 + `_battle_layers` 缓存（ABBA −50.91%）与 `_refresh_batches` 外提活体检查 + 内联 `fog.visible_cells`（ABBA −34.18%，全 0 差异；同步修复 `fog.height` → `fog.width`）、O114 `Unit.deploy_building_id` 静态缓存 + `SkirmishTactics.fighter` 强类型化与普通单武器免调 `_active_weapon`（ABBA −22.41%）+ `AiUnitDispatch._begin`/`pump`/`defer_job` 空队列早退、强类型、内联 `house_teams` 与去 `admitted.keys()`/`{}` 分配（ABBA −17.25%，0 差异）、O115 `LocalTraffic` `_query_watch: Array[Unit]` 强类型化（`_can_reuse_candidates` ABBA −17.71%、`_rebuild_candidates` −11.57%、`_exact_avoidance_contacts` −4.52%，0 差异）；`_congestion_blocker_ahead`（+17.45%）、O116 `MiniMap._draw`（+4.79%）与 O117 `Unit._refresh_target` 循环体拆标量（+2.57%）均严格判退还原。10 套官方无头回归共 `4,395/4,395` 全绿（8 套核心 4,304 + `ai_dispatch` 29 + `skirmish_tactics` 62，0 失败），生产仓库带 Autoload 加载 `scenes/battle.tscn` `EXIT=0`。30s 开启 Auto W 原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；窗口 `otherCPU(meas)=22.1%` 较 O111 `36.6%` 低 14.5pp，未改标尺 `FogOfWar.rebuild` 单次 −12.8%）确证全部目标显著超出标尺基线：`NavalContact.dive_fraction` 调用 −99.9%（含子 −99.8%）、`RA2Art.sprite_grade` 单次 −75.9%（含子 −77.6%）、`Unit.deploy_building_id` 单次 −55.8%（含子 −52.3%）、`VehicleTracks.sample` 单次 −54.6%（含子 −57.1%）、`VehicleTracks._refresh_batches` 单次 −30.8%、`BattleRequest.is_ai_house` 调用 −25.0%（含子 −25.5%）、`Unit._draw_ra2_sprite_uncached` 单次 −19.9%（含子 −26.1%）、`ShpDetail.draw` 单次 −17.0%（含子 −18.2%）、`SkirmishTactics.fighter` 单次 −16.4%、`AiUnitDispatch._begin` 单次 −16.3%、`LocalTraffic._can_reuse_candidates` 单次 −15.7%，`Unit._sync_special_flags` 调用 −0.1% 零成本转移。Release 无头 Frame-Only 双档实测（0 报错，`otherCPU(meas) 23.0%–23.4%`，不与 O111 高负载档跨载硬比）：1.5× `19.03 FPS`（P50 `55.70 ms`、P95 `78.34 ms`、P99 `102.04 ms`、慢帧 `456/572 = 79.7%`、`446` 步 / 模拟 `89.31s`）、1.0× `26.38 FPS`（P50 `41.92 ms`、P95 `67.31 ms`、P99 `87.81 ms`、慢帧 `614/792 = 77.5%`、`448` 步 / 模拟 `59.89s`）；未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第二十批（O105–O111，6 项合入 / 3 项子候选判退）](SESSION_2026-12-01_PERF_BATCH_O105_O111.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O105 武器选择→目标合法性→可见性全链路优化（`GameData` 规则原键缓存 + `warhead_special_flags`、`Unit` `_SF_CONCEAL`/静态标志缓存、`AlliedAbilities.valid_weapon_target` 位掩码门控、`Battle.actor_visible_to` 内联房队/迷雾格与 `dive_cloak` 后置；ABBA `actor_visible_to` −33.1%、`_weapon_domain_valid` −17.0%、`valid_weapon_target` −15.2%，全 0 差异）、O106 `Unit._physics_process` 内联 `motion_pose.capture`（ABBA −14.9%）+ `_tick_skills` `bonuses` 直查、O107 `Unit._slide_across_bridge_layers`/`_traffic_collision_exceptions`/`_move_water_safe`/`_domain_ok` `_SF_TRAFFIC` 与零数组分配快路（ABBA `_traffic_collision_exceptions` −8.1%、`_domain_ok` −30.4%，0 差异）、O109 `Building.hp_bar_rect` 按受损帧缓存（ABBA −33.8%，0 差异）+ `Battle._draw_hp_overlay` 标量投影与 `known_rect` 透传 + `_update_depth_order` 强类型、O110 `FogOfWar._publish_combat_sight` 黑雾内外双短路（ABBA 叠加再降 −5.3%，0 差异）、O111 `FogOfWar._unit_vision_radius` 静态标志与只读位掩码短路（ABBA −7.9%，0 差异，零 `_sync_special_flags` 调用）；O106-sk（+20.8%）、O106-aa（+27.6%）、O108 `UnitSelectionOutline`（v1 +3.1% / v2 +1.3%）及 O109-depth-sf（+1.8%）均严格判退还原。8 套官方无头回归共 `4,022/4,022` 项全绿（0 失败），生产仓库带 Autoload 加载 `scenes/battle.tscn` `EXIT=0`。30s 开启 Auto W 原生重采样（0 报错；窗口内宿主 `otherCPU` 升至 `36.0%`，未改对照函数被动拉长 +11.2%～+16.3%）确证确定性调用大幅削减：`UnitMotionPose.capture` 调用 −99.8%、`unit_blocks_land_targeting` −99.6%、`Unit.ignores_warhead` −95.1%、`Building.ignores_warhead` −82.8%、`FogOfWar.is_visible_at` −67.2%（含子 −68.3%）、`BattleRequest.friendly` −45.4%（含子 −49.3%）、`Building.hp_bar_rect` −20.8%、`Unit.hp_bar_rect` −20.9%，逆风下 `_ordinary_weapon_visibility` 含子 −22.1%、`valid_weapon_target` 含子 −12.7%、`_weapon_domain_valid` 含子 −7.1%、`_publish_combat_sight` 含子 −4.2%、`actor_visible_to` 含子 −2.3%、`_unit_vision_radius` 含子 −1.9%，`Unit._sync_special_flags` 调用净降 −0.5%（零成本转移）；Release 无头摸底（0 报错，高负载 `otherCPU 43.7%–44.1%` 较 O104c 高 +4.1～+4.7pp，不与低负载档跨载硬比）1.5× `14.28 FPS`（P50 逆风降至 `61.16 ms`、慢帧率降 `94.2% → 85.6%`、P95 `131.66 ms`、362 步）/ 1.0× `18.37 FPS`（P50 `55.16 ms`、慢帧率降 `94.1% → 91.1%`、P95 `97.82 ms`、427 步），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十九批（O99–O104-clean，7 项合入 / O102a–b 判退）](SESSION_2026-12-01_PERF_BATCH_O99_O104.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O99 `AiWallClearance.update_ai` 静止/冷却前置早退 + `Unit._refresh_target`/`_process_combat` 只读 `_SF_TARGET` 位掩码守卫（317 AI 单位 ABBA −34.5%，0 差异）、O100 `ProgressionExpansion.tick` 外层门控跳过 51.2% 单位调用（独立 −73.5%）+ `UnitExpansionIdle`/`ExpansionVisual` 零分配充要惰性键内联快路（独立 −29.7%，全图 342 单位整体 −5.3%，0 差异）、O101 `Unit.is_air_target` 只读 `_SF_AIR_LIFT`（ABBA −32.1%）+ `Unit.decorate_tick` 免 `sqrt`/缓存 `_idle_walk_phase`（ABBA −48.4%）+ `InfantryIdle.tick` 位掩码守卫（ABBA −15.8%，全 0 差异）、O103a `CombatMediaWarmup.scan` 增量名册版本号门控与内联去重（ABBA −99.7% / 310×，0 差异）、O103b `Building.unloading_miner` 切 `Battle._harvesters_for_side` 阵营矿车桶（18 矿场 ABBA −56.2%，0 差异）、O103c `Unit.buff_entries` 去重复 `_sync_special_flags()` + `UnitStatus` 守卫（318 单位 ABBA −19.5%，0 差异）及 O104 `Battle.ai_living_count` 脏标记持久化（60 物理步实时对拍 −97.5% / 39.5×，0 差异）；O102a `_apply_live_masks` 复用 `Image.set_data`（ABBA +0.1%）与 O102b `SightBatch.rasterize` 16 格空间分块遮罩（30s 真实混战因单单位移动牵连整块重建致含子反升 +17.7%）均严格判退并双向完整还原。8 套官方无头回归全绿（`fog_rules`/`fog_expiry_equivalence`/`fog_hold_equivalence`/`allied_abilities` 240/240、`passing_traffic`、`ai_wall_clearance` 104/104、`wall_fire` 68/68、`wall` 1,424/1,424），生产仓库带 Autoload 加载 `scenes/battle.tscn` `EXIT=0`。30s 开启 Auto W 原生重采样（0 报错，`auto_w_disabled=false`；虽宿主 `otherCPU` 较 O98 升高 +5.4pp 至 `33.7%` 逆风）仍确证玩法 GDScript 自耗 `gp_self` `76.715 → 65.353 ms/f`（−14.8%）、`logic_mean` `50.81 → 46.63 ms/step`（−8.2%）、实际物理步 `263 → 296`（+12.5%）、`Battle.ai_living_count` 自耗 −76.6% / 含子 −76.0%（带动 `Building._process` 含子 −20.1%）、`CombatMediaWarmup.actor` 调用 −100.0%（`scan` 含子 −66.2%）、`Building.unloading_miner` 自耗 −58.4% / 含子 −35.3%、`ProgressionExpansion.tick` 调用 −51.1% / 含子 −19.1%、`AiWallClearance.update_ai` 含子 −30.7%（`wall` 调用 −81.9%）、`Unit._moving` 调用 −51.9%、`Unit.is_air_target` 调用 −18.1% / 含子 −15.4%、`Unit.decorate_tick` 自耗 −21.6%、`InfantryIdle.tick` 含子 −14.7%、`Unit._sync_special_flags` 调用净降 −3.5%（零成本转移）；Release 无头摸底（0 报错，同高负载 `otherCPU 39.0%–40.0%` 档位较 O98 `42.6%–44.6%` 全面改善，不与低负载档跨载硬比）1.5× `14.26 FPS`（P95 `108.64 ms`，400 步，模拟 `79.97s`）/ 1.0× `18.04 FPS`（P95 `85.06 ms`，443 步，模拟 `59.13s`），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十八批（O93 + O95–O98，5 项合入 / O94 判退）](SESSION_2026-12-01_PERF_BATCH_O93_O98.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O93 `FogOfWar._hold_vacated_scouts` + `SightBatch.raster_vacated_bytes` 复用 `PackedByteArray` 直接去重收集索引消灭 `Image.fill_rect`/`get_data`/`bytes.find`（ABBA −10.3%，0 差异）、O95 `MiniMap._refresh_ore_marks` 解耦空间聚类与 `seen` 刷新（1,006 矿格 ABBA −97.7% / 44×，0 差异）、O96 `ShieldReadout.summary` 与 `Unit`/`Building.draw_hp_bar` 只读 `_SF_SHIELD` 位掩码短路（ABBA −22.1%，0 差异）、O97 `FogOfWar.rebuild` 单位 7 键只读 `_SF_FOG_REBUILD` 守卫与建筑超武/单键 `brutal_shield` 守卫（645 实体 ABBA −37.6%，0 差异）、O98 `shp_detail.gd` `lookup_rect`（`Rect2` 键）与 `TemporalVisual._active_ids` 超时空残影门控（ABBA −13.0%，0 差异）；O94 `_publish_combat_sight` 内联可见性快路仅 −1.1% 严格判退。官方回归 `fog_rules_regression`、`allied_abilities_regression`（240/240）与 `passing_traffic_regression` 全绿。30s 开启 Auto W 原生重采样（0 报错；窗口内宿主机外部负载骤升 `otherCPU 18.5% → 28.3%`，未改对照函数 `Unit._sync_special_flags` 调用 `+0.0%` 而自耗被动拉长 `+19.4%`）仍在逆风下确证 `MiniMap._refresh_ore_marks` 自耗 −55.0% / 含子 −47.5%（`MiniMap._draw` 含子 −9.7%）、`Building.broadcasts_superweapon` 调用 −74.3% / 含子 −66.9%、`SightBatch.raster_vacated_bytes` 逆风实降 −19.8%（`0.601 → 0.482 ms/f`）、`unit_shield_visual.sync` 调用 −31.9% / 含子 −7.6%、`ShieldReadout.summary` 调用 −13.5%，`Unit._sync_special_flags` 调用持平确认零成本转移；Release 压测窗口因宿主 `otherCPU` 飙升至 `42.6%–44.6%`（较 O92c 高 `+24.7pp`，测得 1.5× `13.19 FPS` / 1.0× `14.80 FPS`，0 报错）不作跨负载硬比，未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十七批（O89a–O91c，5 项合入 / 4 项判退）](SESSION_2026-12-01_PERF_BATCH_O89_O92.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O89a `Unit._traffic_collision_exceptions` 切 64px 细网格 `nearby_traffic_units` 与短路（ABBA −18.8%，0 差异）、O90a `AirportDock.free_slot` 阵营桶单遍位掩码与隔离版 `from_art` 缓存对齐（ABBA −81.6%，0 差异）、O90b `ProductionExit.point`/`water_berth` 静态地形与水泊位缓存及 `Building._exit_position_clear` 拆 64px 细网格动态判重（ABBA −67.3%，0 差异）、O91a `RepairDock.candidates` 活跃维修追踪集（`7/345` 单位，ABBA −94.1%，0 差异）、O91c `Unit._physics_process` `_refresh_weapon_derived` 复用已有 `sf` 稳态自校验快路（ABBA −48.9%，0 差异）；O89b（跳过 `move_and_slide` `diffs=1,542`）、O91b（`_weapon_for_target` 增调 `_sync_special_flags` 成本转移）、O92a（`_unit_vision_radius` 增调 `_sync_special_flags` 反慢 +31.3%）及 O92b（GDScript 逐键校验反慢 +57.8%，查实满编 `special` 平均约 8.5 键）均严格判退还原。官方回归 `fog_rules_regression`、`allied_abilities_regression`（240/240）与 `passing_traffic_regression` 全绿。30s 开启 Auto W 原生重采样（0 报错，宿主 `otherCPU 17.1% → 18.5%` 略逆风）仍确证 `gp_self` `62.28 → 61.18 ms/f`、`logic_mean` `42.05 → 41.27 ms/step`、`Building._spawn_point` 含子 −76.9%（`water_berth` −99.3%、`_exit_position_clear` −98.7%、`free_slot` −81.4%、`_tick_unit_queue` −27.6%）、`RepairDock.candidates` 含子 −85.5%（`RepairDock.tick` −35.9%）、`Unit._refresh_weapon_derived` 调用 −82.6% / 含子 −58.9%（带动 `_active_weapon` 调用 −35.6%、`_weapon_for_target` 调用 −25.0%）、`_traffic_collision_exceptions` 含子 −17.3%，`_sync_special_flags` 调用持平（−0.9%）确认零成本转移。Release 无头摸底（0 报错，`otherCPU ≈ 20%` 较 O88 略升 +1.7–1.9pp，不跨负载硬比）1.5× `20.23 FPS`（P95 `82.41 ms`，实际物理步刷新新高 `447` 步 / 模拟 `89.38s`）、1.0× `26.13 FPS`（P95 刷新开启 Auto W 全程历史新低 `66.13 ms`，P99 `85.19 ms`，448 步），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十六批（O85 + O88-v2，2 项合入 / 4 项判退）](SESSION_2026-11-30_PERF_BATCH_O85_O88.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O85 `Building._tick_anim_state` 预计算动画标志与 `_is_refinery` 布尔缓存（160 栋动画建筑 ABBA −41.8%，0 差异）与 O88-v2 `BattleNeighborhood` 按队伍 Team 分桶空间索引（双队单字典零循环特化 + 同 256px 格移动零维护开销 + `Unit.side`/`Building.side` `relocate_team` 与 `_ensure_team_sync` 动态队伍同步，接入 `Building._acquire_target`、`Unit._refresh_target`、`Unit._crush_contacts`；98 防御塔候选 −98.4% / ABBA −62.5%、289 作战单位候选 −95.4% / ABBA −62.8%，0 差异）；O84/O86/O87/O88-v1（按 6 阵营拆桶）均严格判退。官方回归 `fog_rules_regression`、`allied_abilities_regression`（240/240）与 `passing_traffic_regression` 全绿。30s 开启 Auto W 原生重采样（0 报错，`otherCPU 20.7% → 17.1%` 分列）确证 `Building._acquire_target` 自耗 −80.1% / 含子 −62.6%（−1.226 ms/f）、`Building._tick_anim_state` 自耗 −31.7% / 含子 −50.9%（`_base_anim_state`/`_has_door_anim` 调用 −95.9%，`is_refinery` 含子 −96.1%）、`Unit._refresh_target` 自耗 −10.7% / 含子 −7.2%、`Unit._crush_contacts` 自耗 −46.6% / 含子 −15.1%；单列 `BattleNeighborhood` 维护侧新增 `+0.103 ms/f`（查询侧含子反降 −0.150 ms/f），收益/维护比约 15:1。Release 无头摸底（0 报错，相近 `otherCPU ≈ 18.2%`）双档刷新开启 Auto W 全程历史新高：1.5× 主压力档首破 21 FPS 至 `21.13 FPS`（P50 `50.36 ms`、P95 首破 80 ms 至 `78.54 ms`、P99 `96.65 ms`、`>33.33ms` 慢帧 `84.9% → 72.6%`，444 步，模拟 `88.82s`），1.0× 档首破 26 FPS 至 `26.28 FPS`（P50 `41.67 ms`、P95 `67.37 ms`，447 步，模拟 `59.75s`），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十五批（O80–O83，5 项合入 / 1 项判退）](SESSION_2026-11-30_PERF_BATCH_O80_O83.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O80 `Unit._special_flags` 扩展至 `Battle.actor_visible_to`（ABBA −17.7%，0 差异）与 `_draw_hp_overlay` 单位循环并精简 `_sync_special_flags` 调用（`531.9 → 484.9/f`，−8.8%）、O81 `Unit.buff_entries` + `unit_status.append_native` + `expansion_visual.entries`/`draw` + `ReaperHeat._active_meta_ids` 消灭 `get_meta_list()` 分配（ABBA −56.0%，0 差异）、O82 `UnitSelectionOutline` 强类型 `shader_mat`/`inv_tex_size`/建筑 `Iso` pose 缓存与 `const MISSILE_IDS`（274 实机描边对象 ABBA −6.2%，0 差异）、O83a `RA2Art.frame_size` 缓存 + `src_rect` 优先 `frame_regions`（622 贴图字典 ABBA −44.7%，0 差异）与 O83c `RA2Art.facing_index` 单次 `cos/sin` 内联（3,600 角核对 ABBA −9.5%，0 差异）；O83b `begin_detail_draw` 实测反慢 +8.7% 严格判退。官方回归 `fog_rules_regression`（582/582）与 `allied_abilities_regression`（240/240）全绿。30s 开启 Auto W 原生重采样（0 报错，虽宿主 `otherCPU` 较 O79 升高 +3.7pp 至 `20.7%`）仍确证 `RA2Art.frame_size` 自耗 −80.5% / 含子 −77.9%、`RA2Art.src_rect` 自耗 −41.4% / 含子 −26.5%、`Building._draw_ra2_sprite` 含子 −13.7%（直降 −0.509 ms/f）、`unit_status.append_native` 自耗 −46.6% / 含子 −52.1%、`expansion_visual.entries` 含子 −45.5%、`expedition/rules.gd::append_status` 清零（−100.0%）、`Unit.buff_entries` 含子 −16.5%、`unit_status.draw_world` 含子 −12.6%、`UnitSelectionOutline.begin`/`capture`/`end` 含子分别降 −6.3% / −6.7% / −26.1%；Release 无头摸底（0 报错）1.5× 主压力档刷新新高至 `17.61 FPS`（P50 首穿 60 ms 至 `59.44 ms`、P95 `85.80 ms`、P99 `104.35 ms`、`>33.33ms` 慢帧降至 `84.9%`，442 步，模拟 `88.47s`，`otherCPU=20.1%`），1× 档 `23.02 FPS`（P95 `72.71 ms`，物理步跑满 450 步、模拟 `60.02s`，`otherCPU=19.7%`），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十四批（O77–O79，3 项合入 / 0 项判退）](SESSION_2026-11-30_PERF_BATCH_O77_O79.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下破解「338/341 单位因 AI/矿车记账键导致 `special` 单键守卫 0% 命中」核心瓶颈，完成 O77 `Unit._special_flags` 7 位掩码同步引擎（覆盖 `_physics_process` 4 大段与 `AlliedAbilities.tick_actor` 外层门控）、O79 `Unit._tick_skills` 稳态跳过 `_recompute_bonuses`（O77+O79 满编 341 活单位含维护 ABBA −45.0%，0 差异）及 O78 `LocalTraffic` 全链路优化（`const BaseEscape`、`is_infantry`、去 `pow()`、同阵营免 `friendly`、`BaseEscape` 仅限 `ally`，ABBA −27.0%，0 差异；生产保留空军同阵营放行、`disk_drain_target`、`production_exit_point`）。核心官方回归 `passing_traffic_regression` 全绿、`allied_abilities_regression` 240/240 全绿。30s 开启 Auto W 原生重采样（0 报错；宿主机 `otherCPU` 由 `29.8% → 17.0%` 回落，严格分列）确证确定性工作量暴降：`Unit._recompute_bonuses` 调用 −79.2%（`318.1 → 66.2/f`，含子 −64.5%）、`AlliedAbilities.tick_actor` 调用 −64.2%（`444.0 → 159.0/f`，含子 −72.4%）、`AlliedAbilities.infantry` 调用 −73.2%、`BaseEscape.active` 调用 −98.2%（`113.9 → 2.1/f`）、`LocalTraffic.ensure_candidates` 调用 −37.2%、`Unit._physics_process` 自耗 −28.3% / 含子 −24.0%（单列新增维护 `_sync_special_flags` `531.9/f`、`+0.697 ms/f`）；Release 无头摸底（0 报错，因 `otherCPU` 降至 `19.4%–23.0%` 不作跨负载硬比）1.5× `16.65 FPS`（P95 `84.28 ms`，443 步，模拟 `88.62s`）/ 1× `25.08 FPS`（P95 `69.85 ms`，P99 `83.32 ms`，449 步，模拟 `59.86s`），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十三批（O71–O74 + O76，5 项合入 / 3 项判退）](SESSION_2026-11-30_PERF_BATCH_O71_O76.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O71 `Battle.side_power_low`/`side_power_blackout` 零拼接查表与零空字典判空链（ABBA −12.7%，0 差异）、O72 `progression_expansion.tick` 免 343/f 重复 `AlliedAbilities.alive` + 外层门控跳过 316/341 AI 单位的 `Second.tick`/`eligible` + `const GEN1_IDS` + `unit_expansion_idle` 常量化（ABBA −25.6%，0 差异）、O73a `progression_expansion_2.entries` 按状态键与兵种精确分派（ABBA −56.9%，0 差异）、O74 `Unit._refresh_target` 缓存 `_can_passive_acquire`/`_is_open_topped` + 常量预提 + `sp_has` 守卫 + 内联 `_automatic_target_allowed` + 复用 `distance_sq` 先剪枝后开 `sqrt` 免跨脚本 `distance_to`（全图 286 活作战单位 ABBA −8.4%，0 差异，生产保留 3 处 `DISK` 逻辑）、O76 `Battle.ai_living_count` 强类型与局部字典重计（ABBA −21.1%，0 差异）；O73b `unit_status.append_native`（+4.2%）、O75 `_draw_hp_overlay` 世界坐标预裁剪（diffs=20）、O75b `country_block_reason`（−1.6%）均严格判退。30s 开启 Auto W 原生重采样（0 报错，虽本场单核/开火波动致未改对照函数放大约 +11%，全部确定性调用量与目标函数含子仍大幅实降）确证：`Battle.side_power_blackout` 调用 −95.3% / 含子 −90.0%、`progression_expansion_2.tick` 调用 −92.1% / 含子 −29.5%、`progression_expansion_2.eligible` 调用 −91.5% / 含子 −71.8%、`progression_expansion_2.entries` 含子 −42.1%、`progression_expansion.tick` 含子 −19.9%、`AlliedAbilities.alive` 调用 −27.3% / 自耗 −23.4%、`Unit._automatic_target_allowed` 调用 −53.7% / 含子 −47.6%、`CommandoCombat.distance_to` 调用 −29.1%；Release 无头摸底（0 报错，同 `otherCPU ≈ 30%–33%` 档位）双档全线刷新本轮最佳：1.5× `15.32 FPS`（P95 首穿 90 ms 至 `89.76 ms`，434 步，模拟 `86.77s`，`otherCPU=30.1%`）/ 1× `18.46 FPS`（+14.7%，P95 `82.00 ms`，P99 `95.84 ms`，446 步，模拟 `59.59s`，`otherCPU=32.9%`），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十二批（O66–O69，4 项合入 / O70 判退）](SESSION_2026-11-30_PERF_BATCH_O66_O69.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下攻关 `FogOfWar` 与建筑记忆体系：完成 O66 `SightBatch.rasterize` 懒建 tile + `raster_disc` 预提 + `_live_mask_pool` 池化复用（ABBA −28.1%，0 差异）、O67 `_expire_held_sight` 领队 `HeldSightLeases` 复用（ABBA −29.5%，0 差异；生产已有等价 `expired_out` 保留原签名）、O68 `_hold_vacated_scouts` `is_same` 指针短路 + `_vacated_dirty_rows` 局部清零 + `raster_vacated` 预提 + `leases != null` 外提（ABBA −8.9%，0 差异）、O69 `Building.fog_pose` 纳入 `NAMISL`/`YAPOWR`/尤里盖与炮塔零分配标量+帧数组缓存及 `fog_building_memory.observe` 材质/雷达/轮廓元数据缓存（ABBA −54.4%，0 差异，全图 300 栋建筑 `fog_pose` 0 差异）；O70 `_traffic_collision_exceptions` 零分配快路实测 +0.5% 无净收益严格判退。6 套官方迷雾回归共计 **5,344 / 5,344 全绿（0 失败）**。30s 开启 Auto W 原生重采样（0 报错，宿主 `otherCPU 28.7% → 29.8%` 略逆风）确证玩法 GDScript 自耗 `71.68 → 65.13 ms/f`（−9.1%）、`logic_mean` `53.51 → 47.70 ms/step`（−10.9%）、帧均耗 `115.32 → 105.82 ms`（−8.2%）、实际物理步 `261 → 284`（+8.8%）；`FogOfWar._process` 含子 −7.4%、`rebuild` 含子 −7.3%、`_publish_combat_sight` 含子 −14.6%、`fog_building_memory.observe` 自耗 −50.6% / 含子 −26.5%、`Building._build_fog_pose` 调用 −54.7% / 含子 −43.3%、`_apply_live_masks` 含子 −24.5%；Release 无头摸底（0 报错）1.5× `14.72 FPS`（P95 `93.15 ms`，423 步，模拟 `84.55s`，`otherCPU=29.7%`）/ 1× `16.09 FPS`（P95 `89.02 ms`，436 步，模拟 `58.22s`，`otherCPU=33.5%`，逆风高于 O63 的 `31.0%` 仍提速 +6.6%），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十一批（O64–O65，3 项合入 / 2 项判退）](SESSION_2026-11-30_PERF_BATCH_O64_O65.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O64a `Building._ra2_anim` setter 预解析层种类/静态哈希与 `_has_special_layer_rules`（ABBA −26.1%，0 差异）、O64b `Building._process` `s_special` 跳过 195/300 单键 `brutal_shield` 建筑 15 次稀疏键查询与 `unloading_miner` 强类型内联活体（ABBA −22.0%，0 差异）、O65 `_exit_position_clear` `EXIT_RING_DIRS` + `nearby(..., true)` 只查单位及 `ProductionExit.point`/`water_berth` 预提变量与 `WATER_BERTH_ANGLES` 常量（ABBA −12.9%，0 差异）；O66 `RepairDock.candidates`（+36.0%）与 O67 `_update_depth_order` 加 `z_index != new_z`（+1.0%）严格判退还原。30s 开启 Auto W 原生重采样（0 报错，宿主 `otherCPU 28.3% → 28.7%` 几乎持平）确证玩法 GDScript 自耗 `78.62 → 71.68 ms/f`（−8.8%）、`logic_mean` `56.42 → 53.51 ms/step`（−5.2%）、帧均耗 `124.83 → 115.32 ms`（−7.6%）、实际物理步 `241 → 261`（+8.3%）；`Building._process` 自耗 −24.1% / 含子 −14.7%（直降 `2.043 ms/f`）、`_layer_visible` 自耗 −49.8% / 含子 −38.6%、`_animation_draw_needed` 含子 −18.5%、`_tick_unit_queue` 含子 −11.7%、`_exit_position_clear` 自耗 −32.1%、`ProductionExit.point` 含子 −15.7% / `water_berth` 自耗 −63.9%；Release 无头摸底（0 报错）1.5× 在 `otherCPU` 略升（`25.3% → 29.2%`）逆风下仍提至 `14.90 FPS`（P95 `93.39 ms`，429 步，模拟 `85.88s`），1× 因窗口内外部抢占飙至 `57.1%` 仅得 `11.58 FPS`（P95 `176.93 ms`，不作跨负载硬比），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第十批（O61–O63，5 项合入 / 3 项判退）](SESSION_2026-11-30_PERF_BATCH_O61_O63.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O61c `held_sight_leases.gd` `min_deadline` 跳过非到期 `.keys()` 分配（ABBA −22.4%/−24.1%，0 差异）、O62a `AlliedAbilities.concealed` 外层 O(1) 守卫与单键快路（ABBA −58.1%/−59.6%，0 差异）、O62b `ra3_cloak_visual.opacity` 守卫 `infiltration` + 去 `{}` 分配 + `_active_ids.is_empty()`（ABBA −48.0%/−51.2%，0 差异）、O62c `SovietSpecials._squid_grip_ids` 节点追踪 + `AlliedAbilities.draw_status` 顶部早退（ABBA −41.1%/−42.2%，0 差异）、O63 `Unit._recompute_bonuses` 空/单键 `progression_v1` 跳过 9–10 次 `s.has`（ABBA −12.7%/−22.6%，0 差异）；O61a `_publish_combat_sight`（无净收益）、O61b `_unit_vision_radius`（不稳定）、O64 `shp_detail` 动态强转（反慢 +23.2%）均严格判退还原。30s 开启 Auto W 原生重采样（0 报错，即使宿主机 `otherCPU` 较 O60 的 `13.0%` 飙升 `+15.3pp` 至 `28.3%` 的大逆风下）仍确证 `Ra3Mirage.field_conceals`（`26.2 → 0.0/f`）、`expansion_2_infiltration.hidden`（`92.8 → 0.0/f`）、`tanya_talents.hidden`（`26.2 → 0.0/f`）全部清零（−100.0%），`Ra3Mirage.disguised` −96.8%，`infiltration.equipped` −80.7%（含子 −73.3%），`AlliedAbilities.alive` 调用再降 −19.0%（`1,342.0 → 1,086.8/f`），`Battle.actor_alive` 累计自 O33 降 −80.7%，`ra3_cloak_visual.opacity` 含子 −48.0%、`concealed` 含子 −39.0%、`soviet_specials.draw_status` 含子 −36.1%、`AlliedAbilities.draw_status` 含子 −28.5%；Release 无头摸底（0 报错，宿主 `otherCPU 25.3%–31.0%` 回升，不跨负载硬比）1.5× `14.65 FPS`（P95 `97.42 ms`，420 步，模拟 `83.94s`）/ 1× `15.09 FPS`（P95 `91.70 ms`，429 步，模拟 `57.29s`），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第九批（O57–O60，4 合入 / 1 判退）](SESSION_2026-11-30_PERF_BATCH_O57_O60.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O57a `expansion_rules.talent_rank` 合并直算与 `battle_request.has_unit_talent` 去 `selected_talents().keys()` 分配（ABBA −41.9%，0 差异）、O57c `progression_expansion_2.tick/draw` 按兵种与状态键分派及 `expansion_2_air` 消除重复 `eligible`/`talent_rank`（ABBA −33.2%，0 差异）、O58 `tank_hero.tick_world` `academy_hero` 守卫与循环外预计算英雄参数及友军阵营集合（ABBA −40.2%，0 差异）、O59 主干可见性/武器选择与 HP 覆盖层 O(1) 剪枝（`actor_visible_to` 加 `Ra3Mirage._source_ids.is_empty()` 与单键 `progression_v1`/`brutal_shield` 快路、`_ordinary_weapon_visibility` / `_weapon_for_target` / `_weapon_domain_valid` `_is_underwater_type` / `_draw_hp_overlay` 建筑 `brutal_shield`，ABBA −4.2%/−2.4%，0 差异）、O60 `UnitSelectionOutline` 节点引用缓存 + `layers` 数组去 `get_child` + 合并 `has_meta` 与变更守卫（ABBA −24.2%，0 差异）；O57b `unit_expansion_idle` 用 GDScript `for k in state` 替换 C++ `INERT_KEYS.has_all(state.keys())` 实测反慢 +15.3% 严格判退还原。30s 开启 Auto W 原生重采样（0 报错，宿主 `otherCPU=13.0%`）确认确定性调用量大幅下降：`MetaProgress.selected_talents` −100.0%（`85.2 → 0.0/f`）、`UnitSelectionOutline.eligible` −100.0%（`97.6 → 0.0/f`）、`Ra3Mirage.field_conceals` −88.5%（`227.3 → 26.2/f`）、`tank_hero.active`/`rank` −87.0%/−83.8%、`has_unit_talent` −84.2%（含子 −96.6%）、`expansion_2_air.eligible` −78.4%（含子 −90.0%）、`talent_rank` −40.4%（含子 −74.9%）、`Battle.actor_alive` 再降 −23.0%（`1,869.7 → 1,439.8/f`，自 O33 累计 −79.7%），`progression_expansion.tick` 含子 −24.3%、`tank_hero.tick_world` 含子 −37.4%、`actor_visible_to` 含子 −26.2%、`UnitSelectionOutline.begin/capture` 含子 −32.8%/−21.1%；Release 无头摸底（0 报错，宿主 `otherCPU=14.2%–15.8%` 回落，不作跨负载绝对硬比）1.5× `16.78 FPS`（P95 `88.76 ms`，434 步，模拟 `86.66s`）/ 1× `24.90 FPS`（P95 `68.60 ms`，449 步，模拟 `59.92s`），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第八批（O53–O56，4 合入 / 0 判退）](SESSION_2026-11-30_PERF_BATCH_O53_O56.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O53 `ai_bridge_repair.tick` 桥头小屋前置 + 阵营桶 + `const Operations`（ABBA −25.2%，0 差异）、O54 剩余 AI 广扫全量切阵营桶与内联活体（`skirmish_operations.targets`/`count`/`enqueue`/`limited_navy_turn`/`train_navy`、`ai_base_access.lanes`、`skirmish_tactics.visible_opponents`/`visible_kirovs`/`base_threat`/`attack_position`，ABBA −33.9%，0 差异）、O55 `FogOfWar.rebuild` 分离循环 + 内联活体 + `_scouts` 复用（ABBA −15.4%，0 差异）、O56 `AttackCooldownIndicator` `paint`/`state` 阵营前置与内联活体（ABBA −40.8%，0 差异）；同时核实 `Unit._fire_shot` 高 `self_ms` 实为 `Inviso` 弹药 `add_child` 同步触发 `Projectile._ready -> _explode` 计入。30s 开启 Auto W 原生重采样（0 报错，宿主 `otherCPU=31.6%`）确认 `Battle.actor_alive` 调用再砍 −39.5%（`3,091.9 → 1,869.7/f`，自 O33 累计 −73.7%，自耗 −34.0%）、`FogOfWar.vision_radius` 调用 −93.7%、`ai_bridge_repair.tick` 含子 −41.5%、`skirmish_operations.targets` 含子 −21.0%（单次 −39.3%）/`count` 含子 −85.4%、`ai_base_access.lanes` 含子 −38.7%、`skirmish_tactics.visible_opponents` 含子 −13.7%；Release 无头摸底（0 报错）1× 同 `otherCPU`（36.5% vs 36.9%）提至 `15.79 FPS`（P95 `98.55 ms`，421 步）/ 1.5× 因 `otherCPU` 骤升至 `42.2%` 测得 `11.84 FPS`（P95 `132.79 ms`，343 步），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第七批（O48–O51，5 项合入 / O52 判退）](SESSION_2026-11-30_PERF_BATCH_O48_O51.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O48 `ShieldReadout.summary` 非面板建筑标量直算与单位免 `protections` 数组分配（ABBA −35.9%，0 差异）、O49 `Unit._weapon_uses_hull` 缓存 `_hull_weapon_mode` 并复用 `_has_turret`（ABBA −87.3%，0 差异）、O50 `AiUnitDispatch._admit` 内联帧检查 + `_begin` 内联 `_in_combat` + 零空字典分配（ABBA −51.9%，0 差异）、O51a `AttackTargetOutlines.refresh` 切 `_units_for_side`（ABBA −46.4%，0 差异）、O51b `MiniMap._refresh_ore_marks` 原地状态比对与 `_refresh_ore_sources` 组计数短路（ABBA −36.6%，0 差异）；O52 自动寻敌在 `is_in_group` 前置 `side` 判断实测反慢 +11.7% 严格判退还原。30s 开启 Auto W 原生重采样（0 报错，宿主 `otherCPU=30.0%` 较 O47 `22.9%` 升高 +7.1pp 的逆风下）仍确证 `Unit._weapon_uses_hull` 自耗 −77.8% / 含子 −90.1%、`Unit._mv` 调用 −60.1%、`ShieldReadout.protections` 调用 −100.0% / `entries` 调用 −74.0% / `summary` 含子 −44.7%、`AiUnitDispatch._begin` 调用 −98.7%（`157.7 → 2.0/f`） / `_in_combat` 调用 −100.0%；Release 无头摸底（0 报错）1.5× `14.47 FPS`（P95 `97.67 ms`，414 步，模拟 `82.80s`，`otherCPU=27.6%`）/ 1× `14.15 FPS`（P95 `103.34 ms`，409 步，`otherCPU=36.9%`），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第六批（O43–O47，5 合入 / 0 判退）](SESSION_2026-11-30_PERF_BATCH_O43_O47.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O43 `AlliedAbilities.tick_actor`（B2：内层 `brutal_shield` 快路 + `blackout`/`reveal`/`chrono_left` 归零 `erase` + `building.gd` 外层门控，ABBA −20.0%，0 差异；冗余单位外层门控反慢已剔除）、O44 `FogOfWar._unit_vision_radius` 零调用快路（去冗余 `OpenTopped.command_range`/`_active_weapon`/`NavalContact.sensor_range`，ABBA −37.6%，0 差异）、O45 `UnitSelectionOutline._active_outline_ids` 外层门控（ABBA −75.3%，0 差异）、O46 `Battle.adjust_ai_queued` 与 `spawn_unit` 增量维护 + `aircraft_population` 切 `_units_for_side`（ABBA −92.2%，0 差异）、O47 `Unit._physics_process` 调 `LocalTraffic.tick_congestion` 外层门控（ABBA −16.7%，0 差异）。30s 开启 Auto W 原生重采样（0 报错，`otherCPU=22.9%` 低于 O42 的 `44.1%`）确认确定性调用量大幅削减：`LocalTraffic.tick_congestion` −85.9%（`313.7 → 44.1/f`）、`NavalContact.sensor_range` −90.9%（`210.9 → 19.3/f`）、`OpenTopped.command_range` −48.1%、`Unit._active_weapon` −20.2%、`AlliedAbilities.tick_actor` −30.1%（`634.3 → 443.6/f`）、`FogOfWar.vision_radius` 含子 −51.4%、`Battle.ai_living_count` 含子 −55.1%、`Battle.aircraft_population` 自耗 −79.9%；Release 无头摸底（0 报错）1.5× `13.34 FPS`（P95 `106.96 ms`，378 步，`otherCPU=38.9%` 高于 O42 `34.6%` 仍逆势改善）/ 1× `15.69 FPS`（P95 `92.25 ms`，430 步，`otherCPU=30.8%`），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第五批（O39–O42，4 合入 / 0 判退）](SESSION_2026-11-30_PERF_BATCH_O39_O42.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O39 `Battle._units_for_side` 阵营单位桶（10 处 AI/调度入口切换 + `ai_unit_dispatch._begin` 去临时数组并内联活体，ABBA −80.7%，0 差异）、O40 `skirmish_tactics.fighter` 标量前置（ABBA −13.5%，0 差异）、O41 `unit.gd` `_has_bonus_uid_hook`/`_is_deploying_infantry` 缓存 + `_ore_block` 非空守卫 + `_recompute_bonuses` 简化（ABBA −24.6%，0 差异）、O42 `AlliedAbilities.frozen` 静态活跃候选集 `_frozen_candidates` O(1) 门控并接入 `teleport`/`special_shot`/`yuriko`/读档恢复（ABBA −68.7%，0 差异）。30s 开启 Auto W 原生重采样（0 报错）确认 `Battle.actor_alive` 调用再降 −29.0%（`3,886.2 → 2,758.4/f`，自 O33 累计 −61.1%，自耗 −18.9%）、`AlliedAbilities.frozen` 含子 −64.6%（自耗 −43.2%）、`skirmish_campaign.eligible` 调用 −51.1% / 含子 −52.0%、`skirmish_tactics.fighter` 调用 −22.7%、`skirmish_economy.miners` 含子 −51.9%、`skirmish_assembly.park` 含子 −31.3%、`house_ai.run_decisions` 自耗 −72.7% / 含子 −9.9%（`8.27 → 7.45 ms/f`）；因采样期宿主 `otherCPU` 升至 `34.6%–44.1%`（Release 摸底 1.5× `12.63 FPS` / P95 `117.76 ms`、1× `14.46 FPS` / P95 `97.91 ms`，0 报错），绝对整帧不作跨轮硬比，未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第四批（O34–O38，4 合入 / 1 判退）](SESSION_2026-11-30_PERF_BATCH_O34_O38.md)：基于 `--alive-branches` 全调用点归因，在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O34 建筑损伤档位 `hp != _last_proc_hp` 门控（ABBA −65.9%，0 差异）、O35 8 处全图建筑扫描切 `_buildings_for_side`（`committed`/`limit_reason`/`parked`/`refineries`/`margin`/`production_lanes`/`house_ai`/`ai_base_access`，ABBA −77.4%，0 差异）、O36 `tank_hero.tick_world` 去重 3× `actor_alive` + `soviet_specials` `squid != null` + `_draw_hp_overlay` 建筑 `ally` 门控（ABBA −24.8%，0 差异）、O38 `Battle.ai_living_count` 活体内联与生产队列前置（ABBA −32.8%，0 差异）；O37 `_update_depth_order` 静止地面单位快路实测反慢 +33.4% 严格判退还原。30s 开启 Auto W 原生重采样（0 报错）确认 `Battle.actor_alive` 调用腰斩 −45.3%（`7,098.8 → 3,886.2/f`，自耗 −48.6%）、`AlliedAbilities.alive` 调用 −22.7%（自耗 −34.0%）、`Building._body_damage_frame` 调用 −73.8%、`HouseAI.run_decisions` 含子 −28.3%（`11.53 → 8.27 ms/f`）、`_manage_base` 含子 −32.3%、`limit_reason`/`committed`/`refineries`/`margin`/`parked` 含子分别下降 −71.6% 至 −79.7%；Release 无头摸底（宿主 `otherCPU 28.5%–31.8%`）1.5× `13.67 FPS`（P95 `100.97 ms`，400 步）/ 1× `15.06 FPS`（P95 `93.43 ms`，426 步），未做干净宿主全画质有头验收。

[开启 Auto W 主干优化第三批（O28–O33，6 合入 / 1 判退）](SESSION_2026-11-30_PERF_BATCH_O28_O33.md)：继续在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下完成 O28 `PathService.native_flags`（ABBA −43.8%，0 差异）、O29 `WallArt.is_wall` 与 `Building.is_wall_type`/`_is_mission_plant_id` 缓存（ABBA −58.3%，0 差异）、O30 `FogOfWar.is_visible_at`/`is_explored_at` 内联 `_index`（ABBA −17.1%，0 差异，官方 `fog_rules_regression` 582/582 全过）、O31 `Building._process` 受损离散档位重绘门控 + `_set_anim_state` 无变更免重绘 + `_refresh_power_warning` 短路（ABBA −29.4%/−7.4%，0 差异）、O32 `AlliedAbilities.tick_actor` 活跃视觉与幻影源集合门控 + `_is_allied_special_uid` 缓存（ABBA −42.5%，0 差异）、O33 `Unit.is_infantry` + `LocalTraffic.tick_congestion`（ABBA −37.1%）与 `Unit._notification` 64px 格内免 `relocate`（ABBA −80.7%，0 差异）；原 `unit_expansion_idle` 候选因仅 −2.5% 从严判退还原。30s 开启 Auto W 原生重采样（0 报错）确认 `simulation_world.relocate` 调用 −84.4% / 含子 −51.9%、`battle_neighborhood.relocate` 调用 −84.1% / 自耗 −71.5%、`_relocate_traffic` −100.0%、`Unit._notification` 含子 −25.0%、`FogOfWar._index` 调用 −88.6% / 自耗 −90.3%、`Building._refresh_power_warning` 调用 −65.5% / 自耗 −50.2%、`Building._draw` 调用 −11.6%、`WallArt.is_wall` 调用 −54.4% / 含子 −58.8%、`AlliedAbilities.infantry` 含子 −63.0%；因采样期间宿主机外部并行 Godot 进程 `otherCPU` 仍处 `44.7%–49.6%` 高位，绝对整帧 FPS/P95 不作跨轮硬比，未做干净宿主有头验收。

[开启 Auto W 主干优化第二批（O23–O27，5 合入 / 3 判退）](SESSION_2026-11-30_PERF_BATCH_O23_O27.md)：继续在开启 Auto W（`--include-auto-w`）口径下完成 O23 `Battle._draw_hp_overlay` 内联活体与零分配 4-float 屏幕粗裁（ABBA −16.8%，0 差异）、O24b `shp_detail.gd` 预解包 UV/裁剪矩形与免重复字典分配（ABBA −18.6%，0 差异）、O25b `infantry_idle.gd::tick` 标量前置与内联冻结门（ABBA −15.6%，0 差异）、O26 `MiniMap._draw` 友方与迷雾黑区免调 `actor_visible_to`（ABBA −47.9%，0 差异）、O27 `AirRelief` 距离前置与阵营前置（ABBA −35.9%，0 差异）；O24a `_recompute_bonuses`（+22.2%）、O25a `ai_wall_clearance`（−0.0%，湖岛含 AI 围墙）与 O26-old `Building._valid_weapon_target`（相对生产 S6 仅 −0.6%）均严格判退还原。30s 原生重采样（0 报错）确认 `Battle.actor_visible_to` 调用再降 −28.8%（`705.6 → 502.3/f`，累计自 AW3 已降 −54.8%）、`Battle.actor_alive` 调用再降 −4.5%（`6,606.6 → 6,310.1/f`）、`AirRelief.tick` 自耗 −72.4% / `eligible` 含子 −47.7%、`MiniMap._draw` 含子 −13.0%；因本次采样期间宿主外部并行 Godot 进程 `otherCPU` 骤升至 `45.9%–51.6%`（未改动对照 `AutoW.tick` 自耗被动拉长 +40.5%），本轮绝对整帧 FPS/P95 受干扰不作跨轮硬比，未做有头验收。

[开启 Auto W 主干优化批次（O17–O21，5 合入 / 1 判退）](SESSION_2026-11-30_PERF_BATCH_O17_O21.md)：在开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）口径下逐项完成 O17 攻击描边阵营桶（含子 −48.6%）、O18 `BattleRequest.friendly`（−37.3%）与 `UnitLogistics.tick` 外层地面快路（调用 −82.2%、自耗 −70.3%）、O19 `FogOfWar._publish_combat_sight` 友方与迷雾黑区短路（`actor_visible_to` 调用 −36.5%、含子 −37.8%，迷雾双回归 0 失败）、O20 `Battle._update_power` 缓存 `extra_power` 与非发电维修短路（含子 −73.3%，`installed_power` 调用 −98.5%，电力回归 120/120 全过）、O21 武器选择与目标合法性链路全量快路与去临时数组（`_loadout_for_live_target` 自耗 −49.9%、`_weapon_domain_valid` 含子 −26.7%、`valid_weapon_target` 含子 −35.0%、`NavalContact.weapon_allows` 调用 −96.3%）；O22 `actor_visible_to` 提前解包方案实测反慢 +6.1% 判退。同源隔离 30s 1.5× 原生重采样（0 报错）：玩法 GDScript 自耗 `75.54 → 63.01 ms/f`（−16.6%）、`logic_mean` `56.50 → 48.20 ms/step`（−14.7%）、实际物理步 `241 → 289`（+19.9%）；Release 无头摸底（宿主 `otherCPU 32.3–35.0%`）1.5× `14.61 FPS`（P95 `94.19 ms`，423 步）/ 1× `17.19 FPS`（P95 `86.04 ms`，444 步），未做干净宿主全画质有头验收。

[存档 1 同规则 6 房湖岛重压底座优化（S1–S7，全合入、已归档）](SESSION_2026-11-30_SLOT1_BASE_PERF.md)：以当前规则暖出的 6 房湖岛重压基准档（328–338 活单位、260–268 建筑、5 AI，统一关自动存档/远征检查点/Auto W）逐项推进 S1–S7：`Unit._physics_process` 稀疏 `special` 分段守卫、`LocalTraffic` 地面步兵免拥堵查表（`_congestion_blocker_ahead` −61.9%）、`Battle.build_spot_ok` 邻域查表（单次 self −30%）、`progression_expansion` / `_2` 常量表与 AI 短路（`Second.tick`/`eligible`/`get_skill` −95.2%，`AlliedAbilities.alive` −27.3%，`tick` 含子 −30.8%）、`FogOfWar` 两步缓存/掩码池/静止 `_scouts` 复用与 `identical` 租约索引保留（`rebuild` 含子 `13.72 → 9.85 ms/f` −28.2%，`_expire_held_sight` self −57.7%）、`Building._process`/`_valid_weapon_target` 与 `AlliedAbilities.tick_actor`/`MiniMap._draw` 短路（`_valid_weapon_target` −68.9%，`is_refinery` −39.6%）、以及 `UnitLogistics.tick` 外层短路（−82.6%）、`_tick_buffs`（−98.6%）、`_record_overpass_move`（−99.9%）、`NavalContact.submerged`（−98.0%）与 `airport_dock.from_art` 静态缓存。在 `v0.35` 尤复速度 3 同源无探针背靠背 ABBA（15s 窗，仅差 S1–S7 12 文件）中，**1.5× 主压力档两对全向改善**：FPS `9.86 → 10.23`（+3.8%）、均帧 `101.44 → 97.78 ms`（−3.6%）、P50 `98.35 → 93.27 ms`（−5.2%）、P95 `142.95 → 140.05 ms`（−2.0%）、物理步同步提升 `148.5 → 154.5`（+4.0%）；1× 档因 `A1` 期间宿主背景负载骤降波动（70.97 vs 92.60 ms）跨对未证稳定整帧提速（平稳后对 `B2 vs A2` 为 `11.25 vs 10.80 FPS` / P95 `127.70 vs 133.69 ms`）。双档仍远未达全画质 1× 60 FPS / 1.5× 30 FPS 目标，未做有头验收。

[Auto W 专项优化（AW1–AW3，全合入，与关 Auto W 组严格分列）](SESSION_2026-11-30_AUTO_W_OPT_AW1_AW3.md)：开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）1.5× 剖析定位四大热点并完成 AW1（`auto_w.gd` 空间格快照免 645 元素数组拼接与内联活体、距离前置与哈希表分派，`contact_cells` −34.2%、`contacts` ABBA −33.3%）、AW2（`UnitSkillLayout` `primary_id` 与 W 槽资格静态缓存，`index` −74.0%、`SkillScope.compatible` −99.4%）、AW3（`Unit.power_disabled_reason` 前置 `_has_powered_by`，含子 −92.1%）；全套 `auto_w_regression` 与 `auto_w_benchmark_isolation` 通过。`AutoW.tick` 总含子由 `1.084 → 0.673 ms/f`（−37.9%）、`evaluate` 由 `0.876 → 0.504 ms/f`（−42.4%），Auto W 整体已降至整帧 1% 以下。

[0.34 第二批独立候选（O11–O16，6 合入 / 1 子方案判退）](SESSION_2026-11-30_PERF_BATCH_O11_O16.md)：完成 O11 视觉升空快路（自耗 −55.7%）、O12 深度排序静态建筑整段跳过与 `is_air_target` 快路（含子 −40.7%，`projected_z` −100%、`MagnetPull.airborne` −100%）、O13 建筑火焰/维修子节点移除独立 `_process` 改为父节点按需驱动（600 次/帧引擎回调归零，`advance` −99.6%/−100%，官方 `building_fire_regression` 262/262 全过）、O14 单位物理顶部 14 项只读特征缓存与单次 `passive` 提取（`_physics_process` 含子 −4.01 ms/f、`_mv` −60.0%）、O15 空军人口阵营桶与零分配快路（含子 −47.3%；`actor_alive` 去类型简化实测反慢 +6.5% 判退）、O16 增益列表全链路快路（`buff_entries` −21.4%、`_draw_hp_overlay` −1.16 ms/f）。0 报错累计重采样（`native-after-o10` → `native-after-o16`）显示玩法 GDScript 自耗 `91.99 → 82.11 ms/f`（−10.7%）、物理回调均耗 `67.42 → 61.37 ms/step`（−9.0%）；宿主仍有 3 个外部并行 Godot 进程，未作正式有头双档 P95 验收。

[好莱坞开场与后窗逐项优化 HO-01–HO-11](SESSION_2026-11-30_HOLLYWOOD_OPENING_PERF.md)：困难无头背靠背 ABBA 对照：交控单帧由 1× 188.8–224.6 ms／1.5× 187.2–206.8 ms 降至 **1× 97.8–115.1 ms／1.5× 104.2–110.5 ms**；后 3 秒窗 1× 由 11.3–24.8 FPS（P95 105.0–235.3 ms）升至 **30.3–36.0 FPS（P95 74.5–93.0 ms）**，1.5× 由 12.8–17.3 FPS（P95 158.8–204.9 ms）升至 **28.0–33.4 FPS（P95 58.3–86.7 ms）**，实际物理步同步提升；仍未达全画质双档 P95 目标，未做有头验收。

[0.34 十项独立候选（P0 + O1–O10，9 合入 / 1 判退）](SESSION_2026-11-30_PERF_BATCH_O1_O10.md)：无头 1.5× 拆出物理 43.30 / 帧回调 36.07 / 绘制阶段 13.25 ms；完成 P0 电力报错修复与 O1–O10（9 项零差异大减量合入、O2 实测 0 命中判退）。重采样确认拾取 `hit_test` −100%、车队矿点 `is_empty` −83.7%、迷雾侦察覆盖 −79.0%、可见性 `actor_visible_to` −25.4%、属性重算 −33.3%、描边 `eligible` −81.5%。宿主并行引擎高负载下仅计工作量与局部净耗时，未作正式有头双档 P95 验收。

[好莱坞交控尖峰](SESSION_2026-11-30_HOLLYWOOD_OPENING.md)：困难无头交控单帧不再集中造 123 个敌军，剩 13 个盟军单位，最终跳过 252 ms（原 669 ms）；非全画质验收，后窗仍未达标。

[尤复速度 4 双档取证](SESSION_2026-11-30_YURI4_TWO_SPEED.md)：0.34 同逻辑湖岛全画质首测：1× 13.85 FPS / P95 94.17 ms，1.5× 12.81 FPS / P95 104.05 ms，两档未达标。外部引擎审计无异常，但其他宿主 CPU 约 40–45%；以下三档为历史。


[11-30 收工经验与交接](SESSION_2026-11-30_PERFORMANCE_HANDOFF.md)：队列已暂停，R50 仅收齐 3× 原始样本、未验收，2× 无有效样本。续作先冻结当前生产，补三档基线，再按实际调用来源找可减少的整段工作。

[R41–R50 续跑与三档接续](SESSION_2026-11-30_THREE_SPEED_FOLLOWUP.md)：R42–R44 六场及专项已收齐，仅隔离；R45 判退、R46–R48 宿主重叠，R49 起跑。三档基线和候选 2× 补测已串接，尚无 2× 成绩。

[三倍速验收目标](SESSION_2026-11-30_THREE_SPEED_TARGETS.md)：三档分别实测，不换算；旧条目保留其当时口径。

[按来源十项 R41–R50](SESSION_2026-11-30_ORIGIN_TEN_R41_R50.md)：旧 R40 冻结源隔离队列；R42 对照完成不合入，R43 已进正式对照；R41 曾因外部引擎阻塞，移至批尾重试。

[Auto W 扩展卡按需扫描](SESSION_2026-11-30_AUTO_W_CONTACT_DEMAND.md)：Auto W 单独开启取样，实战同输入免去 346 次扫描、判断零差异；原空间快照时点以及施放节奏不变，专项 422/422。未做全画质整帧验收。

[R40 后按来源重采](SESSION_2026-11-30_POST_R40_ORIGINS.md)：迷雾发布、AI、交战同一可见接口分列；两倍率均测到外引擎重叠，诊断只定位。R41 隔离对拍已完成，正式净收益未证，未合入。

[R40 最终验收](SESSION_2026-11-30_R40_FINAL.md)：R40 已验收并合入，累计合入 32 项；最新全画质 3× 13.78／14.01 FPS，1× 21.79 FPS，双目标未达。[R25 收尾与串行接续记录](SESSION_2026-11-30_R25_R40_CHAIN.md)保留过程证据。

[R23–R25 避让续测](SESSION_2026-11-30_R23_R25_TRAFFIC.md)：R23/R24 已合入，累计 18/40；R25 修正隔离探针后已取得有效影子样本，正式验收中。

[R22 避让零／单对象免排序](SESSION_2026-11-29_R22_AVOIDANCE_SINGLE.md)：9,035 次免建排序容器，实战有序对拍零差异；两对 3× 和一对 1× P95/FPS 同向，未达标。累计合入 16/40，R23 已启动。

[R19–R21 交战候选与热点重采](SESSION_2026-11-29_R19_R21_COMBAT.md)：R19/R20 无实际减量，R21 不证净收益，均未合入；双倍速的新调用链已核实，累计仍为 15/40。

[十轮收尾 R15–R18](SESSION_2026-11-29_R15_R18_COMPLETE.md)：R09–R18 已验收 10/10（8 合入、2 判退），累计 15/40；双倍速目标未达。

[R14 与 R15–R18 串行队列](SESSION_2026-11-29_R14_ROLLING_QUEUE.md)：R14 等价减量合入，累计 11/40，本批已验收 6/10；R15 已运行、R16–R18 已串行排入，不当作完成。

[十项连续优化 R09–R18](SESSION_2026-11-29_TEN_R09_R18.md)：R09–R11 合入、R12/R13 判退；后续见上方，未证稳定整帧提速。

[R08 判退、R09 卸矿动画](SESSION_2026-11-29_R08_R09_BUILDING.md)：R08 未证净减量，不合入；R09 同一生产滚动基线已开始实战与帧测，累计已合入 7/40。

[双倍速预算与 R07–R08](SESSION_2026-11-29_DUAL_FPS_R07_R08.md)：3× P95 ≤33.33 ms，1× P95 ≤16.67 ms，各自独立验收。R07 已合入，累计 7/40；1× 无物理步帧 P95 35.22 ms，3× 单步帧物理回调平均 37.33 ms；R08 最终结果见上方。

**调用链取证口径**：按根入口和调用点拆每条父→子边，列出调用量、含子/本层耗时和副作用。共享函数按来源分列、重复或回调再入单列，不把静态引用或单函数排行榜当成完整证据。见 `AGENTS.md`。

[倍速与缓存／R06–R07](SESSION_2026-11-29_CACHE_SPEED_R06_R07.md)：湖岛避让命中 1× 77.5%／3× 56.3%；R06 已合入累计 6/40，R07 验收中。

[40 项连续推进：R05／R06](SESSION_2026-11-29_OPT40_ROLLING.md)：R05 二代计时减量已合入，3× P95 两对略差、FPS 两对略高；R06 独立对照已启动，未计完成。累计 5/40。

[R04 成长状态候选与 3× 主口径](SESSION_2026-11-29_R04_GROWTH_STATE.md)：单步全画质 3× 主验收、1× 同测；已合入，累计 4/40；同次复用成长字典，实战零差异，3× P95 一好一坏，1× 同测单列。

[FPS 优先：正式单步上限与 1× 基线](SESSION_2026-11-29_FPS_FIRST.md)：历史 1× 对照（用户已澄清主验收为 3×，1× 同测单列）。湖岛单步 P95 71.886／69.540 ms，P99 两对改善，物理推进约 0.996–0.997×，未持续 30 FPS。

[R03 流场积分读取复用](SESSION_2026-11-29_R03_FLOW_INTEGRATION.md)：76 次实战扩展零差异，按分支计数少 461,448 次邻格积分读取；3× P95 一好一坏。已合入，累计 3/40。

[补步上限与插值隔离对照](SESSION_2026-11-29_PHYSICS_CATCHUP_CAP.md)：湖岛全画质 3× 双序限 2 步 P95 两对改善，少 3／5 物理步但 FPS 一好一坏，限 1 步实际约 2.67×，关插值未证收益；该实验当时未改正式配置，后续用户决策见上方。旧 `sim` 为迷雾帧钟，补步验收必须单列实际物理步。

[普通移动逐层实测与 R02 帧测](SESSION_2026-11-29_MOVEMENT_CALL_PATHS.md)：450 实际物理步、484 条路径边；普通移动每步含子 3.745 ms，避让名单维护 0.826 ms；21,981 次原生滑移同步触发 22,902 次变换通知，索引与姿态分列。R02 的 3× 正反序一好一坏，R01 独立复验撤回版的 P95 正反序也不一致，均保留。诊断不计作优化。

[40 轮优化开工](SESSION_2026-11-28_OPT_FORTY_START.md)：R01、R02 已独立通过行为/减量并合入，R01 首轮 3× 两对变差；此为开工记录，当前进度见上方最新条目，前批诊断不计算在内。

[滑移整链 15 轮](SESSION_2026-11-28_SLIDE_FIFTEEN.md)：保留位移的 15 个独立计时入口均完成；无位移仅 0.47%，不跳原生滑移。生产零改动。

[移动与单位物理的 20 轮消融](SESSION_2026-11-28_MOVEMENT_TWENTY_ABLATION.md)：20/20 有效、5 场基线；滑移关闭改善复现但仍离持续 30 FPS 有差距。零生产改动，下一刀保留位移拆滑移整链。

[通道复验与单项撤回](SESSION_2026-11-28_PASSAGE_RECHECK.md)：自然 3× 两轮四对 P95 变差；固定步数局部仍更快，整场一好一坏。保守撤回该项，不归因到验算函数。

[通道验算边收边查](SESSION_2026-11-28_PASSAGE_STREAMING.md)：初次合入等价减量，19,524 次对拍一致；后经复验单项撤回。

[普通移动实战归因](SESSION_2026-11-28_ORDER_LIVE_REPATH.md)：实际重找路造成卡路恢复长尾；488 次重算中 407 次产生不同非空路线。两个走线候选零差异但量级低，均未合入。

[交战分支消融](SESSION_2026-11-28_COMBAT_BRANCH_ABLATION.md)：普通移动分支两场均约 16 FPS，基线约 8.5；交战三入口停用后慢帧仍有约 24 ms 物理、26 ms 帧脚本。未改生产，下一刀固定输入拆普通移动。

[函数消融与残余](SESSION_2026-11-28_FUNCTION_ABLATION.md)：单停单位物理 P95 23.51 ms，交战三入口双场约 47 ms，叠加 8.27 ms。仅隔离反事实，不是玩法等价或正式优化；主攻单位物理完整链。

[避让宽名单消费者](SESSION_2026-11-28_TRAFFIC_CONSUMERS.md)：审计真实读表入口；独立细桶排除自身后 25,949 次同集合，但 1,138 次顺序不同，未合入。

[交战移动执行链](SESSION_2026-11-28_MOVE_TOWARD_CHAIN.md)：慢帧避让约 9–10 ms；宽名单重建主要受位移与区域版本驱动，几何前置过滤未证净收益，未合入。

[交战位移与碰撞预扫](SESSION_2026-11-28_COMBAT_SWEEP_TRAVEL.md)：合入无碰撞预扫路径省位移长度计算，专项每侧 1,529/1,529；3× P95 一退一进，未证稳定提速。

[房屋 AI 决策子链](SESSION_2026-11-28_HOUSE_CHAIN_SCORE.md)：慢帧基地管理 8.69 ms；评分字段预取 229 次一致、换序净耗时不稳定，未合入。继续查运营与防御剩余链。

[建筑开火揭露与出厂冷加载](SESSION_2026-11-28_FIRE_REVEAL_AND_SPAWN_COLD.md)：队列图集预载 3× 两对均退；建筑换观察房触发重建时出现 843 个范围外格次变化，不做局部替换。下一项房屋 AI 决策链。

[建筑帧回调整链](SESSION_2026-11-28_BUILDING_PROCESS_CHAIN.md)：慢帧时主要追到开火和出厂生成；普通开火复查影子 406 次一致但量级不足，未合入。

[视野射程查询减量](SESSION_2026-11-28_FOG_VISION_RANGE.md)：已合入，实战省 19,221 次通用射程查询；3× 一好一坏，未证稳定提速。下一轮换建筑帧回调整链。

[迷雾重建子链](SESSION_2026-11-28_FOG_REBUILD_SPLIT.md)：侦察者收集平均 3.94 ms/帧，光栅等待仅 0.005 ms/帧；侦察快照复用 84.2% 且结果相同，但未证净收益，不合入。

[迷雾整链与姿态比较](SESSION_2026-11-28_FOG_CHAIN_AND_POSE_WITNESS.md)：重建 11.03 ms/帧，发布 4.04 ms/帧，上传只占 0.17 ms/帧；姿态比较候选同源零差异但未证净收益，未合入。下一刀拆重建收集、光栅等待与差集写回。

[结构性优化开工：慢帧预算](SESSION_2026-11-28_SIMULATION_KERNEL_BUDGET.md)：六场复验不支持撤回第 10 项；两场诊断确认物理与帧回调均超预算，评分不作为首刀，先拆迷雾整链。

[结构性性能路线](SESSION_2026-11-28_SIMULATION_KERNEL_PLAN.md)：保留战斗更新顺序，以慢帧预算筛选完整计算链；首选隔离验证整段索敌精筛和评分，未实施或测新帧率。

[重新采样后的十项裁决](SESSION_2026-11-28_REHEAT_TEN_ROUNDS.md)：七项等价减量合入，三项未入；42 场独立冻结帧测已补核，未证稳定提速。

[建筑血条矩形复用诊断](SESSION_2026-11-28_RENDER_HP_RECT.md)：默认镜头零命中；全员血条 1,023 次一致但只覆盖轻量几何，未合入。

[开火内部减量](SESSION_2026-11-28_COMBAT_FIRE_INTERNAL.md)：装填前缀判退；幻影技能省 1,133 次无效分派并合入，3× P95 双低但 FPS 不稳定。

[移动与开火验证重叠](SESSION_2026-11-28_COMBAT_MOVE_FIRE_OVERLAP.md)：两窗同目标分别 1,438／1,094 次；复用完整开火资格不可由同帧推出，建筑免疫候选仅 48 次，未合入。

[交战分派：突击队员判定](SESSION_2026-11-28_COMBAT_DISPATCH_COMMANDO.md)：每单位物理回调驱动，非全场合集；实战省 4,123 次内部派发，3× P95 一好一坏。

[十个热点兵种续作：十项裁决](SESSION_2026-11-28_HOT10_CONTINUATION_TEN_ROUNDS.md)：六合入、四项留隔离；逐项帧测，未证明持续 30 FPS。

[十个热点兵种逐项优化计划](HOT10_UNIT_OPTIMIZATION_PLAN.md)：与物理更新同步推进，逐项独立对照。

[十个热点兵种：武器域入口统一存活检查](SESSION_2026-11-28_HOT10_WEAPON_DOMAIN.md)：43,344 次同源零差异，十种实际命中 14,087；一项共用路径已合入，3× P95 两组向好但反序 FPS 退。

[交战与物理同步：地面待机派发](SESSION_2026-11-28_COMBAT_PHYSICS_IDLE.md)：44,396 次原交战调用可旁路、同源零差异；3× P95 一好一坏，未进生产。

[交战十兵种热点与载员开火](SESSION_2026-11-28_COMBAT_HOT10.md)：10 兵种占三个交战入口计时 59.5%，载员开火静态资格合入，86,844 次零差异；两组 3× P95 同向但一组仅约 1 ms，不确认提速。

[TSAlert 架构迁移 04：普通单位属性计算](SESSION_2026-11-28_TSALERT_CORE_MIGRATION_04.md)：212,237 次命中对拍无差异，3× P95 一退一进，未合入；下一项先拆全画质长帧。

[TSAlert 架构迁移 02–03：移动占用与视野格](SESSION_2026-11-28_TSALERT_CORE_MIGRATION_02_03.md)：两项同源行为通过，移动占用两对 3× P95 变差，视野格一好一坏；均未写入生产。

[TSAlert 架构迁移 01：多人局部索敌](SESSION_2026-11-28_TSALERT_CORE_MIGRATION_01.md)：独立实现保序房组空间查询，15,306 次同源对拍无差异；实战少送 556,502 个候选槽，但两组全画质 3× P95 均退约 10%，已回滚。后续逐项拆实体更新和运动占用，保留尤复与扩展玩法语义。

[战斗底层拆分 47–56：十轮及 P95](SESSION_2026-11-28_CORE_SPLIT_TEN_ROUNDS_47_56.md)：三项合入、七项判退，25 场正式有效样本。第51两对向好但负载有差且每帧仍慢，未达到停止条件。

[战斗底层拆分 37–46：连续十轮](SESSION_2026-11-28_CORE_SPLIT_TEN_ROUNDS_37_46.md)：六合入、四判退，36 场正式对照，未达到稳定帧率目标；实战反证不能删除索敌房组筛选。

[战斗底层拆分 27–36：连续十轮](SESSION_2026-11-28_CORE_SPLIT_TEN_ROUNDS_27_36.md)：七项合入、三项判退，42 场正式对照；部分减量确证，未达稳定帧率目标。

[战斗底层拆分 17–26：连续十轮](SESSION_2026-11-28_CORE_SPLIT_TEN_ROUNDS_17_26.md)：十项同源裁决，九项合入、一项判退；54 场正式对照，仍未达到持续 30 FPS。

[战斗底层拆分 16：枪火发布反证与 AI 采购](SESSION_2026-11-28_CORE_SPLIT_STEP16_FOG_AND_PROCUREMENT.md)：实战证明变化格外仍有显隐更新，未改迷雾；采购武器槽同期筛选 31,956→1,032、172 次评分无差异，已合入；3× 两对向好但背景负载差异，未达停止条件，已重采。

[战斗底层拆分 15：空战追击同步复用](SESSION_2026-11-28_CORE_SPLIT_STEP15_AIR_PURSUIT.md)：6,348 次零差异，省 4,003 次武器域复查，保留独立阵营视野，已合入；3× 两对未改善。续采枪火直接发布 38 次，玩家视野总变 520 格，未改迷雾。

[战斗底层拆分 14：索敌追击入口](SESSION_2026-11-28_CORE_SPLIT_STEP14_SCAN_PURSUIT.md)：存档 1 省 4,794 次必拒派发，专项每侧 2,312/2,312，已合入。3× 一对变差、一对基本持平，未证提速；已重采交战及枪火后链。

[战斗底层拆分 13：避让到转向同步候选复用](SESSION_2026-11-28_CORE_SPLIT_STEP13_TURN_QUERY.md)：存档 1 的 779 次复验候选有序结果零差异，已合入；3× 一对 P95 变差、一对基本持平，下一刀转交战完整调用链。

[战斗底层拆分 12：移动地形沿用寻路底表](SESSION_2026-11-28_CORE_SPLIT_STEP12_TERRAIN_ROW.md)：28,636 次地图引用对拍零差异、桥坡与换图回归通过，已合入。3× 两对 P95 向好但 FPS 均回落，未达停止条件。

[战斗底层拆分 11：成长移速同步状态传递](SESSION_2026-11-28_CORE_SPLIT_STEP11_SPEED_STATE.md)：存档 1 的 252,655 次倍率对照零差异，二代分支省约 40,974 次字典操作，已合入；一对干净 3× 向好、反序受干扰，未证稳定提速，转查移动路点链。

[战斗底层拆分 10：成长链下游计时派发](SESSION_2026-11-28_CORE_SPLIT_STEP10_TIMER_DISPATCH.md)：九处同规则计时器批处理，存档 1 少 139,821 次派发、状态零差异；150 项边界及同源专项无新增失败，已合入，正式 P95 被宿主门禁挡下。

[战斗底层拆分 09：属性重算上游归因与成长派发](SESSION_2026-11-28_CORE_SPLIT_STEP09_GROWTH_ROOT.md)：25 万次重算主要来自全员周期入口，85.47% 在未装备被动的单位；一二代成长资格复用 14,990 次零差异、已合入，3× 未证稳定提速。

[战斗底层拆分 08：属性重算调用链](SESSION_2026-11-28_CORE_SPLIT_STEP08_BONUS_CHAIN.md)：存档 1 的 250,301 次攻防移速精确对照零差异、每次少一层调用，已合入；3× P95 一好一坏、未证提速，已重采下一轮热点。

[战斗底层拆分 07：声波空间准入](SESSION_2026-11-28_CORE_SPLIT_STEP07_SONIC_SPATIAL.md)：参考 ts-alert 空间先准入，保留波带、抓握与伤害顺序；旧新 486/486、真实对局 640 脉冲无空间误拒，作为机制复刻合入，P95 未验；已滚动重采成长与移动。

[战斗底层拆分 06：Auto W 隔离与开火后续](SESSION_2026-11-28_CORE_SPLIT_STEP06_AUTO_W_OFF.md)：存档 1 验证自动施放评价 0 次，手动 W 保留；存活复用与开火后声波筛选均留隔离，未证稳定 P95 下降。

[技能、物理与生产计时复验](SESSION_2026-11-28_SKILL_PHYSICS_PRODUCTION.md)：技能归零修订已合入；湖岛无头短窗升频风险筛查不支持把 15 Hz 升到 30/60 Hz，不代表全画质 P95。

[战斗底层拆分 05：磁暴充能查询](SESSION_2026-11-28_CORE_SPLIT_STEP05_TESLA_QUERY.md)：存档 1 的 2,247 次同输入选塔零差异，存活检查 477,731→17；通过 254 项后合入。整帧对照遇外部引擎，未证帧率改善。

[战斗底层拆分 04：索敌评分复用同次测距](SESSION_2026-11-28_CORE_SPLIT_STEP04_TARGET_DISTANCE.md)：真实存档 1 隔离精确兼容后 1,747 次同输入中心距离和评分零差异，已局部合入；未测净 CPU 或整帧 P95，不以隔离兼容替代正式读档修复。

[玩家当前存档 1 复测](SESSION_2026-11-28_PLAYER_SLOT1_RETEST.md)：当前工作区拒绝冷载；兼容旧版用玩家原档副本全画质 3× 实测 7.18 FPS / P95 240.565ms。未改原档，不能用另一隔离档的 18–20 FPS 替代。

[战斗底层拆分 03：集中占用写入与成本转移核查](SESSION_2026-11-28_CORE_SPLIT_STEP03_OCCUPANCY_UPDATE.md)：56,242 次对拍零差异，写入同输入 −36.5%；关联精筛与碰撞豁免未证下降，无外引擎配对 P95 86.875→94.296 ms，未合入。已重采战斗移动/索敌链。

[战斗底层拆分 02：细格占用查询替换试验](SESSION_2026-11-28_CORE_SPLIT_STEP02_FINE_OCCUPANCY.md)：六方实战影子 9,514 次有序候选零差异，对象检查少 47.05%，细格查询与排序抵消减量，反序同输入计时更慢，未合入。

[底层拆分 01 帧率验收与 02 交通链归因](SESSION_2026-11-28_CORE_SPLIT_P95_AND_ATTRIBUTION.md)：隔离全画质 3× ABBA 场均 P95 78.708→85.058 ms，两对变差，未达持续 30 FPS；同档无头单步归因滑移入口 1.707 ms，预扫跳过候选约 83.6%，不直接删除预扫。

[战斗底层拆分 01：候选查询与格版本快照](SESSION_2026-11-28_CORE_SPLIT_STEP01.md)：已合入；六方影子 8,066 次零差异、少走 79,827 格次；未认定净 CPU 或帧率改善。下一步拆索引维护、候选验证和实际扫掠。

[参考 ts-red-alert 重做战斗底层的可行性](SESSION_2026-11-28_TS_RA2_CORE_FEASIBILITY.md)：不搬未授权客户端衍生代码；先重冻 3×，按占用维护、接触查询到扫掠的完整链验证集中式内核，未实施或测新帧率。

[尤复格网与寻路兼容核查](SESSION_2026-11-28_NATIVE_PATH_COMPATIBILITY.md)：原版地图的寻路格默认对齐导入格；区分派生通行数据、临时障碍复制、实际搜路与持续避让，当前耗时待拆。

[新十轮 R02–R10：滚动验证](SESSION_2026-11-28_LOGIC_TEN_R02_R10.md)：R02 解锁状态与 R03 AI 选址已按实战减量合入；后续隔离轮次串行运行，状态以原始日志和交接表为准，当前隔离档不替代旧存档 1。

[新十轮 R01–R10：当前基线与开工](SESSION_2026-11-27_LOGIC_TEN_START.md)：R01 路线拉直证明已合入，省 2,242 次重复走线、保留强制回退验证；R02 解锁引导同步状态复用已排队。旧存档 1 未可载，隔离新档结果仅诊断。

[3× 新十轮 C08–C10：隔离验证、不合入](SESSION_2026-11-27_3X_BUDGET_C08_C10_NO_MERGE.md)：含 C01–C07 的共同冻结基线，三项均完成专项、实战对拍和 3× ABBA；C08 两对变慢，C09 一好一坏，C10 两对向好但未证局部净收益。10/10 已评估，仍只合入 7 项。

[3× 新十轮 C07：碰撞例外活体判断](SESSION_2026-11-27_3X_BUDGET_C07.md)：7/10 已合入；少 16,055 次通用活体调用、1,129 项通过；独立 3× P95 一坏一好，1×只作参考。启用单项滚动基线。

[3× 新十轮 C02–C06](SESSION_2026-11-27_3X_BUDGET_C02_C06.md)：本次五项实战调用减量、897 项通过，累计 6/10 合入；无外引擎 ABBA 291.075/265.639/314.347/287.847ms，一好一坏，无整帧改善证据。

[新十轮 3× 帧预算与 C01](SESSION_2026-11-27_3X_BUDGET_BATCH_C01.md)：1/10 合入；当前物理 40.730ms/步，97/123 帧堆3–5步；追踪少 60,841 次 alive 包装、707 项通过。30 FPS/16ms 未达。

[A1 双榜累计 Release P95](SESSION_2026-11-27_A1_EDGE_FINAL_P95.md)：无外引擎 ABBA 332.148/285.541/307.839/311.229ms；两版场均 P95 321.689→296.690ms（−7.77%），两对均向好但幅度/背景负载不同；未达 16ms。

[A1 双榜 C07–C10](SESSION_2026-11-27_A1_EDGE_C07_C10.md)：10 项均已取证，6 合入、3 判退、1 待图形；C08 枪火揭雾 1,843 次对拍、1,875 项通过；累计 A/B 已冻结，外部打包导入阻断 P95。

[A1 双榜 C04–C06](SESSION_2026-11-27_A1_EDGE_C04_C06.md)：6/10 已评估，5 合入、1 判退；远征系数少 42,215 次、载员武器少重新解析 1,606 次，安全移动候选无净减量证据。

[A1 双榜 C03：同次让行复用配对判断](SESSION_2026-11-27_A1_EDGE_C03_YIELD_PAIR.md)：3/10 已合入；实战少重查 3,888 次，0 差异，组合穿行 872 项通过，未验净 CPU/P95。

[A1 双榜 C02：武器域与可见性复用水下类型](SESSION_2026-11-27_A1_EDGE_C02_NAVAL_VISIBILITY.md)：2/10 已合入；44,278 次同输入潜航值零差异，免重复类型查询，893 项通过，未验净 CPU/P95。

[攻击移动下令与接敌续查](SESSION_2026-11-27_ATTACK_MOVE_FOLLOWUP.md)：160 辆同步下令约 −14%，原逐车终点/路径一致；接敌指令线可见性 7,788→976、避让少构建 385 条候选，未证整段或整帧收益。

[Ctrl＋右键攻击移动索敌](SESSION_2026-11-27_ATTACK_MOVE_STUTTER.md)：已合入，仅跳过不可能胜出的射程外移动目标，6,440 次逐次目标一致，内层武器域检查 −36.5%，夹具同步扫描中位 −30.6%，未验玩家对局和有头 P95。

[A1 调用边与独占双排名](SESSION_2026-11-27_A1_EDGE_TOP10.md)：375 条实测边，十个独立候选；新批 C01 合入，装配武器专属判断少 177,699 次，720 项通过，余九项未实现，未验 P95。

[A1 现有敌对组反查空间](SESSION_2026-11-27_A1_TARGET_GROUP_FIRST.md)：13,235 次查询无一次全组更小；全组条目约 8.89 倍，判退，不改生产。

[A1 空间格×房色索引](SESSION_2026-11-27_A1_HOUSE_SPATIAL_INDEX.md)：两版 26,120 次有序查询零差异，成员访问确减；含桶维护诊断 295.682→304.485 / 260.302→260.945ms，不合入。

[A1 索敌前置筛选](SESSION_2026-11-27_A1_TARGET_GROUP_LOOKUP.md)：13,046 次有序对拍零差异；后续候选 409,613→26,277，但敌对过滤仅移位，未合入。下一刀格×房色按需取桶。

[A1 重采样与移动敌我查询](SESSION_2026-11-27_A1_TRAFFIC_RELATION.md)：已合入；真实近邻 13,392 次同输入零差异，敌我查询 20,057→13,388；未验净 CPU/P95。

[前十调用优化累计 P95](SESSION_2026-11-27_TOP10_AGGREGATE_P95.md)：同源 1644 项、仅三个优化脚本；A1 318.917 ms 无外引擎，B1 344.635 ms 与重跑 A1 336.581 ms 均采中并发；无有效 ABBA，未改生产。

[苏军 07 未攻击有头观察](SESSION_2026-11-27_SOV07_WINDOW_FRAME.md)：90.39 秒 8 个 ≥50 ms 慢帧，最慢 59.23 ms，最低两秒窗 62.42 FPS；未复现持续 20 FPS，未截图、未改生产。

[苏军 07 未攻击仍卡顿](SESSION_2026-11-27_SOV07_UNTOUCHED_FRAME.md)：两次真实战场无攻击无头复测，信标全存活仍有 132 个 ≥50 ms 慢帧，其中 127 个已计物理占不到一半；未复现持续数秒 20 FPS，无生产改动。

[C10 碾压内外层与本批收尾](SESSION_2026-11-27_TOP10_CALLS_C10.md)：10/10 已评估，9 项有合入、1 判退；本项外层少 112,666 次、内层少 42,072 次，318 项通过；C08 内层图形待验，未测整批 P95。

[C09 枪火即时揭雾](SESSION_2026-11-27_TOP10_CALLS_C09.md)：已合入，9/10 已评估；外层少 704 次敞顶判断，内层少两组各 108 次，2,164 项通过，未验 P95。

[苏军 07 偶发掉到 20 FPS：首轮排查](SESSION_2026-11-27_SOV07_FRAME_DROP.md)：盟军信标交接同步用时 85.50 / 104.88 ms，复现一次性尖峰；持续掉帧原因待定位，未改生产。
[C08 重绘与 C06 收尾](SESSION_2026-11-27_TOP10_CALLS_C08.md)：C06 长交通 52 项 A/B 完全一致，已合；C08 外层实战少 1,094 次并合入、内层空调用 30,824 次待图形专项；累计 8 项已评估。

[前十热点减调用：C07 开火就绪](SESSION_2026-11-27_TOP10_CALLS_C07.md)：已合入，6 项完成评估、5 合入、1 判退；外围少 438 次、内层两种专属查询各至少少 10,095 次，1,105 项通过。真实减工作且无新增回归即可合，未证耗时不得宣称提速。

[前十热点减调用：C06 移动内外层](SESSION_2026-11-27_TOP10_CALLS_C06.md)：候选待验、未合入；隔离实战外层少两组各 6,031 次、内层少 275 次。[固定步数净边界补测](SESSION_2026-11-27_TOP10_CALLS_C06_NET.md) 两对向好，但有外引擎、轨迹不同；长交通重叠待 A/B 核对。

[前十热点减调用：C05 主单位射击外围准入](SESSION_2026-11-27_TOP10_CALLS_C05.md)：5/10 已评估、4 合入；同输入主单位射击外围 115,205→19,139，子步少 45,971 次非鲍里斯空袭判定；2,161 项通过，未验 P95。

[前十热点减调用：C04 乘员同目标二次校验](SESSION_2026-11-27_TOP10_CALLS_C04.md)：4/10 完成评估，3 合入、1 判退；乘员决策 14,187 次只命中一次，未改生产。

[前十热点减调用：C03 属性重算复用电击减速](SESSION_2026-11-27_TOP10_CALLS_C03.md)：3/10 已合入；不改变发布时点，避免飞机重走增益数组；743 项通过、游隼一项基线同败，混合夹具 −7.5%，未验整帧。

[前十热点减调用：C02 神盾巡洋舰目标域](SESSION_2026-11-27_TOP10_CALLS_C02.md)：2/10 已合入；实战 964 次提前拒绝逐项零差异，专项 235 项通过，完整扫描夹具 −30.5%，未验整帧 P95。

[前十热点减调用：C01 战斗执行射程](SESSION_2026-11-27_TOP10_CALLS_C01.md)：当前冻结版重排；1/10 已合入，9 未完成。实战 3524→808 次通用射程调用，逐值零差异；1318 项专项通过，未验净 CPU / P95。

[驱逐舰索敌武器解析移到距离门槛之后](SESSION_2026-11-27_DEST_SCAN_WEAPON_GATE.md)：已合入。实战少 24,792 次解析、24,984 个射程零差异，专项完整扫描 −21.8%；实战有外引擎并发，未验 P95。继续拆域判断。

[索敌逐候选射程减调用](SESSION_2026-11-27_TARGET_COMMAND_RANGE.md)：已合入。岛屿档 27,327 次通用射程中 26,455 次直读零差异（驱逐舰 23,514），同步完整扫描夹具中位 −9.0%，未验整帧 P95。后续看驱逐舰入围候选和武器解析。

[索敌入口调用漏斗](SESSION_2026-11-27_TARGET_CALL_FUNNEL.md)：59,001 次入口，13,490 次实际枚举、490,271 个候选；用户允许带负载查调用量，不拿次数代替净 CPU 或 P95。优先拆逐候选射程调用。本页亦记录成长 ABBA：无外部引擎但背景 CPU 29–35%，平均 P95 391.471→399.773ms，未证收益；本轮未改生产。

[成长优化发布版 P95 补测预检](SESSION_2026-11-27_GROWTH_P95_PREFLIGHT.md)：用户已确认补测；A/B 各 1,640 项指纹无漂移，两版存档、Release 和定时保存隔离核验通过。玩家版仍在运行，未启动采样；退出后重查并跑 ABBA。

[可见建筑整套剪影复用](SESSION_2026-11-27_FOG_FULL_POSE_WITNESS.md)：岛屿档逐 ID，实时核对当前主体/图层/帧，3899/5300 次复用，零姿态差异；四对固定发布均缩短；已合入，生产实测 17,400 次姿态零差异、142 项迷雾回归通过，未验整帧 P95。

[普通建筑剪影图层预解析](SESSION_2026-11-27_FOG_SHP_GEOMETRY_DECODE.md)：经用户批准合入；2088 组姿态无差异，合入后 128 项迷雾回归通过，岛屿档 97 份剪影匹配。图层重放约省 0.065ms/发布，完整发布未见稳定收益。

[建筑剪影围墙接边](SESSION_2026-11-27_FOG_WALL_OBSERVATION.md)：同岛屿快档固定发布，完整剪影记录一致；围墙子段缩短，完整发布反序一好一坏，未合入。

[建筑血条重绘拆分候选](SESSION_2026-11-27_BUILDING_HEALTH_REDRAW_CANDIDATE.md)：同岛屿快速档，300固定帧真实楼体绘制 4385→3235，双方24项与状态摘要一致；CPU反序不一致，未合入。

[战场血条批绘制去重](SESSION_2026-11-27_WORLD_HEALTH_BATCH.md)：逐帧照常，跳过相同槽数据重复提交；14,561 项无头回归通过，128 条局部无头基准 0.139–0.149→0.081–0.128 ms（按场景）。不代表整帧 P95，不恢复全局优化批次。

[快速档：可见建筑与迷雾卡帧诊断](SESSION_2026-11-27_QUICK_SAVE_FOG_DIAGNOSIS.md)：岛屿档实证实时建筑绘制与可见敌楼剪影重复构建；现场另有 710–804ms 同帧存档长停。仅诊断，不恢复优化批次。

[持续心控弧线局部优化](SESSION_2026-11-27_MIND_LINK_DRAW_COST.md)：不降刷新，绘制数据构造约 -47%，1301 组零差异、战场 18/18；未测整帧 P95，不恢复全局优化批次。

**性能优化暂停（2026-11-27）：** [收尾合入与复工入口](SESSION_2026-11-27_PERFORMANCE_PAUSE.md)。按用户新门槛，#04–#06 改为只借有效房色索引、脏时照旧，不增加上游重建；7,918 次同输入零差异，建筑循环 113,449→18,606，合入后 1,465 项通过。#03 保留；未证新增净 CPU/P95。等用户明确恢复，不启动下一批。

**有效优化续批：10/10 已验证、1 合入、0 整帧 P95 通过。** [11-27 #03 合入、#04–#10 与无插桩 P95](SESSION_2026-11-27_EFFECTIVE_EXIT_MERGE_04_10.md)｜[原 #01–#03](SESSION_2026-11-26_EFFECTIVE_NEXT_01_03.md)。用户批准出厂阻塞点网格下标，合入后281项通过；最终 P95 146.147/147.314/133.543/130.518ms（ABBA，四场均外引擎重叠）。余七项未达合入门槛。

**新一批独立候选：10/10 完成，0 合入。** [#03–#10 与 #06 无插桩 P95](SESSION_2026-11-26_NEW10_C03_C10_FINISH.md)：#06 预算局部向好但 P95 一好一坏且外引擎重叠，不宣称整帧收益。｜ [#02 建筑视野合成裁剪](SESSION_2026-11-26_NEW10_C02_FOUNDATION_BOUNDS.md)（450次逐字节0差异，子段约减半但整段未缩短）｜ [当前 P95 与 #01](SESSION_2026-11-26_NEW10_P95_START.md)。无插桩 P95 136.367/140.872ms，两场有外引擎；延迟解析普通武器7544次0差异，但战斗回调未省时，判退。

**十个独立候选：10/10 完成实现、行为对照与耗时测量，0 合入。** [#01–#02 迷雾](SESSION_2026-11-26_VALID_CANDIDATES_01_02.md)｜[#03–#10 逐项裁决](SESSION_2026-11-26_VALID_CANDIDATES_03_10.md)。同输入结果零差异，但未证常态净收益；不把微小边界改写继续列为重点。

**批量优化计数（用户纠偏）：** “N 轮优化”指 N 个独立、实际实现并完成行为与耗时验证的热点逻辑候选，不是 N 场测试。采样、同场对拍、ABBA、重复测量和 P95 验收只算验证环节，不另计轮次。按候选报告通过、合入、判退及未完成；未通过不能称有效提速。第五批实际只有 1 个候选，0 个通过 P95；其“十轮”为运行次数，不能抵作用户要求的十个候选。

**第五批十轮与无插桩 P95：** [诊断、出厂候选、正式图形 ABBA](SESSION_2026-11-26_BATCH5_P95_GATE.md)。当前版 P95 136.495/137.889ms，候选159.753/133.962ms，两对分歧，四场未检出外部引擎但负载仍有差异。候选未合入，16ms未达；转回战斗/迷雾大热点。

**五轮追补：** [路线重算与建筑剪影](SESSION_2026-11-26_FIVE_ROUTE_FOG_FOLLOWUP.md)。路线拒绝主要是终点不同或真相交，转向真实重算约0.20–0.21ms/步；剪影候选5531次0差异、2541命中，但按次未有收益，未合入。

**第四批十轮，出厂空间换时间已合入：** [几何表与实时网格见证](SESSION_2026-11-26_EXIT_WITNESS_BATCH4.md)。候选拒绝78,081个来自网格、仅46个来自活体；最终1018次出口0差异，完整出口检查约8–10万→约1200–1300，局部0.65–0.76→0.15–0.17ms/步（含插桩），合入155项通过。下一步先重排行为热点，不加重试冷却；正式P95未验收。

**性能技能与第三批十轮：** 已安装 `irontide-performance`（使用本索引与 `../tools/PERFORMANCE.md` 保存历轮正本）。[十轮执行与出厂归因](SESSION_2026-11-26_PERFORMANCE_SKILL_BATCH3.md)：两个隔离小候选未推广；第十轮 1,473 次出口搜索中 1,308 次失败全部来自三座建筑。下一步逐点区分地形与动态堵塞，不先加冷却。

**第二批十轮优化：** [生产前置与转向（2026-11-26）](SESSION_2026-11-26_TEN_OPTIMIZATION_BATCH2.md)。实时见证建筑合入，2775次0差异、前置约0.20–0.22→0.11–0.12ms/步；合入30022项通过。转向推迟开方未获稳定收益、未合入。不宣称P95。

**十轮热点诊断：** [耗时排序、视野候选与出兵下钻](SESSION_2026-11-26_TEN_HOTSPOT_ROUNDS.md)。10场诊断完成（8场未检外引擎），未声称十项优化。迷雾重建7.72、出兵队列2.23ms/步；视野同步复用95970次0差异，但净耗时未证，未合入。

**迷雾发布快路径未合入：** [建筑可见性与记忆耗时](SESSION_2026-11-26_FOG_PUBLISH_FAST.md)。51,918次对拍零差异但发布耗时ABBA一好一坏；建筑记忆 `observe` 稳定占0.50–0.56ms/步，下一刀先查剪影姿态的真实重复。

**可见性入口归因与友军描边已合入：** [上游简化和计时](SESSION_2026-11-26_VISIBILITY_CALLERS_OUTLINE.md)。友军描边已知友军/活体仅需排除载员，70529次0差异、317回归；无外引擎反序对0.603→0.413ms/步（含量测边界）。下一刀查迷雾发布/小地图的同步重复，不用上一发布的 actor.visible。

**武器域与可见性热点下钻：** [18点与可见性 ABBA（2026-11-26）](SESSION_2026-11-26_WEAPON_DOMAIN_VISIBILITY.md)。可见性全入口 3.142ms/步，候选462259次0差异、按次两对约−8%、341项行为通过，但四场外引擎重叠且收益小，未合入。后续重点查可见性上游重复请求和域判断余量。

**先按函数耗时定位热点（用户纠偏）：** [重采样与 AI 下钻（2026-11-26）](SESSION_2026-11-26_HOTSPOT_TIME_FIRST.md)。访问量只解释工作，不能代替收益。两场重测战斗9.1–9.3ms/步、迷雾重建6.2–6.5ms/步；AI建筑候选−40.6%但单次合法性耗时未证下降，未合入。优先战斗→武器目标域判断。

**差集掩码搜索缩域已合入：** [实际写入字节范围（2026-11-26）](SESSION_2026-11-26_FOG_MASK_BOUNDS.md)。458张掩码有序结果零差异，搜索跨度−46.51%，1096项通过。整图分配与取数据仍保留，净CPU/P95尚未验收。

**离开视野差集上游已合入：** [同点扩张与行循环（2026-11-26）](SESSION_2026-11-26_FOG_VACATED_UPSTREAM.md)。约47.6万行不再重复读坐标/半径或算平方；同点扩张跳过5次，1096项通过。下一刀量非空差集与逐队掩码扫描，净CPU/P95未验收。

**迷雾掩码共享判退：** [写入隔离与等价比较归因（2026-11-26）](SESSION_2026-11-26_FOG_MASK_ALIAS.md)。Godot 实测同一 PackedByteArray 赋给两观察者会串写，继续独立复制。1,853次表比较累计145.793ms，437次 `duplicate()` 调用计时约0.249ms；优先审等价证明或视野差集上游，不推广共享掩码。

**迷雾到期取消整表键快照已合入：** [格级归因与回归（2026-11-26）](SESSION_2026-11-26_FOG_EXPIRY_SCAN.md)。235次到期处理中共享表约149万键不再复制，只保留约7.7万真正到期键；5205项通过。离开视野写入99.98%真实延长期限，不能直接跳过。净CPU/P95未验收。

**常态热点重采样与迷雾优化已合入：** [枪火揭露到期的同队视野证明（2026-11-26）](SESSION_2026-11-26_FOG_TEAM_REFRESH.md)。新兼容 checkpoint 307单位/179建筑；迷雾热点主要在重建和枪火到期。仅同次到期处理中按整数队伍共用侦察源，321次0差异、全场对象访问−12.85%、724项专项通过。净CPU/P95未验收；下一刀量视野租约到期及离开视野的格级工作。

**避让按行裁格：** [区间裁剪试验（2026-11-26）](SESSION_2026-11-26_AVOIDANCE_ROW_GATE.md)。9,209 次有序桶零差异，查表 −19.88%、非空桶复核 −8.25%，同场两种顺序均未测得提速，未合入。原 Slot1 在当前规则数据下不兼容，本次用上一版兼容冻结副本重放。

**避让借桶已合入：** [正式回归与格级准入试验（2026-11-26）](SESSION_2026-11-26_AVOIDANCE_BUCKET_MERGE_CELL_GATE.md)。借桶临时写入 −41.1%，交通邻域1571项通过，桥无新增失败。格级先筛后查表 −20.88% 字典查找，但对空格新增几何，保持隔离；下一步按行缩窄待查格。

**避让上游借桶：** [省中间数组与独立 ABBA（2026-11-26）](SESSION_2026-11-26_AVOIDANCE_BUCKET_REFS.md)。17,177 次精确记录零差异；33,765 个成员拷贝改为 19,886 个桶引用，成员遍历不减。两对计时同向但全部有外部引擎且 B 负载较低，未证净收益、未合入。

**避让布局与上游取桶复核：** [扁平记录与无车道路径（2026-11-26）](SESSION_2026-11-26_AVOIDANCE_FLAT_AND_UPSTREAM.md)。两种候选输出零差异但耗时受执行先后影响，未合入。用户要求每轮顺手寻找上游减量；下一刀量能否省掉命中细桶成员的中间汇总，再做独立对照。

**避让净成本验收：** [固定步数与图形 ABBA（2026-11-26）](SESSION_2026-11-26_AVOIDANCE_NET_VALIDATION.md)。首对不含外部引擎的避让＋细桶维护 4.479→4.519 ms/步：现版排序和下游更轻，候选构造抵消节省。图形未获同负载有效对照，不宣称 P95 变化；下一刀验证候选记录构造，不改正式规则。

**避让精确候选已合入：** [近身重叠圆与前方短车道（2026-11-26）](SESSION_2026-11-26_AVOIDANCE_EXACT_GATE.md)。在细桶之上只把精确通过者交给避让策略，主循环 73,872→27,106，身份、顺序和几何参数零差异；净 CPU/常态 P95 尚未测。

**正式合入：** [拥堵窄查询及避让细桶（2026-11-26）](SESSION_2026-11-26_AVOIDANCE_FINE_MERGE.md)。避让主循环成员访问 −59.33%，加计细桶成员访问仍 −5.30%，有序精确候选零差异；两项已合入。索引维护等净 CPU 和常态 P95 收益尚未验收。以下旧页的「未合入」是当轮历史状态。

**避让候选下钻：** [重建转移与候选淘汰（2026-11-26）](SESSION_2026-11-26_AVOIDANCE_REBUILD_FUNNEL.md)。避让接走重建，但全入口重建少 5.7%；避让实际访问的候选 85.4% 被几何淘汰。合并单位名单/版本走格 14,047 次顺序/版本零差异，局部计时随先后顺序翻转，未合入。下一刀针对近身重叠圆与前方车道的实际候选输入。

**拥堵缩域固定步对照：** [成本转移（2026-11-26）](SESSION_2026-11-26_CONGESTION_FIXED_WORKLOAD.md)。查询半径收窄是逻辑优化；实际宽名单调用 −18.4%、区域校验 −36.4%，但避让承接了大部分局部省时，四入口净耗时未证实。保留隔离候选，下一刀查避让入口的查询与重建。

**优化原则（用户要求）：** 沿热点逐层下钻，量每个函数的输入、产出和淘汰原因；下层候选过多时，优先检查上层筛选，不只做末端微优化。筛选必须验证行为、顺序（会影响结果时）和净成本。

**最近下钻：** [拥堵检测窄查询（2026-11-26）](SESSION_2026-11-26_CONGESTION_NARROW_GATE.md)。旧拥堵分支为布尔结果维护避让宽名单；18,593 次影子零差异，但窄半径在粗桶中实际多走 29.0% 候选。候选专项通过、整帧证据未闭合，未合入。续作需量开销是否转移给后续避让。

**最新常态 P95 复测：** [移动与碰撞调用链（2026-11-26）](SESSION_2026-11-26_CURRENT_MOVEMENT_P95.md)。两场无插桩 P95 271.179 / 329.008 ms，均有外部引擎重叠。两场诊断确认实际例外增删很轻，下一轮优先细分 `LocalTraffic.ensure_candidates` 的候选校验和重建，不改桥层安全规则。

**近期工作接手入口：** [2026-11-26 性能优化合并交接](SESSION_2026-11-26_P95_OPTIMIZATION_HANDOFF.md)，含最新带负载 P95、正式工作区改动、热点调用链、已判退候选和下一步。下方为各轮历史与专题记录。

邻居候选已改整场复用、变化失效并合入；2079专项通过，桥梁与基线相同8条失败。按用户允许并行的新口径，查询重建/逻辑步下降56.7%，命中率74.1%；新增检查成本仍高，未证实总CPU或P95改善。[最新整场缓存记录](SESSION_2026-11-26_BATTLE_LIFETIME_TRAFFIC_CACHE.md)。此前两帧待办由此替代。

邻居候选2逻辑帧缓存已在隔离副本实施，1999条专项通过；桥梁104条保留与基线相同8失败。有效基线P95为267.166/286.729ms，候选仅一场267.945ms，另两场因其它Godot并发排除；尚未验收收益、未合入。整场缓存是用户允许的方向，尚未实测。[恢复实施与验收](SESSION_2026-11-26_TRAFFIC_FRAME_CACHE_PENDING.md)。

本轮仅测量与下钻：存档1两场有效3×整帧P95为229.076 / 226.074ms，均值227.575ms；四组诊断覆盖主要函数、14阶段和资源尖峰，每项提供两种候选。结果绑定冻结快照，收尾有其它工作光标改动，未实施优化。[完整分析与边界](SESSION_2026-11-26_SLOT1_P95_HOTSPOT_ANALYSIS.md)。


## 当前目标与优化方式（2026-11-24）

最终目标是正常六家对战的完整图形帧达到 **16 ms**。沿用当前验收口径，用存档 1 的 3× 整帧 P95 衡量距目标多远；同时看 P99、超过 16 ms 的帧比例；1× 平均 FPS 只保留历史记录。渲染、寻路、目标、移动、战斗、迷雾、后勤和 AI 都可以用空间换时间。下文 11 月 19 日的 16.67 ms 是当时的 60 FPS 换算，当前按 16 ms 记。

- **对照尤复决策。** 每个热点先查尤复在相应任务中何时启动检查、按什么间隔复查、哪些事件会提前唤醒。允许拉长间隔和扩大缓存。记录所依据的原版规则、Iron Tide 的模拟时间换算、最迟响应、失效条件及实测毫秒；原版没有对应扩展技能时标明借鉴的机制。
- **选热点。** 从慢帧 Top 10 入手，按可能省下的毫秒排优先级。记录每个慢帧赶了多少物理步、每步调用几次、单次耗时和父函数总耗时，父子项分别计。渲染同时查看主线程提交与 GPU 耗时。
- **预计算与共享。** 兵种规则、武器参数、地图通行信息和桥面格子适合预计算；同类单位共享只读表。动画帧、朝向、图层组合和静态地形块可缓存，外观或块内容变化时局部重建。
- **缩小查询与失效范围。** 寻路可复用通行区、共享目的地的路径场；选敌、避让、碰撞先查空间索引，再对候选做实时精确判定。跨格、移除、桥面变化、换阵营和读档怎样更新索引，要和查询一起计时。
- **按需更新与调用上限。** 有消费者才算，依赖变化才重算。可延迟的选敌、重寻路和 AI 轮询按单位设上限、错峰执行，并用全帧预算防止集体刷新；上限按各自的调用分布和允许响应延迟来定。死亡、命令变更、路径失效等关键事件按玩法需要即时处理。检验实际模拟推进、射击时序和 AI 响应。
- **核算缓存净收益。** 记录缓存条目、峰值内存、命中率、建表及失效重建耗时，同时测暖缓存和集中失效的慢帧。用固定输入核对结果及父函数耗时，再看无插桩整帧。
- **缓存时钟。** 战斗中的查询缓存按逻辑帧到期，涉及实时状态或空间索引时仍须保留事件失效。玩法持续时间、界面交互和性能计时按各自用途处理，其他缓存逐项验证。
- **逐轮推进。** A 始终取上次成功合入的完整源码和留存成绩，B 在 A 上累加。自 2026-11-26 起，使用 Godot 性能优化技能按慢帧内实际耗时毫秒排序，调用次数仅解释工作量。可对照网页红警实际源码。存档 1 两场空档 3× 的整帧 P95 最好值、均值均改善且行为对账通过才保留；取消 1× 采样及验收门槛。带负载成绩单列。每步记录改动、证据、净收益、新热点与退步原因；证据不足时标出未解释部分。

邻居缓存按逻辑帧到期与扫掠查询已组合实测。同期 3× P95 均值 423.009 → 332.016 ms，留存基线 255.650 ms，候选留在隔离副本。[验证与裁决](SESSION_2026-11-26_SLOT1_TRAFFIC_SWEEP.md)

已保留交战射程优化。3× 六家存档同期 P95 均值 291.358 → 255.650 ms，后台负载亦降低。交战入口含子调用的分段均值 36.973 → 35.752 µs/次，926 项回归通过。[交战射程专项](SESSION_2026-11-26_SLOT1_COMBAT_RANGE.md)

前十热点逐项验证完成。三个候选通过初筛，累加版交错复测 P95 均值 249.938 ms，原基线 223.049 ms，已撤回本批源码改动。[逐项结果与证据](SESSION_2026-11-26_SLOT1_HOT10_RESULTS.md)

武器目标域规则预计算通过 2538 项行为回归。3× 存档 1 候选 P95 最好值 / 均值为 256.441 / 283.024 ms，同期基线为 249.579 / 257.349 ms，候选判退。另两场移动诊断确认碰撞豁免查询含子调用为 4.97–5.29 ms/慢帧，其中原生预扫 1.71 ms、候选查询与遍历共 1.33 ms。详见 [目标域与移动专项](SESSION_2026-11-26_SLOT1_DOMAIN_RULES.md)。

索敌距离复用候选判退。存档 1 两场通过外部引擎审计的 3× 整帧 P95 为 363.700 / 353.856 ms，留存属性重算基线为 289.585 / 273.356 ms。同期基线因其他 Godot 验证同时运行而作废，无法将差异归因于候选。详见 [候选与测量记录](SESSION_2026-11-26_SLOT1_SCAN_REUSE.md)。

0.32 单位属性重算专项，候选两场 3× P95 均值 281.471 ms。候选已保留，1× 不参与裁决。[属性行为与整帧复测](SESSION_2026-11-26_SLOT1_BONUS.md)。

本批三轮已暂停，完成两轮，索敌距离复用与突击队爆破分派均因两场均值上升而判退。第三轮仅有受并发干扰的诊断。[两轮成绩、第三轮停点](SESSION_2026-11-26_SLOT1_THREE_ROUNDS_PAUSED.md)。

**11 月 26 日已补测。** DMISL 俯仰缓存两场空档 3× P95 均值 209.633 ms，较基线 150.955 ms 退步，已判退。0.32 谭雅单页冷绘制 12.731 ms，现有预热完成后 0.101 ms。当前 0.32 六家基线已用同载荷夹具复测，3× P95 均值 307.082 ms。驱逐舰专用过滤候选两场均值 307.394 ms，本轮未合入。[实验、输入和当前状态](SESSION_2026-11-26_SLOT1_GODOT.md)。

武装直升机已部署时复用整机绘制。独立诊断实际绘制 38.71 → 18.24 次/模拟秒；88 帧对照有 49 帧复用，像素与边界一致。正式空档 3× 正序 / 反序 224.825 / 259.417 ms，最好 224.825 ms，两场均值 242.121 ms（A 150.955 ms）。3× 未通过，跳过 1×。未合入，保留攻击光标版 A。下一项 DMISL 的俯仰变换与普通精灵提交。[分层、正式状态及热点前十](SESSION_2026-11-24_SLOT1_SCHP_FACING.md)。

扩展状态世界绘制未合入。按兵种及状态对齐的入口 2.980 → 1.107 µs/次；存档 1 空档 3× 正序 141.041 → 187.956 ms，反序 160.868 → 254.091 ms，跳过 1×。下一绘制热点为 SCHP 朝向变化触发的机体重绘。[对齐、逐像素、前十与重绘来源](SESSION_2026-11-24_SLOT1_EXPANSION_OVERLAY.md)。

单位状态层省去空抓附节点和建筑文字检查。空档存档 1 正序 / 反序 240.686 / 211.460 ms，P95 两场均值 226.073 ms。A 为 141.041 / 160.868 ms，均值 150.955 ms。两场均退步，跳过 1×，未合入。 [附加层输出、像素复核与慢帧前十](SESSION_2026-11-24_SLOT1_POST_BODY.md)。

步兵 Guard 按需取帧。空档存档 1 正序 / 反序 233.222 / 185.690 ms，P95 两场均值 209.456 ms。A 为 141.041 / 160.868 ms，均值 150.955 ms。两场均退步，跳过 1×，未合入。 [选帧覆盖次数、回退验证和整帧测量](SESSION_2026-11-24_SLOT1_GUARD_FRAME.md)。

E2 重复帧 blit 候选未合入。空档存档 1 正/反序 140.620 / 168.648 ms，均值 154.634 ms，跳过 1×。[E2 分动作、贴图提交与正式对照](SESSION_2026-11-24_SLOT1_E2_POSE.md)。

存档 1 绘制前十中优先处理幻影坦克显形车体。先前带负载 3× 正/反序 238.250 / 207.825 ms；现已补测空档 196.559 / 188.243 ms，未合入，跳过 1×。[绘制前十与幻影坦克专项](SESSION_2026-11-24_SLOT1_DRAW_TOP10.md)。

夜枭完全展开时分层复用。存档 1 正式 3× 两场 P95 均值 150.955 → 191.639 ms，未合入，跳过 1×。下一轮查普通精灵重复重绘。[夜枭分层、逐像素对照与慢帧前十](SESSION_2026-11-24_SLOT1_NIGHT_LAYERS.md)。

尤复普通索敌 27～29 逻辑帧候选未合入。存档 1 正/反序 3× P95 194.996 / 206.731 ms，均值 200.863 ms。已跳过 1×。 [原版计时器与实弹复核](SESSION_2026-11-24_SLOT1_MOVING_FIRE.md)。

移动交火候选未合入。存档 1 3× 正反序 P95 189.586 / 200.317 ms，两场均值 194.952 ms。已跳过 1×。 [移动中实弹、正式 P95 与慢帧前十](SESSION_2026-11-24_SLOT1_MOVING_FIRE.md)。

五个电脑阵营普通单位自动索敌 27～29 规则帧候选未合入。存档 1 两场 3× P95 均值 150.955 → 191.600 ms，最好值 141.041 → 186.541 ms。按约定跳过 1×。 [AI 首次发现、实弹与慢帧前十](SESSION_2026-11-24_SLOT1_AI_ACQUISITION.md)。

尤里编队策略第二版正式 3× 正序 / 反序为 219.846 / 196.246 ms。已保留独立候选，跳过 1×。[编队策略、实单和性能记录](SESSION_2026-11-24_YR_AI_TEAMS.md)。

按任务补兵与编队候选，存档 1 正 / 反序 P95 为 180.281 / 260.043 ms，未合入。[生产、实发与回归记录](SESSION_2026-11-24_YR_TASK_RECRUIT.md)。

**0.31.20 历史 A 为攻击光标取样复用与普通武器无目标短路版。** 存档 1 正、反序 3× P95 141.041 / 160.868 ms，两场均值 150.955 ms，1× 平均 21.233 FPS。[攻击模式与移动射击专项](SESSION_2026-11-24_SLOT1_ATTACK_INPUT.md)。

贴图帧几何、详情裁切与轮廓尺寸缓存候选未合入。存档 1 两场 3× P95 均值 150.955 → 224.163 ms，已跳过 1×。下一绘制热点是夜枭机体、炮塔和旋翼的分层提交。[逐帧像素、缓存命中与慢帧前十](SESSION_2026-11-24_SLOT1_SPRITE_GEOMETRY.md)。

上一基准为在场单位图集页预热版。 存档 1 正、反序 3× P95 为 182.715 / 142.442 ms，1× 两场平均 19.260 FPS。[同页取纹理、预热和扩容对照](SESSION_2026-11-24_SLOT1_ATLAS_PAGES.md)。

上一基准为开火揭雾按阵营刷新版。 存档 1 正、反序 3× P95 为 **210.536 / 165.012 ms**，均值 **187.774 ms**；1× 两场平均 **18.563 FPS**。用户认可 3× 的改善，保留相对上一版 1× 回落 0.729 FPS 的记录。 [开火实测与裁决](SESSION_2026-11-24_SLOT1_SHOT_WORK.md) · [单位绘制](SESSION_2026-11-24_SLOT1_DRAW_POSE.md)。夜枭机体/炮塔缓存局部有效，存档 1 两场 3× P95 均回退，未合入。

## 接续优化时先看哪份记录

- **已合入的基准。** 11 月 24 日桥面空间表在存档 3 的桥面单次查询由 1.919 降至 1.029 μs，占用 21,316 字节。其后的移动候选列表与跨格失效分区未推进基准；邻居刷新在单独的逐步记录中继续。当前结果看各轮明确留下的合入决定。[桥面版本](SESSION_2026-11-24_COMBAT_CACHE.md) · [移动候选列表](SESSION_2026-11-24_MOTION_LIST.md) · [跨格失效](SESSION_2026-11-24_MOTION_CHUNKS.md) · [邻居刷新](SESSION_2026-11-24_NEIGHBOR_CELLS.md)
- **如何读指标。** 先确认存档、源码、倍速和采样顺序。三档 3× 的整帧 P95、1× 的平均 FPS、固定步数的函数和父项耗时各自比较；跨入口转移的工作计入成本。外部游戏进程、源码漂移和废弃样本随各轮审计记录。局部加速与整帧退步可同时发生，60 FPS 仍须完整图形实测。[三档基准演变](SESSION_2026-11-23_THREE_SAVE_PATH_BASELINE.md) · [局部收益与整帧退步实例](SESSION_2026-11-24_TERRAIN_REFRESH.md) · [实验分类目录](RECORDS.md)

## 11 月 19 日目标与当时待实施方向

2026-11-19用户明确目标为正常六家对战稳定60 FPS，整帧预算约16.67毫秒。33毫秒只作为中间检查点。以下四项是待实施方向，不代表已完成：

1. 按单位实际能力组织更新，减少不适用的技能和状态检查。
2. 对属性重算、邻域与目标查询建立准确的失效机制，减少重复计算，同时保持状态变化即时生效。
3. 对实测最重、可独立验证的循环尝试原生批处理；是否推广仍看完整帧收益。
4. 保持兵力、AI、公平性和模拟速度，验收完整图形 Release 的 P95、P99及超预算帧比例。

来源：[最新60 FPS决定](sources/memories_v2/extensions/ad_hoc/notes/2026-11-19-irontide-60fps-optimization-plan.md)。本次记忆整理不自动恢复旧持续目标或启动优化。

## 方法

- 先剖析代表性六家场景的完整实际执行函数集合，排序self／inclusive耗时，附调用量和占比，沿真正Top10链路下钻。父子inclusive不可相加，调用多不等于耗时最大。
- 每轮同时参考本地Yuri重建和网页RA2，记录模块、版本、实际实现、借鉴结构、差异和保留行为。存根、注释、未确认符号不能当作完整原版行为或同机同负载性能证据。
- 冻结save、meta、源码、规模、模拟速度及CPU策略，记录背景负载、实际模拟推进和探针成本。
- 维持兵力、AI 公平性和实际模拟推进。可延迟查询的降频与按单位限额，见上方当前方法。合格的正式样本全部保留。
- 局部微基准、Debug剖析、Release headless、完整图形和用户手感分开。60 FPS最终验收是完整图形Release；图形测试仍需遵守后台／未激活桌面约定。
- 历史有效轮次曾约定60秒ABBA、两对P95下降、均值不恶化及CPU条件合格。不同批次2/5、4/5、1/3不能混算，具体旧门槛及夹具见原交接。
- 旧资料里已淘汰的格子版本缓存、区域失效、原生迷雾等方案不得原样反复试验或只凭局部收益宣称推广成功。

来源：[先剖析约定](sources/memories_v2/extensions/ad_hoc/notes/2026-11-16-irontide-profile-top10-first.md)；[结构优化偏好](sources/memories/extensions/ad_hoc/notes/2026-11-17-irontide-top10-structural-performance.md)；[每轮双参考](sources/memories/extensions/ad_hoc/notes/2026-11-17-irontide-every-round-dual-reference.md)；[历史性能交接与失败候选](sources/memories/extensions/ad_hoc/notes/2026-11-16-irontide-performance-handoff.md)。

## 当前分析线索

本聊天读取的2026-11-19快存报告：386单位、206建筑、玩家＋5 AI；原版整帧P95约93–99ms，单步物理逻辑P95约38.6ms，GPU视口均值约1.54ms。不同口径不能相加，不是本次重新测得的当前源码基准。见[原报告](../../../.validation/quick-battle-20261119/report.md)。

当前已有15Hz逻辑和插值，重逻辑仍可能阻塞主线程出帧；补步会放大慢帧，直接削减补步可能损失模拟推进。重复属性汇总、动态分派、移动／避让／目标链是继续分析方向，不等于已证明“换C++就达标”。

最新实验、失败和推广情况以[项目性能记录](../../../tools/PERFORMANCE.md)及对应冻结报告为准。还没有全局原生叶子热点或完整Godot C++内部栈证据。

## 第20轮（2026-11-19/20）：关闭常开诊断脚手架（已合入生产）

前19轮基本零改动，本轮首次改生产代码并判定合入。用户此后表态「不改」，即本轮起先沉淀结论、暂不再动优化。

根因：`iron_tide/scripts/world/battle_call_log.gd` 的 `setup()` 原本只有 `IRON_TIDE_CALL_LOG=="0"` 才关闭，而正式对局无人设置该变量 ⇒ 每场都跑探针（`battle_call_counters.enter()` 2199次/步、`iterations()` 573次/步，折算 self 1.975 ms/step），并把整局 JSONL 写进玩家 `user://performance_calls/`。

改动：判定条件反转为「仅 `=="1"` 才开启」，默认关闭；`tools/performance_soak.py` 用 `env.setdefault('IRON_TIDE_CALL_LOG','1')` 让探针仍开，且调用方显式环境变量优先 ⇒ 同一份源码即可做 A/B，不必来回改源码。`bridge_traffic.gd` 自注 `Diagnostics only ... never issue orders`，故不改变游戏行为。

8场 A-B-B-A（60s 墙钟、1600x900、897±1物理步）：

| 指标 | A（开） | B（关） | delta |
| --- | --- | --- | --- |
| logic ms/step | 30.43 (sd .23) | 29.65 (sd .12) | −2.56%，分离 |
| frame mean | 47.48 (sd 1.02) | 44.68 (sd .55) | −5.91%，分离 |
| frame p95 | 71.93 (sd 1.51) | 69.21 (sd .70) | −3.79%，重叠 |
| proc ms/simS | 248.30 (sd 2.33) | 251.09 (sd 1.18) | +1.13%，重叠 |

8场 `SCRIPT ERROR=0`；A组各1个 jsonl、B组0个，开关生效。`proc ms/simS` 反向属帧率反馈环，**不得**用于physics侧判定。收益约 physics −0.78 ms/step，仅覆盖「31.1→14ms」所需的6%，不是阶段进展证据。

方法论铁律：**先跑空对照测噪声地板，再判收益**。本轮首跑四场因脚本硬编码 `env['IRON_TIDE_CALL_LOG']='1'` 覆盖外层设置，两臂都开着成了空对照，但正好测出同配置自然波动（logic ms/step ±2.3%、proc ms/simS ±3.5%），据此把 −2.56% 定性为「真实但小」。

已否决（量级不够，勿重做）：把893处 `, {})` 默认参数换共享 const（省 ~53 ns/次 ≈ 0.02 ms/step）、`GameData.get_skill` 默认分支、`expansion_2_*.tick` 的 `{}` 守卫。

下一轮候选（按性价比）：①`allied_abilities.tick_actor` 12069 ns/call × 345次/步 = 1.147 ms/step real，先拆内部再谈上提；②入口段上提（`extensions_enabled` 872/步、`AlliedAbilities.alive` 1736、`friendly` 717、`is_ai_house` 672 等，合计 ~1.5 ms/step）；③`movement_combat` 仍是最大 phase（11.72 ms/step real），结构节流优先于函数微调。

验收协议（照用）：`work/` 改 → 先跑空对照 → A-B-B-A ≥4 对 → 只用 `logic ms/step` 与帧 `mean` 判（两组分离且方向正确）→ 明确写「合入/不合入」→ 追加 `tools/PERFORMANCE.md` 与本目录交接。完整交接见[本轮SESSION](SESSION_2026-11-19_CALL_LOG_SCAFFOLD.md)。

## 2026-11-23 缓存取舍

IronTide 性能优化可以大胆用空间换时间。渲染缓存和其他重复计算都可主动尝试，按真实负载测量收益与空间成本。 对渲染与寻路，先按单位统计调用频率。重复请求可用有界缓存或合并；高频工作可按单位设调用上限，明确计时口径、失效条件和超限后的处理。

每轮从最近一次成功合入的完整源码出发，保留全部已接受优化，只叠加本轮候选。核对两次测量的源码清单及本轮变更文件。性能对照只取上次成功版本结束时存下的 3× 图形 Release 整帧 P95 和 1× 平均 FPS，按存档 2、3 和两次采样顺序对应。本轮只测候选两次，停止同轮旧版重跑与比较。若某个上轮值缺失，标明缺项。固定基准下整帧有改善且行为验证通过才合入；失败只放弃本轮增量，基准继续沿用。每轮说明决定及下一热点。

大规模移动避让重新评估后已撤回，当时保留了隐蔽判断复用的基准。[两档跨轮对照和撤回记录](SESSION_2026-11-23_TRAFFIC_NEIGHBOR_QUERY.md)

此前的固定基准为移动流场扩展合入后的 3× 整帧 P95，存档 2 为 168.857 / 166.717 ms，存档 3 为 166.519 / 188.910 ms。该轮 1× 两档各两对平均 FPS 都下降，后续继续单列复核。[流场扩展、同轮对照和 1× 实战复核](SESSION_2026-11-23_ROUTE_STEERING_FLOW.md)

随后试验了 A* 路径拉直的线段结果缓存。与上述固定基准相比，四项 3× P95 有三项变慢，候选未合入。[线段缓存对照与决定](SESSION_2026-11-23_SMOOTH_SEGMENT_CACHE.md)

车辆间隙编号缓存也直接基于上述流场成功版本试验。四项 3× P95 均高于其留存成绩，候选未合入。下一热点为车辆净空判断中收集并检查建筑的分桶循环。[间隙筛选、源码继承及固定对照](SESSION_2026-11-23_PASSAGE_GATE_SELECTION.md)

本轮单位常规重绘上限与建筑间隙复用已合入。当前固定基准为存档 2 的 172.489 / 156.669 ms、存档 3 的 148.182 / 145.833 ms。下一轮关注飞行、后勤及其他入口的重复重绘。[单位上限、固定成绩与回归](SESSION_2026-11-23_UNIT_WORK_BUDGET.md)

三轮重新采样采用两档各自最好的历史 3× 整帧 P95 及两次均值判定。三项候选均未合入，均跳过 1×。继续使用上一段的完整单位上限版本，存档 2 / 3 的最好成绩为 156.669 / 145.833 ms。下一热点为战斗移动中各单位的追击及重规划请求。[三轮候选、完整结果和采样条件](SESSION_2026-11-23_THREE_ROUND_HOT_SEARCH.md)

第二轮建筑视野覆盖格已试合入开发版 v0.31.20。存档 2/3 新 A 的 3× 最好 P95 为 129.385 / 153.408 ms。存档 3 旧纪录 145.833 ms 留作追赶目标。下一轮从完整第二轮候选叠加，优先定位单位追击与重复寻路。[两档 1×、行为回归与合入记录](SESSION_2026-11-23_THREE_ROUND_HOT_SEARCH.md#第二轮建筑视野覆盖格已试合入)

后续以存档 1、2、3 各自两次 3× 整帧 P95 的最好值和均值判定，失败跳过 1×。本轮短线段格子偏移缓存未合入。当前三档 A 的最好 P95 依次为 239.651 / 129.385 / 153.408 ms。存档 1 使用冻结的开发版与玩家存档，2、3 沿用原兼容输入。下一热点为单位重规划。[三档基准、候选和行为对照](SESSION_2026-11-23_THREE_SAVE_PATH_BASELINE.md)

拆墙射程预筛未通过三档整帧门槛，跳过 1×，沿用建筑视野覆盖格版本。下一热点为地形版本变化触发的重规划。[调用原因、三档 P95 与行为核对](SESSION_2026-11-23_REPLAN_WALL_CLEARANCE.md)

本轮按用户新口径核对目标或父函数耗时，计入移动到其他入口的工作，三档整帧 P95 与 1× 另外报告。建筑摧毁后的局部路线失效已合入。下一热点为目标刷新。[函数计时、三档整帧与基准交接](SESSION_2026-11-24_TERRAIN_REFRESH.md)

从本轮起，每完成一个优化步骤就追加到当轮 SESSION，写明操作、观察结果、证据和下一步决定。遇到失败、修正、并发干扰或待验证项时也当步登记，复测后补上结论。[本轮逐步记录](SESSION_2026-11-24_TERRAIN_REFRESH.md#操作记录)

2026-11-24 已将 AI 拆墙射程预筛合入上次成功版本。三档拆墙及目标刷新父函数均缩短，3× 整帧存档 1、2 改善，存档 3 退步。下轮先拆候选筛选与评分，跟踪存档 3 战斗更新和移动重规划的升温。[八段耗时、三档 3× 与 1×、慢帧归因及下轮 A](SESSION_2026-11-24_TARGET_REFRESH.md)。

2026-11-24 存档 2 敌对组空间格缓存使同场局部候选下降 83.10%，但收集、筛选及维护两次平均 4.428 → 4.632 ms/步。候选未合入，沿用拆墙预筛版 A。下一热点为粗距离筛选中的单位与建筑查询范围。[逐步计时、三档整帧、退步归因和下轮 A](SESSION_2026-11-24_TARGET_CANDIDATES.md)。

2026-11-24，256 像素格按单位与建筑分开射程预筛。存档 2 同输入收集、粗筛与索引维护 2.252 → 1.848 ms/物理步，已合入。下一热点为存档 3 的战斗更新。[三档 P95、1× 与逐步记录](SESSION_2026-11-24_TARGET_CELL_RANGE.md)

原生地图桥面空间表已合入。存档 3 使用 21316 字节并把单次桥面查询从 1.919 降到 1.029 μs。下一热点为移动碰撞邻域的有序候选缓存。[存档 3 战斗更新的缓存试验](SESSION_2026-11-24_COMBAT_CACHE.md)

本轮已按用户决定跳过移动候选列表缓存，继续使用桥面缓存版 A。存档 3 含维护两场均值 1.4352 → 1.4545 ms/步，1× 跳过。[移动避让与碰撞候选缓存](SESSION_2026-11-24_MOTION_LIST.md)

按分区处理跨格缓存失效未合入。存档 3 查询与维护 1.2599 → 1.4123 ms/步，沿用桥面版 A；ordered_move 下一项为 refresh_neighbors。[三档、移动指令拆分和退步原因](SESSION_2026-11-24_MOTION_CHUNKS.md)

单位邻居刷新格坐标缓存已合入，三档局部均缩短。存档 3 两场 0.7047 → 0.6791 ms/步，带负载成绩单列。源码 neighbor-cells-final-20261124，正式帧基准以活动指针及会话末尾为准。[两套热点排名、逐档数据与空档状态](SESSION_2026-11-24_NEIGHBOR_CELLS.md)

已撤回单位邻居格坐标缓存，桥面缓存版为活动 A。用户纠正：六场正式 3× 全退时，局部函数缩短不足以合入。[撤回记录](SESSION_2026-11-24_NEIGHBOR_CELLS.md)

移动指令前五项本轮联合候选从桥面缓存 A 开始。三档 450 步分项计时、六场带负载整帧、过桥固定种子对照及逐场正式空档成绩见[本轮逐步记录](SESSION_2026-11-24_ORDERED_FIVE.md)。

三档复现 YR 残骸落地范围伤害全场扫描；存档 2 的空地 24 片复测，目标遍历占 27.902/28.851 ms。RA3 模型创建卡顿另测。[残骸卡顿排查与下一热点](SESSION_2026-11-24_DEBRIS_DIAGNOSIS.md)

碎片范围伤害已在隔离候选改用空间查询，三档 24 片落地、自然战斗、顺序及连锁回归记录于[候选与正式验收进度](SESSION_2026-11-24_DEBRIS_TARGETS.md)。

前五项移动热点整体候选整帧验收未通过，未合入。[撤回、三档正反序及新热点](SESSION_2026-11-24_ORDERED_FIVE.md)

## 11 月 24 日存档口径更新
从本轮碎片候选起，只用存档 1 做性能验收和推进 A。存档 2/3 为老存档，历史结果只留档。存档 1 取两次独立空档 3× 整帧 P95，沿用原正序/反序列，对比上次成功版的同列，最好值与平均值改善后再测两次 1× 平均 FPS；失败跳过 1×，行为回归继续执行。

碎片伤害目标筛选正式裁决：未合入。[存档 1 数据](SESSION_2026-11-24_DEBRIS_TARGETS.md)

存档 1 的 AI 建造选址径向候选缓存未合入，正式 3× 两场 P95 均值 267.998 → 308.567 ms，桥面版继续作为 A。[慢帧热点、行为核对和裁决](SESSION_2026-11-24_SLOT1_TAIL.md)

存档 1 的普通单位空目标开火检查候选未合入，沿用桥面版 A。3× 两场 P95 均值 267.998 → 303.658 ms。[开火链与回归记录](SESSION_2026-11-24_SLOT1_FIRING.md)

存档 1 人口重算分解：直接按死亡减一在同帧对账中错 5/57 次，队列按需读取在独立样本 3178 次对账一致。桥面版继续作为 A。[人口、队列与动员阈值](SESSION_2026-11-24_SLOT1_POPULATION.md)
