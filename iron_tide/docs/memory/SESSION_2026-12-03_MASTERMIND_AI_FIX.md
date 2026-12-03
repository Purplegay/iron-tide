# 2026-12-03 精神控制车（脑车 `MIND`）AI 行为优化记录

## 问题现象与查实机制
1. **自动索敌无上限导致过载自爆**：
   - `scripts/units/head_games_weapons.gd` 会在脑车 `mind_links.size() > 3` 时按 `12.0 * (links.size() - 3) * delta` 持续扣血。
   - 但 `scripts/units/allied_abilities.gd` 中 `valid_weapon_target()` 对 `MIND` 豁免了已控制数校验，`scripts/units/unit.gd` 中 `_refresh_target()` 和 `_weapon_target_valid()` 也未限制脑车自动索敌/自动反击数量，导致玩家托管与电脑 AI 脑车在控满 3 个单位后仍会不断继续控第 4、5 个目标，直至活活过载烧死自己并释放全部受控单位。
2. **通用击杀评分对脑车完全反向**：
   - `scripts/core/tactical_targeting.gd` 原先用 `4.0 / volleys + 0.6 * wounded` 偏爱低血/残血目标便于补刀；`scripts/world/skirmish_operations.gd` 的 `preferred()` 同样给残血加分。
   - 脑车心控最看重目标的作战价值与存活能力，原评分会导致脑车面对满血天启/重坦和贴脸残血步兵时，反而优先心控残血大兵浪费控制槽位。

## 实际修改入口
- `scripts/units/allied_abilities.gd`：
  - 新增 `MASTERMIND_SAFE_LINKS := 3`、`active_mind_links_count(unit)`（实时校验存活且 `controller == unit` 的链接数）与 `mastermind_auto_capped(unit)`。
  - `valid_weapon_target()` 在 `uid == "MIND"` 且非玩家阵营（`not unit._is_ally`）且已控满 3 个时返回 `false`，拦截全部电脑 AI 调度器、战役 AI 与自动反击对第 4+ 目标的过载指令；同时对玩家脑车保持 `true`，保留鼠标攻击光标与手动点选过载权限。
- `scripts/units/head_games_weapons.gd`：
  - 过载掉血门槛改用 `AlliedAbilities.MASTERMIND_SAFE_LINKS`，保持单一事实来源。
- `scripts/units/unit.gd`：
  - `_refresh_target()` 在 `attack_ordered` 分支之后、自动反击与索敌扫描之前拦截已控满 3 个的脑车，清空 `attack_target` 并直接返回；受控单位阵亡或解控使链接降到 `< 3` 后自动恢复索敌。
  - `_weapon_target_valid()` 对脑车在 `(not attack_ordered or not _is_ally)` 且已控满 3 个时返回 `false`，杜绝目标刷新间隔内的竞态自动开火，同时放行玩家手动点选第 4+ 个目标的过载开火（控完目标转属后 `attack_ordered` 自动结束，不会继续自动控第 5 个）。
- `scripts/core/tactical_targeting.gd`：
  - 新增 `mastermind_target_value(target)`（综合造价、非步兵载具加权、血量健康度与坦度、武装状态与星级，上限 `9.2`）和 `_score_mastermind_at_distance()`，在 `score_at_distance()` 中为 `MIND` 启用高价值健康目标优先评分，且严格保持射程内得分 `<= 10.0`、射程外得分 `<= OUTSIDE_RANGE_SCORE_CEILING`（不破坏 `unit.gd` 剪枝不变量与“射程内永远优于射程外”规则）。
- `scripts/world/skirmish_operations.gd`：
  - `preferred()` 对 `MIND` 跳过建筑，改为复用 `TacticalTargeting.mastermind_target_value(target)` 选高价值健康载具目标。
- `tests/mastermind_ai_regression.tscn`、`tests/mastermind_ai_regression.gd`：
  - 新增 23 项无头回归测试，覆盖玩家/AI 脑车高价值优先索敌（天启 > 满血犀牛 > 残血犀牛 > 残血/满血大兵、精英星级优先、射程外剪枝上界）、控满 3 个自动停手（含攻击移动与自动反击）、玩家手动点选第 4 个目标成功过载且不续控第 5 个、受控单位阵亡后自动恢复索敌、以及电脑 AI 脑车全面控满拦截与遭遇战 `preferred()` 选目标。

## 验证方法与结果
- 引擎与环境：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头隐藏窗口模式，独立 `%TEMP%` 隔离 `APPDATA` 存档，`--campaign-test-no-autosave`，未触碰玩家正式存档。
- 实测结果：
  - `res://tests/mastermind_ai_regression.tscn`：**23/23 通过**（`EXIT=0`，0 脚本报错）
  - `res://tests/yr_mind_control_link.tscn`：**18/18 通过**（`EXIT=0`）
  - `res://tests/mind_control_color_regression.tscn`：**54/54 通过**（`EXIT=0`）
  - `--headless --path . --import`：**`EXIT=0`**，0 解析/导入报错。
- 待验证范围：有头实机多脑车混战、手动连续右键过载手感及长局遭遇战电脑尤里 AI 实战压迫感待玩家试玩确认。
