# 苏军第七关《首脑游戏》AI 疯狂补防御修复与三翼独立电网交接（2026-11-30）

## 1. 现象与原图依据

玩家反馈在苏军最后一关《首脑游戏》（`yr_head_games` / `SOV07TMD.MAP`）进攻敌方基地时，AI 补防御速度过快、推进赶不上重建。核对 Steam 零售 `mapsmd03.mix > sov07tmd.map` 与 `rulesmd.ini` 查明七项叠加偏差：

1. **错误套用玩家 4× 建造加速**：`campaign_house_economy.gd` 重建建筑走通用 `building.gd::construction_work_rate()`，叠加 `BattleClock.PRODUCTION_SCALE = 4.0` 且未接入 `rulesmd.ini` `[Easy]/[Normal]/[Difficult]` 的 `BuildTime` 与 `BuildSlowdown=yes`。玩家推进与开火按速度 3（`NORMAL_SCALE = 20/15`）运行，但 AI 以 4× 速度补防（哨戒炮/机枪碉堡仅 3.94 秒、盖特/爱国者/防空炮 7.88 秒、光棱/磁暴/心控塔 11.81 秒、围墙 0.26 秒）。
2. **违背 `AIBuildsWalls=no` / `NodAIBuildsWalls=no`**：`rulesmd.ini` 第 84–85 行禁止 AI 建墙，但 `BadGuy3 House` 20 段 `GAWALL` 节点仍以 0.26 秒/段高频补墙。
3. **缺失原图 `0bed4abc` 启动门槛**：`SOV07TMD.MAP` 触发器 `0bed4abc`（Event 32: 玩家拥有 `NACNST`）触发后才为 `BadGuy1/2/3` 执行 Action 3（Begin Production）与 Action 74（Base Building ON），原实现开局即运行。
4. **缺失每房科技前置校验**：未检查 `rulesmd.ini` 的 `Prerequisite=`，玩家摧毁兵营/雷达后敌方仍可跳过前置重建光棱塔、磁暴线圈、心灵控制塔等。
5. **缺少真实击毁冷却与近身压制保护**：原 `REBUILD_INTERVAL = 3.0` 规则秒（2.25 墙钟秒）刚打爆即原地刷新工地并顶开附近部队。
6. **三翼敌方共享电力池**：`yr_head_games` 三翼（`BadGuy1` 产/耗 2250/1535、`BadGuy2` 2750/1155、`BadGuy3` 3600/1610）共用 `enemy_power`，炸光单翼核电站/电厂后无法断电或减速。
7. **敌方建成/资金暂停消息刷屏**：`building.gd` 第 1463/1478 行未限定 `side == "ally"`，敌方每次补建都会向玩家 HUD 广播“xxx 建造完成”。

## 2. 实际修改入口与玩家可见变化

- `scripts/world/campaign_house_economy.gd`：
  - 新增 `rebuild_work_rate(world, building)`：战役 `BaseNodes` 重建标记 `campaign_base_node = true`（随 `special` 持久化），回归原版 1× 规则时间基准（不乘 `BattleClock.PRODUCTION_SCALE = 4.0`），并按难度应用 `[Difficult]/[Normal]/[Easy]` 速率倍率（简单 `0.5×` / 普通 `0.67×` / 困难 `1.25×`）与本房低电惩罚。修复后普通难度 1× 速度 3 下实际墙钟工期：坦克碉堡 ~18.8 秒、哨戒炮/机枪碉堡 ~23.5 秒、盖特/防空/爱国者 ~47.0 秒、磁暴/光棱/心控 ~70.5 秒（困难分别约 10.1/12.6/25.2/37.8 秒）。
  - 遵循 `AIBuildsWalls=no` / `NodAIBuildsWalls=no`，跳过全部 `WallArt.is_wall(def)` 节点，不再自动补 `GAWALL`。
  - `_house_can_rebuild` 对 `yr_head_games` 补齐 `world.allied_state.has("head_deployed")` 启动门槛。
  - 收集当前房存活已落成建筑，调用 `GameData.ra2_prereq_ok` 校验每房科技前置。
  - 新增 `on_building_destroyed`：真实战斗击毁节点后写入单点重建冷却（简单 24 / 普通 16 / 困难 8 规则秒，随 `allied_state.campaign_node_cooldowns` 存读档）；新增 `_node_contested`（5 格 `275 px` 内有玩家存活地面单位时不原地拍工地）；房级轮询间隔按难度设为 10 / 6 / 3 规则秒。
- `scripts/world/battle.gd`、`scripts/buildings/building.gd`、`scripts/units/tesla_support.gd`：
  - `battle.gd::_update_power()` 在既有单次循环内为 `yr_head_games` 维护三翼独立电网 `s07_wing_power`（零额外遍历），提供 `actor_power_low(actor)` 与 `actor_power_build_factor(actor)`；玩家炸掉东翼核电站后，东翼无充能磁暴线圈立刻断电离线且东翼重建进一步减速，西翼独立电网不受影响。
  - `building.gd` 接入 `campaign_base_node` 重建工作速率、`_die()` 击毁冷却通知，并将“资金不足，xxx 建造暂停 / xxx 建造完成” HUD 提示限定为 `side == "ally"`。

## 3. 测试方法与实测证据

Godot 4.7.2 无头模式、隐藏控制台、独立临时 `APPDATA` + `--campaign-test-no-autosave`：

- `res://tests/five_mission_parity_regression.tscn`：**62/62 PASS**（0 失败，stderr 空），新增覆盖 SOV07 未展开建造场不重建、真实击毁单点冷却、5 格内玩家坦克压制不刷工地、解除压制后按普通难度 0.67× 速率重建（非 4×）、`AIBuildsWalls=no` 不建 `GAWALL`、失去 `GAAIRC`+`GASPYSAT` 全部雷达前置拦截 `ATESLA`、炸毁东翼 `NANRCT` 导致东翼独立低电停无充能 `TESLA` 且重建减速而西翼 `ATESLA` 保持在线。
- `res://tests/five_mission_parity_regression.tscn -- --seed-cold` + `-- --cold`：**1/1 + 8/8 PASS**（验证跨进程冷读后 `NodeCount` 在建建筑保持 `campaign_base_node = true` 与原版减速速率）。
- `res://tests/head_games.tscn`：`--house-economy`（12/12）、`--sites`（`SITES_DONE 0`）、`--cloning-vats`（21/21）、`--routes`（10/10）全部通过。

## 4. 近似与未验证范围

- **移植近似**：单点击毁冷却（24/16/8 规则秒）、近身压制半径（5 格 `275 px`）与简单/普通 `BuildSlowdown=yes` 系数（`0.5×`/`0.67×`）是在保留 Iron Tide 战场工地可视化施工模式下，对照原版 `BuildSlowdown`/`BuildDelay` 与速度 3 推进节奏的移植适配值；节点仍在工地状态下逐帧扣费建造，未改为后台建造场不可见读条。
- **未验证范围**：人工有头长局从头推平三翼与城堡的自然游玩手感留待玩家实机试玩确认。
