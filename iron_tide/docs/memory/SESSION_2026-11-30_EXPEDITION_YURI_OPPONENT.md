# 2026-11-30：肉鸽远征新增尤里对手

## 1. 背景与目标

肉鸽远征（铁潮远征）此前已完成尤里阵营全部 16 单位 / 16 建筑 / 遭遇战 AI 补强，并接入了 3 位尤里阵营友军联络人及美/苏/尤三阵营混编任务增援波，但主战区敌方电脑基地（`route.enemy` 与多线 `houses`）仍仅在「美国」「苏俄」间二选一。本次将「尤里」正式加入肉鸽敌方对手池，并补齐尤里作为敌方对手时的全套任务、守卫、支线、心灵控制防护与战后结算兼容（玩家出征可选阵营仍保持美国/苏俄不变）。

## 2. 实际修改入口与查实机制

- **路线分配与多线阵营组合**：
  - `scripts/expedition/campaign.gd`：新增 `ENEMIES := ["美国", "苏俄", "尤里"]`、`route_enemy(stage, index)`（按 `posmod(stage - 1 + index, 3)` 轮换，确保 1–29 关两条路线对手互异，30 关三阵营分布均衡，且第 15 关「异能危机」章末与第 30 关「终极战区」主对手为尤里）及 `enemy_roster(primary, count)`（按三阵营顺时针依次分配多线对手，3 敌战区覆盖美、苏、尤三阵营）。保留工作区既有的三阵营混编陆海空波次逻辑不动。
  - `scripts/expedition/run.gd`：`prepare_battle()` 改用 `Campaign.enemy_roster()` 构建多线敌方 `houses`。
  - `scripts/expedition/screen.gd`：`build_routes()` 路线卡对手行改为显示 `enemy_roster` 拼接后的完整对手阵营（单敌如 `对手 尤里`，多线如 `对手 美国、苏俄、尤里`）。
- **战场任务、守卫与支线尤里适配**：
  - `scripts/expedition/objectives.gd`：
    - `radar_target()`：修正原仅判断 `soviet -> NARADR / else GAAIRC` 的遗漏，改为按目标归属方 `owner` 的实际 `roster_faction(owner)` 选择 `NARADR` / `NAPSIS` / `GAAIRC`，并优先在 `owner` 对应基地周围补放；已有雷达检查覆盖三阵营雷达。
    - 第 20 关 Boss 机动指挥车：敌方为尤里时生成 `LTNK`（狂风坦克）而非 `HTNK`。
  - `scripts/expedition/runtime.gd`：`deploy_late_guards()`（26–30 关后期守卫）补充 `enemy_faction == "yuri"` 分支，部署 `["LTNK", "INIT", "YTNK", "BRUTE"]`。
  - `scripts/expedition/field_missions.gd`：`divert`（借敌之手通讯车队）在敌方为尤里时生成 `["YTNK", "INIT", "LTNK"]`；`radio`（失真的呼救假信号伏击）在敌方为尤里时生成 `INIT`。
- **心灵控制保护、结算归属与超武门槛**：
  - `scripts/units/allied_abilities.gd`：`valid_weapon_target()` 的 `mind_control` 分支拦截 `expedition_mission_unit`（防止 `YURI`/`YURIPR`/`MIND` 控走护送车队、联络人、油罐车、桥梁工兵）与 `expedition_objective == "defense"`（防止 `YURIPR` 控走己方防线指挥所）。
  - `scripts/world/yuri_support.gd`：心灵控制器（`YAPPET`）永久转化单位时记录 `dominator_original_side`。
  - `scripts/expedition/run.gd`：`settle(world, win)` 胜利结算在拍战报与收集幸存者前调用 `_release_hostile_mind_controls(world)`——自动解放被敌方临时心控（`controller` + `original_side == "ally"`）的己方存活单位，避免获胜瞬间军团/英雄蒸发；对仍处于 `YAPPET` 永久控心（`dominator_original_side == "ally"`）的己方英雄写入 `expedition_hero_deaths`，使其正确进入营地待救治状态。
  - `scripts/expedition/runtime.gd`：`unit_died()` 识别 `original_side == "ally"` 与 `dominator_original_side == "ally"`，确保被心控后阵亡的己方军团单位与英雄准确计入战损和英雄阵亡。
  - `scripts/world/skirmish_ai.gd` 与 `scripts/world/house_ai.gd`：将尤里超武 `YAGNTC`/`YAPPET` 纳入 `difficulty >= 2` 门槛，与盟军/苏俄保持一致（远征第 1 章 `difficulty == 1` 不建超武，第 2 章起正常建造）。

## 3. 验证方法与结果

Godot 4.7.2 无头模式 + 隔离 `APPDATA`/`LOCALAPPDATA`：
- 新增专项 `tests/expedition_yuri_opponent_regression.tscn`（`tests/expedition_yuri_opponent_regression.gd`）：**79/79 通过**（0 失败，退出码 0，stderr 空），覆盖：
  - 30 关路线三阵营均衡分布、同关双路线对手互异、第 15/30 关主对手尤里、营地路线卡单/多线文案；
  - 第 3 关尤里对手基地设施（`YACNST`/`YAPOWR`/`YAREFN`/`YABRCK`/`YAWEAP`）、`YURI`/`YURIPR`/`MIND` 禁控护送车队、`difficulty == 1` 尤里 AI 不排队超武、检查点存读档恢复；
  - 第 8 关「雷达突袭」标记/补放 `NAPSIS`、第 19 关三线敌军（美/苏/尤三家独立 HQ 与 `HouseAI`）；
  - 第 20 关尤里 `LTNK` 机动指挥车、第 30 关尤里后期守卫；
  - 第 29 关 `YURIPR` 禁控防线指挥所、`divert` 与 `radio` 支线刷出尤里部队；
  - 临时心控己方军团/英雄胜利自动解放带回、被控期间阵亡准确记损并标伤、`YAPPET` 永久控心英雄胜利标伤。
- 既有回归套件验证零回归：
  - `tests/expedition_mixed_wave_regression.tscn`：**32/32 通过**（exit 0）。
  - `tests/expedition_defense_regression.tscn`：**44/44 通过**（exit 0）。
  - `tests/expedition_pool_research.tscn`：**241/241 通过**（exit 0）。
  - `tests/yuri_buildings_and_contacts_regression.tscn`：**211/211 通过**（exit 0）。
  - `tests/yuri_skirmish.tscn`：**全量通过**（exit 0）。
  - `tests/expedition_regression.tscn`：**13,026/13,029 通过**（仅 3 项为工作区既有未提交 `production_exit.gd` 引起的 `preset real production delivers FV/HTK/HTNK` 失败，与本次改动无关）。
  - `launch_game.ps1 -PrepareOnly`：**6/6 阶段 + 4/4 核对通过**（exit 0）。

## 4. 未验证范围

- 有头实机窗口连续多章实玩对抗尤里对手的整体难度曲线、经济平衡与混战体验待实玩确认。
